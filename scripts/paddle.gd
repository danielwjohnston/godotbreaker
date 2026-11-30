extends AnimatableBody2D
class_name Paddle

## Mouse-driven paddle.
##
## Per GAME_SPEC / NOSTALGIA_MODEL, mouse->paddle mapping is DIRECT: no
## smoothing, no acceleration, no interpolation. The paddle position is written
## on the same frame the motion event arrives.

## The remixed rules' paddle, the width their fixed 100/38/24 sizes were
## designed around.
const DEFAULT_WIDTH := 60.0
## The original's paddle is one base width that Expand adds to, up to four. The
## sprite that sets it is not in the reconstruction, but the widths it records --
## 146 in a live campaign run, 219 in its own fixtures -- are 2x and 3x of 73,
## the only integer base from which both are reachable.
const CLASSIC_BASE_WIDTH := 73.0
## Four classic base widths (292) must fit.
const MAX_WIDTH := 300.0
const PADDLE_HEIGHT := 10.0
const PlayfieldCfg = preload("res://scripts/playfield.gd")
const PLAYFIELD_WIDTH := PlayfieldCfg.SIZE.x
const PADDLE_COLOR := Color(0.85, 0.88, 0.95)
const GUN_COLOR := Color(1.0, 0.72, 0.3)
const FIRE_COOLDOWN := 0.14
const BulletScript = preload("res://scripts/bullet.gd")
const Rules = preload("res://scripts/rules.gd")
## Classic guns: one volley per click, no cooldown, but never more than this
## many bullets in the air.
const CLASSIC_MAX_BULLETS := 6
## The original's bullets climb 8 px per frame.
const CLASSIC_BULLET_SPEED := 480.0

var paddle_width: float = DEFAULT_WIDTH: set = _set_paddle_width
var target_x: float = PLAYFIELD_WIDTH / 2.0
## Horizontal speed in px/sec, sampled each physics step. The ball uses this to
## take "english" off a moving paddle, so sliding into a serve or a return
## imparts angle instead of every hit behaving like a static bounce.
var velocity_x: float = 0.0
var _prev_x: float = PLAYFIELD_WIDTH / 2.0
## Horizontal acceleration, px/sec^2. Releasing INTO the swing, at the apex
## (velocity peak, acceleration ~0) and just AFTER the apex are three different
## gestures; velocity alone cannot tell them apart.
var accel_x: float = 0.0
var _prev_vx: float = 0.0

var _collision_shape: CollisionShape2D
var _visual: ColorRect
var _shadow: ColorRect
var _lit: ColorRect
var guns_active: bool = false
## Classic Thru Brick also lets bullets pass through bricks.
var bullets_pierce: bool = false
var _bullets: Array = []
var _fire_cooldown: float = 0.0
var _gun_marks: Array = []

signal bullet_fired(bullet)
signal fired

func _ready():
	add_to_group("paddle")
	target_x = position.x

	_collision_shape = get_node_or_null("CollisionShape2D")
	if _collision_shape == null:
		_collision_shape = CollisionShape2D.new()
		add_child(_collision_shape)
	# Own a unique shape instance; the scene's sub-resource may be shared.
	var shape := RectangleShape2D.new()
	shape.size = Vector2(paddle_width, PADDLE_HEIGHT)
	_collision_shape.shape = shape

	_shadow = ColorRect.new()
	_shadow.color = Color(0, 0, 0, 0.45)
	_shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shadow)

	_visual = ColorRect.new()
	_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_visual)

	_lit = ColorRect.new()
	_lit.color = Color(1, 1, 1, 0.55)
	_lit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_lit)

	_apply_width()

func _set_paddle_width(value: float) -> void:
	paddle_width = clampf(value, 20.0, MAX_WIDTH)
	_apply_width()

func _apply_width() -> void:
	"""Keep collision shape, visual, and travel bounds in sync with paddle_width.

	Previously paddle_width was a plain variable: power-ups changed the number
	but neither the collision shape nor the movement bounds ever followed, so
	expand/shrink had no gameplay effect.
	"""
	if _collision_shape and _collision_shape.shape is RectangleShape2D:
		(_collision_shape.shape as RectangleShape2D).size = Vector2(paddle_width, PADDLE_HEIGHT)
	if _shadow:
		_shadow.size = Vector2(paddle_width, PADDLE_HEIGHT)
		_shadow.position = Vector2(-paddle_width / 2.0 + 3.0, -PADDLE_HEIGHT / 2.0 + 4.0)
	if _visual:
		_visual.size = Vector2(paddle_width, PADDLE_HEIGHT)
		_visual.position = Vector2(-paddle_width / 2.0, -PADDLE_HEIGHT / 2.0)
		_visual.color = PADDLE_COLOR
	if _lit:
		_lit.size = Vector2(paddle_width, 2.0)
		_lit.position = Vector2(-paddle_width / 2.0, -PADDLE_HEIGHT / 2.0)
	_position_gun_marks()

static func base_width() -> float:
	"""The width a fresh paddle starts at under the rules now in force."""
	return DEFAULT_WIDTH if Rules.on("modern_powerups") else CLASSIC_BASE_WIDTH

func min_x() -> float:
	return paddle_width / 2.0

func max_x() -> float:
	return PLAYFIELD_WIDTH - paddle_width / 2.0

func _input(event: InputEvent):
	if event is InputEventMouseMotion:
		# Do NOT use event.position: under canvas_items stretch it is in window
		# space, so on a 1280x960 window over a 640x480 viewport it arrives at
		# 2x and the paddle pins to the right edge. get_global_mouse_position()
		# is already through the canvas transform and is correct at any scale.
		target_x = get_global_mouse_position().x

func set_guns_active(value: bool) -> void:
	"""Shooting Paddle: equip or remove the paddle guns."""
	guns_active = value
	_fire_cooldown = 0.0
	for m in _gun_marks:
		if is_instance_valid(m):
			m.queue_free()
	_gun_marks.clear()
	if not guns_active:
		return
	# Two small muzzle marks so the armed state is readable.
	for side in [-1.0, 1.0]:
		var mark := ColorRect.new()
		mark.color = GUN_COLOR
		mark.size = Vector2(4, 5)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(mark)
		_gun_marks.append(mark)
	_position_gun_marks()

func _position_gun_marks() -> void:
	if _gun_marks.size() < 2:
		return
	var inset := 5.0
	_gun_marks[0].position = Vector2(-paddle_width / 2.0 + inset - 2.0, -PADDLE_HEIGHT / 2.0 - 5.0)
	_gun_marks[1].position = Vector2(paddle_width / 2.0 - inset - 2.0, -PADDLE_HEIGHT / 2.0 - 5.0)

func try_fire() -> bool:
	"""Player-triggered shot.

	README: "When the 'shooting paddle' bonus is caught, click the left mouse
	button to fire bullets at the bricks." This was previously auto-firing on a
	timer, which is not the reference behaviour.
	"""
	if not guns_active:
		return false
	if Rules.on("modern_powerups"):
		if _fire_cooldown > 0.0:
			return false
		_fire_cooldown = FIRE_COOLDOWN
	elif bullets_in_air() + 2 > CLASSIC_MAX_BULLETS:
		return false
	_fire()
	return true

func clear_bullets() -> void:
	"""Remove every bullet, including ones whose deferred add has not landed."""
	for b in _bullets:
		if is_instance_valid(b):
			b.queue_free()
	_bullets.clear()

func bullets_in_air() -> int:
	_bullets = _bullets.filter(func(b): return is_instance_valid(b) and not b.is_queued_for_deletion())
	return _bullets.size()

func _fire() -> void:
	var parent := get_parent()
	if parent == null:
		return
	for side in [-1.0, 1.0]:
		var b = BulletScript.new()
		b.position = position + Vector2(side * (paddle_width / 2.0 - 5.0), -PADDLE_HEIGHT)
		if not Rules.on("modern_powerups"):
			b.speed = CLASSIC_BULLET_SPEED
			b.pierce = bullets_pierce
		_bullets.append(b)
		# Fired from _physics_process; defer so the Area2D is not inserted
		# mid-flush.
		parent.call_deferred("add_child", b)
		bullet_fired.emit(b)
	fired.emit()

func _physics_process(delta: float):
	# The paddle is an AnimatableBody2D that the ball resolves against with
	# move_and_collide during the physics step, so its transform is updated IN
	# that step. Driving it from _process instead decouples the drawn paddle
	# from the colliding paddle: _process runs after the frame's physics steps,
	# so the sweep would see the previous frame's position and the ball would
	# bounce off where the paddle was, not where it is drawn. In an arcade game
	# whose entire skill is paddle placement, that is the wrong trade.
	#
	# NOTE: headless cannot distinguish the two -- max_fps does not throttle the
	# headless main loop, so _process runs ~99x per physics step and a
	# _process-driven paddle is never stale there. This is an engine-contract
	# decision, not a measured one. See docs/DEFECTS.md D-020.
	var new_x := clampf(target_x, min_x(), max_x())
	if delta > 0.0:
		var vx := (new_x - _prev_x) / delta
		accel_x = (vx - _prev_vx) / delta
		_prev_vx = vx
		velocity_x = vx
	_prev_x = new_x
	position.x = new_x

	if guns_active:
		_position_gun_marks()
	if _fire_cooldown > 0.0:
		_fire_cooldown -= delta

func get_impact_zone(ball_x: float) -> float:
	"""Where the ball struck the paddle: 0.0 = left edge, 1.0 = right edge."""
	var left_edge := position.x - paddle_width / 2.0
	return clampf((ball_x - left_edge) / paddle_width, 0.0, 1.0)

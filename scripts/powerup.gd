extends Area2D
class_name PowerUp

## A falling collectible capsule.
##
## Two defects previously made these completely non-functional: no
## CollisionShape2D (an Area2D with no shape detects nothing, so the capsule
## could never be caught) and no visual child (a CollisionShape2D does not
## render, so it was invisible while falling). Both are fixed here.
##
## Effect semantics live in PowerUpManager; this node owns only the capsule's
## fall and its capture. See docs/POWERUP_INTERACTIONS.md.

enum Type {
	EXPAND_PADDLE, SHRINK_PADDLE, SUPER_SHRINK, GRAB_PADDLE, SHOOTING_PADDLE, KILL_PADDLE,
	SPLIT_BALL, SHRINK_BALL, FAST_BALL, SLOW_BALL, FIREBALL,
	THRU_BRICK, SET_OFF_EXPLODING, LEVEL_WARP, ZAP_BRICKS, MULTIPLY_EXPLODING, FALLING_BRICKS,
	EXTRA_LIFE,
}

const CAPSULE_SIZE := Vector2(30, 17)
const FALL_SPEED := 130.0
const PlayfieldCfg = preload("res://scripts/playfield.gd")
const Rules = preload("res://scripts/rules.gd")
## Classic capsules gain 1 px/frame of fall speed every 21 frames at 60 fps.
const CLASSIC_GRAVITY := 60.0 * 60.0 / 21.0
## The original's catch box is the paddle minus 5 px at each end.
const CLASSIC_CATCH_INSET := 5.0
## Just past the floor, wherever the floor is.
const DESPAWN_Y := PlayfieldCfg.SIZE.y + 20.0

## The original signalled a capsule's nature by colour, per its README:
##   "Catch blue bonuses for good options, red ones for bad options, and
##    grey ones for mixed blessings."
## Three categories, not an arbitrary palette. Our colours, their semantics.
enum Kind { GOOD, BAD, MIXED }

const GOOD := Color(0.30, 0.62, 1.00)   # blue  - good option
const BAD := Color(0.95, 0.27, 0.29)    # red   - bad option
const MIXED := Color(0.62, 0.64, 0.68)  # grey  - mixed blessing

## label, kind
const SPECS := {
	Type.EXPAND_PADDLE:      ["WIDE", Kind.GOOD],
	Type.SHRINK_PADDLE:      ["NARROW", Kind.BAD],
	Type.SUPER_SHRINK:       ["TINY", Kind.BAD],
	Type.GRAB_PADDLE:        ["GRAB", Kind.GOOD],
	Type.SHOOTING_PADDLE:    ["GUNS", Kind.GOOD],
	Type.KILL_PADDLE:        ["SKULL", Kind.BAD],
	Type.SPLIT_BALL:         ["SPLIT", Kind.GOOD],
	Type.SHRINK_BALL:        ["SMALL", Kind.MIXED],
	Type.FAST_BALL:          ["FAST", Kind.MIXED],
	Type.SLOW_BALL:          ["SLOW", Kind.GOOD],
	Type.FIREBALL:           ["FIRE", Kind.GOOD],
	Type.THRU_BRICK:         ["THRU", Kind.GOOD],
	Type.SET_OFF_EXPLODING:  ["BOOM", Kind.GOOD],
	Type.LEVEL_WARP:         ["WARP", Kind.GOOD],
	Type.ZAP_BRICKS:         ["ZAP", Kind.GOOD],
	Type.MULTIPLY_EXPLODING: ["MULTI", Kind.MIXED],
	Type.FALLING_BRICKS:     ["DROP", Kind.BAD],
	Type.EXTRA_LIFE:         ["1UP", Kind.GOOD],
}

const KIND_COLORS := { Kind.GOOD: GOOD, Kind.BAD: BAD, Kind.MIXED: MIXED }

var powerup_type: int = Type.EXPAND_PADDLE
var is_falling: bool = true
## Classic flight. Set by launch(); straight-falling capsules ignore it.
var velocity: Vector2 = Vector2(0.0, FALL_SPEED)

var _visual: ColorRect
var _icon

signal collected(type: int)

static func label_for(t: int) -> String:
	return SPECS.get(t, ["?", Kind.MIXED])[0]

static func kind_for(t: int) -> int:
	return SPECS.get(t, ["?", Kind.MIXED])[1]

static func color_for(t: int) -> Color:
	return KIND_COLORS.get(kind_for(t), Color.WHITE)

static func is_harmful(t: int) -> bool:
	return kind_for(t) == Kind.BAD

func _ready():
	add_to_group("powerup")
	body_entered.connect(_on_body_entered)

	var shape := RectangleShape2D.new()
	shape.size = CAPSULE_SIZE
	var collision_shape := CollisionShape2D.new()
	collision_shape.shape = shape
	add_child(collision_shape)

	# Drop shadow first so it sits behind everything.
	var shadow := ColorRect.new()
	shadow.color = Color(0, 0, 0, 0.45)
	shadow.size = CAPSULE_SIZE
	shadow.position = -CAPSULE_SIZE / 2.0 + Vector2(2, 3)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shadow)

	_visual = ColorRect.new()
	_visual.size = CAPSULE_SIZE
	_visual.position = -CAPSULE_SIZE / 2.0
	_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_visual)

	# Bevel: lit top edge, shaded bottom edge.
	var lit := ColorRect.new()
	lit.color = Color(1, 1, 1, 0.38)
	lit.size = Vector2(CAPSULE_SIZE.x, 2)
	lit.position = -CAPSULE_SIZE / 2.0
	lit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lit)

	var shade := ColorRect.new()
	shade.color = Color(0, 0, 0, 0.30)
	shade.size = Vector2(CAPSULE_SIZE.x, 2)
	shade.position = Vector2(-CAPSULE_SIZE.x / 2.0, CAPSULE_SIZE.y / 2.0 - 2)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	# Icon, not text. Added last so it draws on top of the capsule face.
	_icon = load("res://scripts/powerup_icon.gd").new()
	add_child(_icon)

	_refresh_visual()

func setup(type: int):
	powerup_type = type
	is_falling = true
	_refresh_visual()

func launch(v: Vector2) -> void:
	velocity = v

func _refresh_visual():
	if _visual:
		_visual.color = color_for(powerup_type)
	if _icon:
		_icon.setup(powerup_type)

func _physics_process(delta: float):
	if not is_falling:
		return
	if Rules.on("straight_capsules"):
		position.y += FALL_SPEED * delta
	else:
		# Classic: carried off the brick by whatever broke it, then gravity.
		# Bounces off the side walls and the ceiling like the ball does.
		velocity.y += CLASSIC_GRAVITY * delta
		position += velocity * delta
		var half := CAPSULE_SIZE / 2.0
		if position.x < half.x:
			position.x = half.x
			velocity.x = absf(velocity.x)
		elif position.x > PlayfieldCfg.SIZE.x - half.x:
			position.x = PlayfieldCfg.SIZE.x - half.x
			velocity.x = -absf(velocity.x)
		if position.y < half.y:
			position.y = half.y
			velocity.y = absf(velocity.y)
	if position.y > DESPAWN_Y:
		queue_free()
		return
	# Classic catch: checked every frame while touching, because a capsule that
	# first grazes a paddle end may slide onto it.
	if not Rules.on("straight_capsules"):
		for body in get_overlapping_bodies():
			if body.is_in_group("paddle") and _within_catch(body):
				_collect()
				return

func _within_catch(paddle) -> bool:
	var reach: float = paddle.paddle_width / 2.0 - CLASSIC_CATCH_INSET + CAPSULE_SIZE.x / 2.0
	return absf(position.x - paddle.position.x) <= reach

func _collect():
	# A catch finished after the physics step (D-063) must not land if the
	# capsule was cleared in that step: a lost life or a new board.
	if is_queued_for_deletion():
		return
	is_falling = false
	collected.emit(powerup_type)
	queue_free()

func _on_body_entered(body):
	if not is_falling:
		return
	# The straight-falling (remixed) capsule is caught on any paddle contact;
	# the classic one waits for _physics_process's inset check.
	if body.is_in_group("paddle") and Rules.on("straight_capsules"):
		# This is a physics callback. The power-up may add bodies (Split Ball's
		# balls), which the physics server refuses mid-step, so the catch
		# completes once the step is over (D-063). Stop falling now so it
		# cannot be caught twice.
		is_falling = false
		_collect.call_deferred()

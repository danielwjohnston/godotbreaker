extends CharacterBody2D
class_name Ball

## Deterministic arcade ball.
##
## Motion is per-SECOND (velocity * delta) and resolved with move_and_collide,
## which collides only with PhysicsBody2D nodes — walls, bricks and the paddle
## are all bodies so every bounce goes through one code path.
##
## Speed is treated as an invariant: every bounce changes DIRECTION only, and
## direction is re-clamped so the ball can never settle into a near-horizontal
## rally it cannot escape.

const PLAYFIELD := Rect2(0, 0, 640, 480)
const RADIUS := 5.0
const BALL_COLOR := Color(1.0, 0.93, 0.35)
const MAX_SUBSTEPS := 4
const PADDLE_MAX_ANGLE_DEG := 60.0
const MIN_HORIZONTAL_BIAS := 0.12

var speed: float = 320.0
var min_speed: float = 320.0
var max_speed: float = 640.0
var speed_increment: float = 9.0
var min_vertical_component: float = 0.34

## Power-up speed scaling is kept SEPARATE from the collision speed ramp.
## Previously SLOW_BALL multiplied speed by 0.5 and its expiry multiplied by
## 2.0 unconditionally, so any ramp that happened in between was corrupted and
## overlapping modifiers compounded permanently.
var speed_multiplier: float = 1.0: set = _set_speed_multiplier

func _set_speed_multiplier(value: float) -> void:
	speed_multiplier = clampf(value, 0.25, 3.0)
	if is_active and velocity != Vector2.ZERO:
		velocity = velocity.normalized() * effective_speed()

func effective_speed() -> float:
	return speed * speed_multiplier

var is_active: bool = false
var is_primary: bool = true
var collision_count: int = 0

var loss_threshold: float = PLAYFIELD.size.y + 20.0

signal ball_lost(ball)
signal brick_hit(brick)
signal wall_hit
signal paddle_hit(paddle_x: float)

func _ready():
	add_to_group("ball")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

	var shape := CircleShape2D.new()
	shape.radius = RADIUS
	var collision_shape := CollisionShape2D.new()
	collision_shape.shape = shape
	add_child(collision_shape)

	var visual := ColorRect.new()
	visual.color = BALL_COLOR
	visual.size = Vector2(RADIUS * 2.0, RADIUS * 2.0)
	visual.position = Vector2(-RADIUS, -RADIUS)
	visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(visual)

func reset_position(paddle_x: float):
	"""Park the ball on the paddle, inactive, awaiting launch."""
	is_active = false
	velocity = Vector2.ZERO
	speed = min_speed
	collision_count = 0
	position = Vector2(paddle_x, PLAYFIELD.size.y - 42.0)

func launch(paddle_x: float):
	"""Initial launch from rest. Angle follows where the ball sits on the paddle."""
	is_active = true
	collision_count = 0
	speed = min_speed
	velocity = _direction_from_paddle(paddle_x, Paddle.DEFAULT_WIDTH) * effective_speed()

func _direction_from_paddle(paddle_x: float, paddle_width: float) -> Vector2:
	var half := paddle_width / 2.0
	var offset := clampf((position.x - paddle_x) / half, -1.0, 1.0)
	var angle_deg := offset * PADDLE_MAX_ANGLE_DEG
	# -90 degrees is straight up in Godot's screen space (Y grows downward).
	var angle_rad := deg_to_rad(-90.0 + angle_deg)
	return _clamp_direction(Vector2(cos(angle_rad), sin(angle_rad)))

func _clamp_direction(dir: Vector2) -> Vector2:
	"""Normalise and guarantee a minimum vertical component.

	The previous implementation set velocity.y and then re-normalised, which
	scaled y back down and could leave it under the minimum again. Here the
	direction is rebuilt from the clamped y so the guarantee actually holds
	while keeping the vector unit-length (and therefore speed exact).
	"""
	var d := dir.normalized()
	if d == Vector2.ZERO:
		return Vector2(0, -1)
	if absf(d.y) < min_vertical_component:
		var sign_y := -1.0 if d.y <= 0.0 else 1.0
		var sign_x := -1.0 if d.x < 0.0 else 1.0
		var new_y := min_vertical_component * sign_y
		var new_x := sqrt(maxf(0.0, 1.0 - min_vertical_component * min_vertical_component)) * sign_x
		d = Vector2(new_x, new_y)
	return d

func _physics_process(delta: float):
	if not is_active:
		return

	var remaining: Vector2 = velocity * delta
	var steps := 0

	while steps < MAX_SUBSTEPS:
		steps += 1
		var collision := move_and_collide(remaining)
		if collision == null:
			break

		var normal := collision.get_normal()
		var collider := collision.get_collider()
		remaining = collision.get_remainder()

		if collider is Paddle:
			_bounce_off_paddle(collider)
			paddle_hit.emit(collider.position.x)
		elif collider is Brick:
			_bounce(normal)
			_register_impact()
			brick_hit.emit(collider)
			collider.take_damage(1)
		else:
			_bounce(normal)
			wall_hit.emit()

		# Redirect the unconsumed motion along the new heading.
		if remaining.length() > 0.0:
			remaining = velocity.normalized() * remaining.length()

	_enforce_bounds()

	if position.y > loss_threshold:
		is_active = false
		ball_lost.emit(self)

func _bounce(normal: Vector2):
	velocity = _clamp_direction(velocity.bounce(normal)) * effective_speed()

func _bounce_off_paddle(paddle):
	"""Paddle contact steers the ball by impact position.

	This previously called launch_from_paddle(), which reset collision_count
	(so speed never ramped) and re-launched the ball on every frame of contact.
	"""
	var width: float = paddle.paddle_width if "paddle_width" in paddle else Paddle.DEFAULT_WIDTH
	var dir := _direction_from_paddle(paddle.position.x, width)
	# Always leave the paddle travelling upward.
	dir.y = -absf(dir.y)

	# ANTI-STALL: a dead-centre hit yields a perfectly vertical ball, which can
	# drill one column and then bounce up/down forever in the empty channel
	# without ever hitting anything. Apply a small deterministic bias (sign
	# alternates with impact count, so it stays reproducible) to break the loop.
	if absf(dir.x) < MIN_HORIZONTAL_BIAS:
		var bias_sign := 1.0 if (collision_count % 2 == 0) else -1.0
		dir.x = MIN_HORIZONTAL_BIAS * bias_sign
		dir = dir.normalized()
	velocity = _clamp_direction(dir) * effective_speed()
	_register_impact()
	# Nudge clear so a slow ball cannot re-collide with the paddle next frame.
	position.y = minf(position.y, paddle.position.y - Paddle.PADDLE_HEIGHT / 2.0 - RADIUS - 1.0)

func _register_impact():
	collision_count += 1
	if collision_count % 8 == 0:
		speed = minf(speed + speed_increment, max_speed)
		velocity = velocity.normalized() * effective_speed()

func _enforce_bounds():
	"""Failsafe only. Real bounces come from the wall bodies."""
	if position.x < RADIUS:
		position.x = RADIUS
		velocity.x = absf(velocity.x)
	elif position.x > PLAYFIELD.size.x - RADIUS:
		position.x = PLAYFIELD.size.x - RADIUS
		velocity.x = -absf(velocity.x)
	if position.y < RADIUS:
		position.y = RADIUS
		velocity.y = absf(velocity.y)

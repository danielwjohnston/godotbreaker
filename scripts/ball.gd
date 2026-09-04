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

const PlayfieldCfg = preload("res://scripts/playfield.gd")
const PLAYFIELD := Rect2(Vector2.ZERO, PlayfieldCfg.SIZE)
const RADIUS := 5.0
## Two-tone checkered ball, after the classic arcade look. Drawn from generated
## geometry -- no reference artwork is copied.
const BALL_LIGHT := Color(0.96, 0.96, 0.94)
const BALL_DARK := Color(0.86, 0.16, 0.16)
const BALL_SEGMENTS := 24

## How the ball treats destructible bricks.
##   NONE - normal bounce
##   THRU - passes through, applying one damage (Thru Brick)
##   FIRE - passes through, destroying outright (FireBall)
enum Pierce { NONE, THRU, FIRE }
const MAX_SUBSTEPS := 4
const PADDLE_MAX_ANGLE_DEG := 60.0
const MIN_HORIZONTAL_BIAS := 0.12
## "English" taken off a moving paddle. A serve or return from a sliding paddle
## should carry angle, not behave identically to one from a standstill.
## velocity_x is divided by this, then clamped, and added to the outgoing
## horizontal direction.
const PADDLE_ENGLISH_SCALE := 900.0
const MAX_ENGLISH := 0.6

## SPIN. English alone makes every release a straight line at a new angle.
## A ball struck by a paddle that is still accelerating carries topspin; one
## struck just after the apex, while the paddle is already slowing, carries
## backspin and curves the other way. Spin rotates the velocity over time and
## bleeds off, so the curve is visible but bounded.
const SPIN_FROM_VELOCITY := 0.0011
const SPIN_FROM_ACCEL := 0.000030
const SPIN_DECAY := 1.15          # rad/sec lost per second
const MAX_SPIN := 2.0             # rad/sec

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
## True only between reset_position() and launch(): the ball is sitting on the
## paddle waiting to be served. Distinct from `not is_active`, which is also
## true during the post-death pause before the next ball is served.
var is_parked: bool = false
var pierce_mode: int = Pierce.NONE
## Grab Paddle: the ball sticks to the paddle on contact so the player can aim.
var grab_enabled: bool = false
## Where on the paddle the ball is held, as an offset from the paddle centre.
## rest_on_paddle used to assign position.x = paddle.position.x outright, so a
## grabbed ball snapped to the middle and every release fired straight up --
## Grab Paddle had no aiming at all, which is its entire purpose.
var park_offset_x: float = 0.0
## Current spin in radians/sec, applied to the velocity direction each frame.
var spin: float = 0.0
var radius_scale: float = 1.0: set = _set_radius_scale

var _shape: CircleShape2D
var _spinner: Node2D

func _set_radius_scale(value: float) -> void:
	radius_scale = clampf(value, 0.4, 2.0)
	if _shape:
		_shape.radius = RADIUS * radius_scale
	if _spinner:
		_spinner.scale = Vector2.ONE * radius_scale

func current_radius() -> float:
	return RADIUS * radius_scale
var is_primary: bool = true
var collision_count: int = 0

var loss_threshold: float = PlayfieldCfg.loss_threshold()

signal ball_lost(ball)
signal brick_hit(brick)
signal wall_hit
signal paddle_hit(paddle_x: float)

func _ready():
	add_to_group("ball")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING

	_shape = CircleShape2D.new()
	_shape.radius = RADIUS * radius_scale
	var collision_shape := CollisionShape2D.new()
	collision_shape.shape = _shape
	add_child(collision_shape)

	_build_checkered_disc()

static func _circle_points(radius: float, segments: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(segments):
		var a := TAU * float(i) / float(segments)
		pts.append(Vector2(cos(a), sin(a)) * radius)
	return pts

func _build_checkered_disc() -> void:
	"""Round, two-tone ball.

	A ColorRect draws a SQUARE -- the collider is a circle, so the visual must be
	one too. The base is a Polygon2D disc (also what the render test asserts);
	alternating quadrant wedges give the checker pattern, and the whole thing
	spins so the pattern reads as rotation while the ball travels.
	"""
	# Shadow first so it sits behind the ball.
	var shadow := Polygon2D.new()
	shadow.color = Color(0, 0, 0, 0.40)
	shadow.polygon = _circle_points(RADIUS, BALL_SEGMENTS)
	shadow.position = Vector2(3, 4)
	add_child(shadow)

	var spinner := Node2D.new()
	spinner.name = "Spinner"
	spinner.scale = Vector2.ONE * radius_scale
	add_child(spinner)
	_spinner = spinner

	var disc := Polygon2D.new()
	disc.color = BALL_LIGHT
	disc.polygon = _circle_points(RADIUS, BALL_SEGMENTS)
	spinner.add_child(disc)

	# Two opposing quadrants in the dark tone.
	for quadrant in [0, 2]:
		var wedge := Polygon2D.new()
		wedge.color = BALL_DARK
		var pts := PackedVector2Array()
		pts.append(Vector2.ZERO)
		var steps := 6
		for i in range(steps + 1):
			var a := (TAU / 4.0) * (float(quadrant) + float(i) / float(steps))
			pts.append(Vector2(cos(a), sin(a)) * RADIUS)
		wedge.polygon = pts
		spinner.add_child(wedge)

func reset_position(paddle_x: float):
	"""Park the ball, inactive, awaiting launch."""
	is_active = false
	is_parked = true
	park_offset_x = 0.0          # a fresh serve starts centred
	spin = 0.0
	velocity = Vector2.ZERO
	speed = min_speed
	collision_count = 0
	position = Vector2(paddle_x, PLAYFIELD.size.y - 42.0)

func rest_on_paddle(paddle) -> void:
	"""Sit the ball on the paddle's surface and ride it until launch.

	Called every physics frame while inactive so the ball tracks the paddle;
	previously it was parked once at reset, so moving the paddle before
	launching left the ball stranded where it spawned.
	"""
	var half_w: float = paddle.paddle_width / 2.0
	# Carry the ball along with the paddle at the offset it was caught at.
	var offset := clampf(park_offset_x, -half_w, half_w)
	position.x = clampf(paddle.position.x + offset, current_radius(),
		PLAYFIELD.size.x - current_radius())
	position.y = paddle.position.y - Paddle.PADDLE_HEIGHT / 2.0 - current_radius() - 1.0

func launch(paddle_x: float, paddle_vx: float = 0.0, paddle_ax: float = 0.0):
	"""Serve from rest.

	Angle follows where the ball sits on the paddle, plus english from the
	paddle's motion -- releasing mid-slide should not feel identical to
	releasing from a standstill.
	"""
	is_active = true
	is_parked = false
	collision_count = 0
	speed = min_speed
	var dir := _direction_from_paddle(paddle_x, Paddle.DEFAULT_WIDTH)
	dir = _apply_english(dir, paddle_vx, paddle_ax)
	velocity = dir * effective_speed()

func _apply_english(dir: Vector2, paddle_vx: float, paddle_ax: float = 0.0) -> Vector2:
	spin = clampf(paddle_vx * SPIN_FROM_VELOCITY + paddle_ax * SPIN_FROM_ACCEL,
		-MAX_SPIN, MAX_SPIN)
	if absf(paddle_vx) < 1.0:
		return _clamp_direction(dir)
	var english := clampf(paddle_vx / PADDLE_ENGLISH_SCALE, -MAX_ENGLISH, MAX_ENGLISH)
	var d := Vector2(dir.x + english, dir.y)
	d.y = -absf(d.y)          # english must never send the serve downward
	return _clamp_direction(d)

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

	# Spin curves the trajectory, then bleeds off.
	if absf(spin) > 0.01:
		velocity = _clamp_direction(velocity.rotated(spin * delta)) * effective_speed()
		spin = move_toward(spin, 0.0, SPIN_DECAY * delta)

	var remaining: Vector2 = velocity * delta
	var steps := 0
	# A pierced brick may only be damaged once per frame: the manual advance used
	# to leave the ball inside the same brick, so the substep loop re-collided
	# with it and applied damage twice in one pass.
	var pierced_this_frame: Array = []

	while steps < MAX_SUBSTEPS:
		steps += 1
		var collision := move_and_collide(remaining)
		if collision == null:
			break

		var normal := collision.get_normal()
		var collider := collision.get_collider()
		remaining = collision.get_remainder()

		if collider is Paddle:
			paddle_hit.emit(collider.position.x)
			if grab_enabled:
				# Hold the ball WHERE IT LANDED so the paddle can aim the release.
				park_offset_x = position.x - collider.position.x
				# Grab Paddle: hold the ball so the player can aim the next serve.
				velocity = Vector2.ZERO
				is_active = false
				is_parked = true
				rest_on_paddle(collider)
				return
			_bounce_off_paddle(collider)
		elif collider is Brick:
			if pierce_mode != Pierce.NONE and not collider.is_indestructible():
				if pierced_this_frame.has(collider):
					break
				pierced_this_frame.append(collider)
				# Pass THROUGH rather than bouncing.
				brick_hit.emit(collider)
				if pierce_mode == Pierce.FIRE:
					collider.destroy()
				else:
					collider.take_damage(1)
				_register_impact()
				# Step clear of the brick. This MUST fully exit the brick's
				# expanded bounds: move_and_collide on a body that begins the
				# sweep already overlapping performs depenetration and reports
				# NO collision, so a short step makes the ball phase through the
				# rest of the row destroying nothing.
				var step := _exit_step(position, velocity.normalized(), collider.position)
				position += velocity.normalized() * step
				# Never let the manual write place the ball inside a wall body.
				var r := current_radius()
				position.x = clampf(position.x, r, PLAYFIELD.size.x - r)
				position.y = maxf(position.y, r)
				remaining = remaining.normalized() * maxf(remaining.length() - step, 0.0)
				continue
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

	var spinner := get_node_or_null("Spinner")
	if spinner:
		# Roll direction follows horizontal travel, like a real ball would.
		spinner.rotation += velocity.x * delta * 0.02

	if position.y > loss_threshold:
		is_active = false
		is_parked = false
		ball_lost.emit(self)

func _exit_step(from: Vector2, dir: Vector2, brick_pos: Vector2) -> float:
	"""Distance along `dir` that fully clears a brick, ball radius included.

	The previous constant was Brick.BRICK_SIZE.length() * 0.5 + r + 1 = 27.02 px.
	Clearing a 38 px brick travelling horizontally needs 38 + 2r = 48 px, and
	vertically 18 + 2r = 28 px, so the constant was short on BOTH axes and the
	ball ended each pierce still inside the brick. Computed exactly instead:
	the ray/AABB exit distance against the brick expanded by the ball radius.
	"""
	var half: Vector2 = Brick.BRICK_SIZE / 2.0 + Vector2.ONE * current_radius()
	var t := 0.0
	for axis in 2:
		var d: float = dir[axis]
		if absf(d) < 0.0001:
			continue
		var edge: float = brick_pos[axis] + (half[axis] if d > 0.0 else -half[axis])
		t = maxf(t, (edge - from[axis]) / d)
	return maxf(t, 0.0) + 1.0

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

	# English from a moving paddle.
	var pvx: float = paddle.velocity_x if "velocity_x" in paddle else 0.0
	var pax: float = paddle.accel_x if "accel_x" in paddle else 0.0
	dir = _apply_english(dir, pvx, pax)
	velocity = _clamp_direction(dir) * effective_speed()
	_register_impact()
	# Nudge clear so a slow ball cannot re-collide with the paddle next frame.
	position.y = minf(position.y, paddle.position.y - Paddle.PADDLE_HEIGHT / 2.0 - current_radius() - 1.0)

func _register_impact():
	collision_count += 1
	if collision_count % 8 == 0:
		speed = minf(speed + speed_increment, max_speed)
		velocity = velocity.normalized() * effective_speed()

func _enforce_bounds():
	"""Failsafe only. Real bounces come from the wall bodies."""
	var r := current_radius()
	if position.x < r:
		position.x = r
		velocity.x = absf(velocity.x)
	elif position.x > PLAYFIELD.size.x - r:
		position.x = PLAYFIELD.size.x - r
		velocity.x = -absf(velocity.x)
	if position.y < r:
		position.y = r
		velocity.y = absf(velocity.y)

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
const Rules = preload("res://scripts/rules.gd")
const PLAYFIELD := Rect2(Vector2.ZERO, PlayfieldCfg.SIZE)
const RADIUS := 5.0
## Physics layers (named in project.godot). Walls, bricks and the paddle are
## on the world layer. A ball lives on its own layer and looks only at the
## world: the original moves every ball on its own, so balls pass through each
## other. Sharing one layer made them bounce off each other, and a pair could
## jam against a wall for good (D-065).
const WORLD_LAYER := 1
const BALL_LAYER := 2
## Two-tone checkered ball, after the classic arcade look. Drawn from generated
## geometry -- no reference artwork is copied.
const BALL_LIGHT := Color(0.96, 0.96, 0.94)
const BALL_DARK := Color(0.86, 0.16, 0.16)
## A fireball, in either rule set, looks the part and trails flame.
const FIRE_LIGHT := Color(1.0, 0.82, 0.30)
const FIRE_DARK := Color(0.95, 0.30, 0.05)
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

## --- Classic motion (the original's rules; see docs/RULESETS.md) -----------
## The original moves the ball in whole pixels per frame at 60 fps. Speed is an
## integer LEVEL, and the velocity is rebuilt from the paddle angle and level,
## truncated to integers -- so a level-5 ball travels (1,-4) at 75 degrees and
## (4,-3) at 135. Those truncations are the original's feel, so they are kept.
const CLASSIC_FPS := 60.0
const CLASSIC_START_LEVEL := 5
const CLASSIC_MIN_LEVEL := 4
const CLASSIC_MAX_LEVEL := 9
## A paddle hit raises the level once the ball has struck walls or bricks more
## than this many times since the last raise.
const CLASSIC_RAMP_BOUNCES := 40
## Wall/brick strikes without touching the paddle before the board is zapped.
const CLASSIC_STALL_BOUNCES := 300
## [upper bound as a fraction of paddle width from its left edge, angle]. Angles
## use the original's convention: 0 = right, 90 = straight up. There is no 90.
const CLASSIC_ZONES := [[0.07, 150.0], [0.2, 135.0], [0.35, 120.0], [0.5, 105.0],
	[0.65, 75.0], [0.8, 60.0], [0.93, 45.0]]
const CLASSIC_EDGE_ANGLE := 30.0
## The original rests a fresh ball just right of the paddle's centre, so every
## serve leaves at 75 degrees, up and to the right.
const CLASSIC_SERVE_OFFSET := RADIUS
## A grabbed ball is held no further out than this share of the half-width.
const CLASSIC_GRAB_REACH := 0.8

var classic_level: int = CLASSIC_START_LEVEL
var classic_angle: float = 75.0
## Wall and brick strikes since the level last rose.
var bounce_count: int = 0
## Wall and brick strikes since the paddle last touched the ball.
var stall_bounces: int = 0
## Classic Fireball: every brick touched becomes an explosive and goes off.
var classic_fire: bool = false: set = _set_classic_fire
## Classic Thru Brick: passes through every brick, indestructible ones too,
## destroying each outright.
var classic_thru: bool = false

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
	# Classic speed is a level, not a multiplier: resetting the multiplier must
	# not overwrite a classic velocity with 320 px/s.
	if is_active and velocity != Vector2.ZERO and Rules.on("modern_speed"):
		velocity = velocity.normalized() * effective_speed()

func effective_speed() -> float:
	return speed * speed_multiplier

var is_active: bool = false
## True only between reset_position() and launch(): the ball is sitting on the
## paddle waiting to be served. Distinct from `not is_active`, which is also
## true during the post-death pause before the next ball is served.
var is_parked: bool = false
var pierce_mode: int = Pierce.NONE: set = _set_pierce_mode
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
## Too many strikes without touching the paddle (classic anti-stall).
signal stalled(ball)

func _ready():
	add_to_group("ball")
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	collision_layer = BALL_LAYER
	collision_mask = WORLD_LAYER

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

var _disc: Polygon2D
var _wedges: Array = []
var _flames: CPUParticles2D

func _set_classic_fire(value: bool) -> void:
	classic_fire = value
	_refresh_look()

func _set_pierce_mode(value: int) -> void:
	pierce_mode = value
	_refresh_look()

func is_fiery() -> bool:
	return classic_fire or pierce_mode == Pierce.FIRE

func _refresh_look() -> void:
	if _disc == null:
		return
	var fire := is_fiery()
	_disc.color = FIRE_LIGHT if fire else BALL_LIGHT
	for w in _wedges:
		w.color = FIRE_DARK if fire else BALL_DARK
	if _flames:
		_flames.emitting = fire

func _build_flames() -> void:
	"""Embers shed behind a fireball, as the original's fire ball did."""
	_flames = CPUParticles2D.new()
	_flames.name = "Flames"
	_flames.emitting = false
	_flames.amount = 18
	_flames.lifetime = 0.35
	_flames.local_coords = false
	_flames.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_flames.emission_sphere_radius = RADIUS * 0.8
	_flames.direction = Vector2(0, -1)
	_flames.spread = 180.0
	_flames.gravity = Vector2(0, -30)
	_flames.initial_velocity_min = 4.0
	_flames.initial_velocity_max = 18.0
	_flames.scale_amount_min = 1.5
	_flames.scale_amount_max = 3.0
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.85, 0.35, 0.9))
	ramp.set_color(1, Color(0.9, 0.15, 0.0, 0.0))
	_flames.color_ramp = ramp
	add_child(_flames)
	move_child(_flames, 0)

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
	_disc = disc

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
		_wedges.append(wedge)
	_build_flames()
	_refresh_look()

func reset_position(paddle_x: float):
	"""Park the ball, inactive, awaiting launch."""
	is_active = false
	is_parked = true
	# A smooth-angle serve starts centred; a classic one sits just right of
	# centre so it always leaves at 75 degrees.
	park_offset_x = 0.0 if Rules.on("smooth_angles") else CLASSIC_SERVE_OFFSET
	spin = 0.0
	velocity = Vector2.ZERO
	speed = min_speed
	collision_count = 0
	classic_level = CLASSIC_START_LEVEL
	classic_angle = 75.0
	bounce_count = 0
	stall_bounces = 0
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

func launch(paddle_x: float, paddle_vx: float = 0.0, paddle_ax: float = 0.0,
		paddle_width: float = Paddle.DEFAULT_WIDTH):
	"""Serve from rest, or release from Grab Paddle.

	Angle follows where the ball sits on the paddle, plus english from the
	paddle's motion when that addon is on.

	The classic speed level survives a Grab release, as in the original. The
	modern speed curve keeps its old behaviour and restarts from serve speed.
	"""
	is_active = true
	is_parked = false
	if Rules.on("modern_speed"):
		collision_count = 0
		speed = min_speed
	var dir: Vector2
	if Rules.on("smooth_angles"):
		dir = _direction_from_paddle(paddle_x, Paddle.DEFAULT_WIDTH)
		classic_angle = _angle_of(dir)
	else:
		classic_angle = _classic_zone_angle(paddle_x, paddle_width)
		dir = _dir_of(classic_angle)
	_leave_paddle(dir, paddle_vx, paddle_ax, false)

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

	# The original counts any overlap with the paddle while the ball falls as a
	# paddle hit, the paddle's ends included. The sweep below only sees the
	# paddle ahead of the ball. A ball caught between the paddle's end and a
	# wall, with no room to pass, was blocked by the paddle, but the sweep
	# named the wall it rested on, so it was never returned and hung there
	# frozen for as long as the paddle stayed put (D-066).
	if velocity.y > 0.0:
		var touched := _touching_paddle()
		if touched != null and _hit_paddle(touched):
			return

	# Spin curves the trajectory, then bleeds off.
	if absf(spin) > 0.01:
		var mag: float = effective_speed() if Rules.on("modern_speed") else velocity.length()
		velocity = _clamp_direction(velocity.rotated(spin * delta)) * mag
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
			if _hit_paddle(collider):
				return
		elif collider is Brick:
			var pre_bounce := velocity
			_stamp(collider, pre_bounce)
			if not Rules.on("modern_powerups"):
				if classic_thru:
					if pierced_this_frame.has(collider):
						break
					pierced_this_frame.append(collider)
					brick_hit.emit(collider)
					_classic_strike(collider)
					_count_bounce()
					remaining = _step_through(collider, remaining)
					continue
				_bounce(normal)
				_count_bounce()
				_register_impact()
				brick_hit.emit(collider)
				_classic_strike(collider)
			elif pierce_mode != Pierce.NONE and not collider.is_indestructible():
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
				_count_bounce()
				remaining = _step_through(collider, remaining)
				continue
			else:
				_bounce(normal)
				_register_impact()
				_count_bounce()
				brick_hit.emit(collider)
				collider.take_damage(1)
		else:
			_bounce(normal)
			_count_bounce()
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

func _step_through(collider, remaining: Vector2) -> Vector2:
	"""Carry a piercing ball clear of the brick it just passed through.

	This MUST fully exit the brick's expanded bounds: move_and_collide on a body
	that begins the sweep already overlapping performs depenetration and reports
	NO collision, so a short step makes the ball phase through the rest of the
	row destroying nothing.
	"""
	var step := _exit_step(position, velocity.normalized(), collider.position)
	position += velocity.normalized() * step
	# Never let the manual write place the ball inside a wall body.
	var r := current_radius()
	position.x = clampf(position.x, r, PLAYFIELD.size.x - r)
	position.y = maxf(position.y, r)
	return remaining.normalized() * maxf(remaining.length() - step, 0.0)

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
	if Rules.on("modern_speed"):
		velocity = _clamp_direction(velocity.bounce(normal)) * effective_speed()
		return
	# Classic: the original only ever flips the sign of dx or dy, so the
	# integer components -- and the speed -- survive every bounce. A circle
	# meeting a brick corner reports a diagonal normal; flip the axis the ball
	# was actually travelling into.
	var into_x := velocity.x * normal.x < 0.0
	var into_y := velocity.y * normal.y < 0.0
	var flip_x: bool = absf(normal.x) > absf(normal.y)
	if into_x != into_y:
		flip_x = into_x
	if flip_x:
		velocity.x = absf(velocity.x) * signf(normal.x)
	else:
		velocity.y = absf(velocity.y) * signf(normal.y)
	if Rules.on("english_spin") or Rules.on("smooth_angles"):
		velocity = _clamp_direction(velocity) * velocity.length()

func _touching_paddle() -> Paddle:
	"""The paddle, if this ball touches it now."""
	var p := get_tree().get_first_node_in_group("paddle") as Paddle
	if p == null or p.get_parent() != get_parent():
		return null
	var half := Vector2(p.paddle_width, Paddle.PADDLE_HEIGHT) / 2.0
	var nearest := position.clamp(p.position - half, p.position + half)
	return p if position.distance_to(nearest) <= current_radius() + safe_margin else null

func _hit_paddle(paddle: Paddle) -> bool:
	"""Return the ball from the paddle. True if Grab Paddle holds it instead."""
	paddle_hit.emit(paddle.position.x)
	# The original counts the touch, and may raise the level, before it
	# decides whether Grab holds the ball.
	_paddle_touch()
	if grab_enabled:
		# Hold the ball WHERE IT LANDED so the paddle can aim the release.
		park_offset_x = position.x - paddle.position.x
		if not Rules.on("modern_powerups"):
			var reach: float = paddle.paddle_width / 2.0 * CLASSIC_GRAB_REACH
			park_offset_x = clampf(park_offset_x, -reach, reach)
		# Grab Paddle: hold the ball so the player can aim the next serve.
		velocity = Vector2.ZERO
		is_active = false
		is_parked = true
		rest_on_paddle(paddle)
		return true
	_bounce_off_paddle(paddle)
	return false

func _bounce_off_paddle(paddle):
	"""Paddle contact steers the ball by impact position.

	This previously called launch_from_paddle(), which reset collision_count
	(so speed never ramped) and re-launched the ball on every frame of contact.
	"""
	var width: float = paddle.paddle_width if "paddle_width" in paddle else Paddle.DEFAULT_WIDTH
	var dir: Vector2
	if Rules.on("smooth_angles"):
		dir = _direction_from_paddle(paddle.position.x, width)
		# Always leave the paddle travelling upward.
		dir.y = -absf(dir.y)

		# ANTI-STALL: a dead-centre hit yields a perfectly vertical ball, which
		# can drill one column and then bounce up/down forever in the empty
		# channel without ever hitting anything. Apply a small deterministic bias
		# (sign alternates with impact count, so it stays reproducible) to break
		# the loop. Classic zones need none: the original has no vertical angle.
		if absf(dir.x) < MIN_HORIZONTAL_BIAS:
			var bias_sign := 1.0 if (collision_count % 2 == 0) else -1.0
			dir.x = MIN_HORIZONTAL_BIAS * bias_sign
			dir = dir.normalized()
		classic_angle = _angle_of(dir)
	else:
		classic_angle = _classic_zone_angle(paddle.position.x, width)
		dir = _dir_of(classic_angle)

	var pvx: float = paddle.velocity_x if "velocity_x" in paddle else 0.0
	var pax: float = paddle.accel_x if "accel_x" in paddle else 0.0
	_leave_paddle(dir, pvx, pax, true)
	_register_impact()
	# Nudge clear so a slow ball cannot re-collide with the paddle next frame.
	position.y = minf(position.y, paddle.position.y - Paddle.PADDLE_HEIGHT / 2.0 - current_radius() - 1.0)

func _register_impact():
	collision_count += 1
	if Rules.on("modern_speed") and collision_count % 8 == 0:
		speed = minf(speed + speed_increment, max_speed)
		velocity = velocity.normalized() * effective_speed()

# ------------------------------------------------------------- classic model

static func classic_velocity(angle_deg: float, level: int) -> Vector2:
	"""The original's velocity for a paddle angle and speed level, in px/sec.

	Its sine/cosine tables hold int(value * 1024) computed with pi = 3.14159;
	dx gets an extra 1.2x; both components are truncated toward zero.
	"""
	var a := angle_deg * 3.14159 / 180.0
	var c := float(int(cos(a) * 1024.0)) / 1024.0
	var s := float(int(sin(a) * 1024.0)) / 1024.0
	var dx := int(c * level * 1.2)
	var dy := int(-s * level)
	return Vector2(dx, dy) * CLASSIC_FPS

static func _dir_of(angle_deg: float) -> Vector2:
	var a := deg_to_rad(angle_deg)
	return Vector2(cos(a), -sin(a))

static func _angle_of(dir: Vector2) -> float:
	return rad_to_deg(atan2(-dir.y, dir.x))

func _classic_zone_angle(paddle_x: float, paddle_width: float) -> float:
	var left := paddle_x - paddle_width / 2.0
	var ratio := (position.x - left) / maxf(paddle_width, 1.0)
	for zone in CLASSIC_ZONES:
		if ratio <= zone[0]:
			return zone[1]
	return CLASSIC_EDGE_ANGLE

func _leave_paddle(dir: Vector2, paddle_vx: float, paddle_ax: float, is_return: bool) -> void:
	"""Set the outgoing velocity for a serve (is_return false) or a paddle return."""
	var english := Rules.on("english_spin")
	if english:
		dir = _apply_english(dir, paddle_vx, paddle_ax)
	else:
		spin = 0.0
	if Rules.on("modern_speed"):
		# Bit-for-bit what the remixed rules always did: a serve used english's
		# (already clamped) output as is, a return clamped it once more. A
		# second normalise moves the last float bits, and runs then diverge.
		if english and not is_return:
			velocity = dir * effective_speed()
		else:
			velocity = _clamp_direction(dir) * effective_speed()
	elif english or Rules.on("smooth_angles"):
		# Arbitrary heading, classic magnitude for the nearest original angle.
		velocity = _clamp_direction(dir) * classic_velocity(classic_angle, classic_level).length()
		classic_angle = _angle_of(velocity)
	else:
		velocity = classic_velocity(classic_angle, classic_level)

func _paddle_touch() -> void:
	stall_bounces = 0
	if not Rules.on("modern_speed") and bounce_count > CLASSIC_RAMP_BOUNCES:
		classic_level = mini(classic_level + 1, CLASSIC_MAX_LEVEL)
		bounce_count = 0

func _count_bounce() -> void:
	bounce_count += 1
	stall_bounces += 1
	if stall_bounces > CLASSIC_STALL_BOUNCES:
		stall_bounces = 0
		stalled.emit(self)

func set_classic_level(level: int) -> void:
	"""Classic Fast/Slow: change level, keep heading signs (as the original does)."""
	classic_level = clampi(level, CLASSIC_MIN_LEVEL, CLASSIC_MAX_LEVEL)
	if not is_active or velocity == Vector2.ZERO:
		return
	var v := classic_velocity(classic_angle, classic_level)
	velocity = Vector2(absf(v.x) * (1.0 if velocity.x > 0.0 else -1.0),
		absf(v.y) * (1.0 if velocity.y > 0.0 else -1.0))

func speed_level() -> int:
	"""Speed as the original's 4..9 level, whichever speed model is running."""
	if not Rules.on("modern_speed"):
		return classic_level
	return clampi(roundi(5.0 + (effective_speed() - 320.0) / 80.0),
		CLASSIC_MIN_LEVEL, CLASSIC_MAX_LEVEL)

func speed_fraction() -> float:
	"""0 at serve speed, 1 at top speed."""
	if not Rules.on("modern_speed"):
		return clampf(float(classic_level - CLASSIC_START_LEVEL)
			/ float(CLASSIC_MAX_LEVEL - CLASSIC_START_LEVEL), 0.0, 1.0)
	var span: float = maxf(1.0, max_speed - min_speed)
	return clampf((effective_speed() - min_speed) / span, 0.0, 1.0)

func _stamp(brick, pre_bounce: Vector2) -> void:
	brick.last_hit_by = Brick.Hit.BALL
	brick.hit_level = speed_level()
	brick.hit_velocity = pre_bounce

func _classic_strike(brick) -> void:
	"""Classic brick contact: Fireball ignites, Thru destroys outright."""
	if classic_fire:
		brick.ignite()
	if classic_thru:
		brick.smash()
	else:
		brick.take_damage(1)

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

extends Node
class_name PowerUpManager

## Owns active power-up effects and their durations.
##
## Multiball now spawns real Ball instances. The previous ExtraBall class was a
## second, divergent physics implementation (Area2D, frame-based motion, no
## collision shape, no visual) that could never hit anything and moved at
## 200 px/FRAME. It has been deleted rather than patched.

const PowerUpScript = preload("res://scripts/powerup.gd")
const BallScript = preload("res://scripts/ball.gd")

const EXPANDED_WIDTH := 100.0
const SHRUNK_WIDTH := 38.0
const SLOW_MULTIPLIER := 0.62
const FAST_MULTIPLIER := 1.45
const MAX_EXTRA_BALLS := 6

var effect_timers: Dictionary = {}
var extra_balls: Array = []

var paddle
var ball
var game

signal powerup_activated(type: int, duration: float)
signal powerup_expired(type: int)

func setup(p, b, g):
	paddle = p
	ball = b
	game = g

func activate_powerup(powerup_type: int):
	var duration := 0.0
	var already_active: bool = effect_timers.has(powerup_type)

	match powerup_type:
		PowerUpScript.Type.EXPAND_PADDLE:
			_clear_conflicting(PowerUpScript.Type.SHRINK_PADDLE)
			paddle.paddle_width = EXPANDED_WIDTH
			duration = 12.0
		PowerUpScript.Type.SHRINK_PADDLE:
			_clear_conflicting(PowerUpScript.Type.EXPAND_PADDLE)
			paddle.paddle_width = SHRUNK_WIDTH
			duration = 10.0
		PowerUpScript.Type.SLOW_BALL:
			_clear_conflicting(PowerUpScript.Type.FAST_BALL)
			_set_speed_multiplier(SLOW_MULTIPLIER)
			duration = 8.0
		PowerUpScript.Type.FAST_BALL:
			_clear_conflicting(PowerUpScript.Type.SLOW_BALL)
			_set_speed_multiplier(FAST_MULTIPLIER)
			duration = 12.0
		PowerUpScript.Type.EXTRA_LIFE:
			game.grant_extra_life()
			powerup_activated.emit(powerup_type, 0.0)
			return
		PowerUpScript.Type.MULTIBALL:
			if not already_active:
				_multiball()
			duration = 20.0
		_:
			return

	if duration > 0.0:
		effect_timers[powerup_type] = duration
		powerup_activated.emit(powerup_type, duration)

func _clear_conflicting(other_type: int):
	"""Drop a mutually exclusive effect without running its restore step.

	Restores are applied absolutely (not by inverse arithmetic), so simply
	forgetting the timer is safe and avoids compounding.
	"""
	if effect_timers.has(other_type):
		effect_timers.erase(other_type)
		powerup_expired.emit(other_type)

func _set_speed_multiplier(value: float):
	for b in _all_balls():
		b.speed_multiplier = value

func _all_balls() -> Array:
	var balls := []
	if is_instance_valid(ball):
		balls.append(ball)
	for b in extra_balls:
		if is_instance_valid(b):
			balls.append(b)
	return balls

func _physics_process(delta):
	if effect_timers.is_empty():
		return
	# Iterate a copy: _expire_powerup mutates effect_timers.
	var expired := []
	for effect_type in effect_timers.keys():
		effect_timers[effect_type] -= delta
		if effect_timers[effect_type] <= 0.0:
			expired.append(effect_type)
	for effect_type in expired:
		_expire_powerup(effect_type)

func _expire_powerup(powerup_type: int):
	effect_timers.erase(powerup_type)

	match powerup_type:
		PowerUpScript.Type.EXPAND_PADDLE, PowerUpScript.Type.SHRINK_PADDLE:
			# Absolute restore, never inverse arithmetic.
			paddle.paddle_width = paddle.DEFAULT_WIDTH
		PowerUpScript.Type.SLOW_BALL, PowerUpScript.Type.FAST_BALL:
			_set_speed_multiplier(1.0)
		PowerUpScript.Type.MULTIBALL:
			pass  # extra balls persist until individually lost

	powerup_expired.emit(powerup_type)

func _multiball():
	"""Split into two additional balls flanking the primary ball's heading."""
	if not is_instance_valid(ball) or not ball.is_active:
		return
	var base_dir: Vector2 = ball.velocity.normalized()
	if base_dir == Vector2.ZERO:
		base_dir = Vector2(0, -1)
	for angle_deg in [-28.0, 28.0]:
		if extra_balls.size() >= MAX_EXTRA_BALLS:
			break
		_spawn_extra_ball(base_dir.rotated(deg_to_rad(angle_deg)))

func _spawn_extra_ball(direction: Vector2):
	var extra: Ball = BallScript.new()
	extra.is_primary = false
	extra.position = ball.position
	game.playfield.add_child(extra)

	extra.speed = ball.speed
	extra.speed_multiplier = ball.speed_multiplier
	extra.is_active = true
	extra.velocity = direction.normalized() * extra.effective_speed()

	extra.brick_hit.connect(game._on_brick_hit)
	extra.paddle_hit.connect(game._on_paddle_hit)
	extra.wall_hit.connect(game._on_wall_hit)
	extra.ball_lost.connect(_on_extra_ball_lost)

	extra_balls.append(extra)

func take_alive_extra_ball():
	"""Hand an in-play extra ball to Game so it can be promoted to primary.

	Used when the primary ball is lost while multiball survivors remain: the
	player must not lose a life while a ball is still in play.
	"""
	for b in extra_balls:
		if is_instance_valid(b) and b.is_active:
			extra_balls.erase(b)
			if b.ball_lost.is_connected(_on_extra_ball_lost):
				b.ball_lost.disconnect(_on_extra_ball_lost)
			return b
	return null

func _on_extra_ball_lost(lost_ball):
	"""Extra balls cost no life; they simply leave play."""
	extra_balls.erase(lost_ball)
	if is_instance_valid(lost_ball):
		lost_ball.queue_free()

func clear_all():
	"""Reset every effect and remove extra balls (board change / new life)."""
	for effect_type in effect_timers.keys():
		powerup_expired.emit(effect_type)
	effect_timers.clear()

	for b in extra_balls:
		if is_instance_valid(b):
			b.queue_free()
	extra_balls.clear()

	if is_instance_valid(paddle):
		paddle.paddle_width = paddle.DEFAULT_WIDTH
	if is_instance_valid(ball):
		ball.speed_multiplier = 1.0

func active_ball_count() -> int:
	var n := 0
	if is_instance_valid(ball) and ball.is_active:
		n += 1
	for b in extra_balls:
		if is_instance_valid(b) and b.is_active:
			n += 1
	return n

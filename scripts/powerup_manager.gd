extends Node
class_name PowerUpManager

## Owns active power-up effects and their durations.
## Semantics and conflict rules: docs/POWERUP_INTERACTIONS.md (remixed) and
## docs/RULESETS.md (classic).
##
## Two rule sets live here. CLASSIC follows the original: no timers (an effect
## lasts until a life is lost or the board changes), stepwise paddle sizes,
## Split doubles every ball. REMIXED is this project's own version. The
## "modern_powerups", "modern_speed" and "timed_powerups" addons choose.
##
## Split Ball spawns real Ball instances. The previous ExtraBall class was a
## second, divergent physics implementation (Area2D, no collision shape, no
## visual, 200 px/FRAME) that could never hit anything; it was deleted.

const PowerUpScript = preload("res://scripts/powerup.gd")
const BallScript = preload("res://scripts/ball.gd")
const Rules = preload("res://scripts/rules.gd")

const EXPANDED_WIDTH := 100.0
const SHRUNK_WIDTH := 38.0
const SUPER_SHRUNK_WIDTH := 24.0
const SLOW_MULTIPLIER := 0.62
const FAST_MULTIPLIER := 1.45
const SHRUNK_BALL_SCALE := 0.6
const MAX_EXTRA_BALLS := 6
## The original has no ball cap: Split doubles every ball, every time. This is
## a safety limit only, far above anything a player keeps alive.
const CLASSIC_BALL_LIMIT := 64
## Classic paddle sizes step by one base width, up to four of them.
const CLASSIC_MAX_WIDTHS := 4

## Remixed rules: acquiring one cancels the others in its group. Classic rules
## use only the paddle-size group, and only so one timer governs the size.
const PADDLE_WIDTH_GROUP := [
	PowerUpScript.Type.EXPAND_PADDLE,
	PowerUpScript.Type.SHRINK_PADDLE,
	PowerUpScript.Type.SUPER_SHRINK,
]
const BALL_SPEED_GROUP := [
	PowerUpScript.Type.FAST_BALL,
	PowerUpScript.Type.SLOW_BALL,
]
const PIERCE_GROUP := [
	PowerUpScript.Type.THRU_BRICK,
	PowerUpScript.Type.FIREBALL,
]

const DURATIONS := {
	PowerUpScript.Type.EXPAND_PADDLE: 14.0,
	PowerUpScript.Type.SHRINK_PADDLE: 10.0,
	PowerUpScript.Type.SUPER_SHRINK: 8.0,
	PowerUpScript.Type.GRAB_PADDLE: 16.0,
	PowerUpScript.Type.SHOOTING_PADDLE: 12.0,
	PowerUpScript.Type.SHRINK_BALL: 12.0,
	PowerUpScript.Type.FAST_BALL: 12.0,
	PowerUpScript.Type.SLOW_BALL: 10.0,
	PowerUpScript.Type.FIREBALL: 9.0,
	PowerUpScript.Type.THRU_BRICK: 11.0,
	PowerUpScript.Type.FALLING_BRICKS: 9.0,
}

## Effect -> seconds left. INF when timed power-ups are off: the effect then
## lasts until a life is lost or the board changes, as in the original.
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

func is_active(t: int) -> bool:
	return effect_timers.has(t)

# ------------------------------------------------------------------ activation

func activate_powerup(powerup_type: int):
	var T = PowerUpScript.Type
	# Fast and Slow follow the SPEED model, whichever power-up rules are on.
	if powerup_type == T.FAST_BALL or powerup_type == T.SLOW_BALL:
		_activate_speed(powerup_type)
	elif Rules.on("modern_powerups"):
		_activate_remixed(powerup_type)
	else:
		_activate_classic(powerup_type)

func _duration(powerup_type: int) -> float:
	return DURATIONS.get(powerup_type, 10.0) if Rules.on("timed_powerups") else INF

func _start(powerup_type: int) -> void:
	var duration := _duration(powerup_type)
	effect_timers[powerup_type] = duration
	powerup_activated.emit(powerup_type, duration if is_finite(duration) else 0.0)

func _activate_speed(powerup_type: int) -> void:
	var T = PowerUpScript.Type
	if Rules.on("modern_speed"):
		_cancel_group(powerup_type, BALL_SPEED_GROUP)
		_set_all_balls("speed_multiplier",
			FAST_MULTIPLIER if powerup_type == T.FAST_BALL else SLOW_MULTIPLIER)
		_start(powerup_type)
		return
	# Classic: an instant change of level. Slow drops every ball to level 4;
	# Fast adds two, capped at 9.
	for b in all_balls():
		if powerup_type == T.SLOW_BALL:
			b.set_classic_level(BallScript.CLASSIC_MIN_LEVEL)
		else:
			b.set_classic_level(b.classic_level + 2)
	# The original's Slow also swaps a shrunken ball back to the normal sprite.
	if powerup_type == T.SLOW_BALL and not Rules.on("modern_powerups") \
			and effect_timers.has(T.SHRINK_BALL):
		end_effect(T.SHRINK_BALL)
	powerup_activated.emit(powerup_type, 0.0)

func _activate_classic(powerup_type: int) -> void:
	var T = PowerUpScript.Type
	match powerup_type:
		T.EXTRA_LIFE:
			game.grant_extra_life()
			# The original's Extra Life also disarms Guns, Grab and Thru Brick.
			for t in [T.SHOOTING_PADDLE, T.GRAB_PADDLE, T.THRU_BRICK]:
				if effect_timers.has(t):
					end_effect(t)
			powerup_activated.emit(powerup_type, 0.0); return
		T.KILL_PADDLE:
			powerup_activated.emit(powerup_type, 0.0)
			game.kill_paddle(); return
		T.LEVEL_WARP:
			powerup_activated.emit(powerup_type, 0.0)
			game.warp_level(); return
		T.ZAP_BRICKS:
			powerup_activated.emit(powerup_type, 0.0)
			game.soften_bricks(); return
		T.SET_OFF_EXPLODING:
			powerup_activated.emit(powerup_type, 0.0)
			game.set_off_exploding(); return
		T.MULTIPLY_EXPLODING:
			powerup_activated.emit(powerup_type, 0.0)
			game.multiply_exploding(); return
		T.SPLIT_BALL:
			_split_classic()
			powerup_activated.emit(powerup_type, 0.0); return
		T.EXPAND_PADDLE, T.SHRINK_PADDLE, T.SUPER_SHRINK:
			# The original releases a held ball before resizing.
			game.launch_ball()
			_cancel_group(powerup_type, PADDLE_WIDTH_GROUP)
			paddle.paddle_width = classic_width(powerup_type, paddle.paddle_width, paddle.base_width())
		T.GRAB_PADDLE:
			_set_all_balls("grab_enabled", true)
		T.SHOOTING_PADDLE:
			paddle.set_guns_active(true)
		T.SHRINK_BALL:
			# Small and fire are the same sprite slot in the original: each
			# replaces the other.
			if effect_timers.has(T.FIREBALL):
				end_effect(T.FIREBALL)
			_set_all_balls("radius_scale", SHRUNK_BALL_SCALE)
		T.FIREBALL:
			if effect_timers.has(T.SHRINK_BALL):
				end_effect(T.SHRINK_BALL)
			_set_all_balls("classic_fire", true)
		T.THRU_BRICK:
			_set_all_balls("classic_thru", true)
			paddle.bullets_pierce = true
		T.FALLING_BRICKS:
			game.set_falling_bricks(true)
		_:
			return
	_start(powerup_type)

static func classic_width(powerup_type: int, width: float, base: float) -> float:
	"""The original steps the paddle by one base width (max four), and shrinks
	to half the base once it is at or below the base. Its widths are integers,
	so the half rounds down (73 -> 36)."""
	var T = PowerUpScript.Type
	match powerup_type:
		T.EXPAND_PADDLE:
			if width < base:
				return base
			return minf(width + base, base * CLASSIC_MAX_WIDTHS)
		T.SHRINK_PADDLE:
			if width <= base:
				return floorf(base / 2.0)
			return width - base
		T.SUPER_SHRINK:
			return floorf(base / 2.0)
	return width

func _activate_remixed(powerup_type: int) -> void:
	var T = PowerUpScript.Type

	# --- INSTANT: fire once, no timer to expire.
	match powerup_type:
		T.EXTRA_LIFE:
			game.grant_extra_life()
			powerup_activated.emit(powerup_type, 0.0); return
		T.KILL_PADDLE:
			powerup_activated.emit(powerup_type, 0.0)
			game.kill_paddle(); return
		T.LEVEL_WARP:
			powerup_activated.emit(powerup_type, 0.0)
			game.warp_level(); return
		T.ZAP_BRICKS:
			powerup_activated.emit(powerup_type, 0.0)
			game.zap_bricks(); return
		T.SET_OFF_EXPLODING:
			powerup_activated.emit(powerup_type, 0.0)
			game.set_off_exploding(); return
		T.MULTIPLY_EXPLODING:
			powerup_activated.emit(powerup_type, 0.0)
			game.multiply_exploding(); return
		T.SPLIT_BALL:
			_split_ball()
			powerup_activated.emit(powerup_type, 0.0); return

	# --- TIMED: cancel conflicting effects, apply, start/refresh the timer.
	_cancel_group(powerup_type, PADDLE_WIDTH_GROUP)
	_cancel_group(powerup_type, BALL_SPEED_GROUP)
	_cancel_group(powerup_type, PIERCE_GROUP)

	match powerup_type:
		T.EXPAND_PADDLE: paddle.paddle_width = EXPANDED_WIDTH
		T.SHRINK_PADDLE: paddle.paddle_width = SHRUNK_WIDTH
		T.SUPER_SHRINK: paddle.paddle_width = SUPER_SHRUNK_WIDTH
		T.GRAB_PADDLE: _set_all_balls("grab_enabled", true)
		T.SHOOTING_PADDLE: paddle.set_guns_active(true)
		T.SHRINK_BALL: _set_all_balls("radius_scale", SHRUNK_BALL_SCALE)
		T.FIREBALL: _set_all_balls("pierce_mode", BallScript.Pierce.FIRE)
		T.THRU_BRICK: _set_all_balls("pierce_mode", BallScript.Pierce.THRU)
		T.FALLING_BRICKS: game.set_falling_bricks(true)
		_:
			return

	_start(powerup_type)

func _cancel_group(incoming: int, group: Array):
	"""Drop conflicting effects without running their restore step.

	Restores are applied ABSOLUTELY, never by inverse arithmetic, so simply
	forgetting the timer is safe and cannot compound.
	"""
	if incoming not in group:
		return
	for other in group:
		if other != incoming and effect_timers.has(other):
			effect_timers.erase(other)
			powerup_expired.emit(other)

# -------------------------------------------------------------------- ticking

func _physics_process(delta: float):
	if effect_timers.is_empty():
		return
	var expired := []
	for effect_type in effect_timers.keys():
		effect_timers[effect_type] -= delta
		if effect_timers[effect_type] <= 0.0:
			expired.append(effect_type)
	for effect_type in expired:
		_expire_powerup(effect_type)

func _expire_powerup(powerup_type: int):
	end_effect(powerup_type)

func end_effect(powerup_type: int):
	"""Undo one lasting effect, absolutely (never by inverse arithmetic)."""
	var T = PowerUpScript.Type
	effect_timers.erase(powerup_type)

	match powerup_type:
		T.EXPAND_PADDLE, T.SHRINK_PADDLE, T.SUPER_SHRINK:
			paddle.paddle_width = paddle.base_width()
		T.GRAB_PADDLE:
			_set_all_balls("grab_enabled", false)
		T.SHOOTING_PADDLE:
			paddle.set_guns_active(false)
		T.SHRINK_BALL:
			_set_all_balls("radius_scale", 1.0)
		T.FAST_BALL, T.SLOW_BALL:
			_set_all_balls("speed_multiplier", 1.0)
		T.FIREBALL:
			_set_all_balls("pierce_mode", BallScript.Pierce.NONE)
			_set_all_balls("classic_fire", false)
		T.THRU_BRICK:
			_set_all_balls("pierce_mode", BallScript.Pierce.NONE)
			_set_all_balls("classic_thru", false)
			paddle.bullets_pierce = false
		T.FALLING_BRICKS:
			game.set_falling_bricks(false)

	powerup_expired.emit(powerup_type)

# ---------------------------------------------------------------------- balls

func all_balls() -> Array:
	var balls := []
	if is_instance_valid(ball):
		balls.append(ball)
	for b in extra_balls:
		if is_instance_valid(b):
			balls.append(b)
	return balls

func _set_all_balls(property: String, value) -> void:
	for b in all_balls():
		b.set(property, value)

func _apply_active_effects_to(b) -> void:
	"""A newly spawned ball must inherit whatever ball modifiers are running."""
	var T = PowerUpScript.Type
	if is_active(T.FAST_BALL): b.speed_multiplier = FAST_MULTIPLIER
	elif is_active(T.SLOW_BALL): b.speed_multiplier = SLOW_MULTIPLIER
	if is_active(T.SHRINK_BALL): b.radius_scale = SHRUNK_BALL_SCALE
	if is_active(T.FIREBALL): b.pierce_mode = BallScript.Pierce.FIRE
	elif is_active(T.THRU_BRICK): b.pierce_mode = BallScript.Pierce.THRU
	if is_active(T.GRAB_PADDLE): b.grab_enabled = true
	b.classic_fire = is_active(T.FIREBALL) and not Rules.on("modern_powerups")
	b.classic_thru = is_active(T.THRU_BRICK) and not Rules.on("modern_powerups")

func _split_ball():
	"""Split Ball. If the ball is parked (just served, or held by Grab) the split
	used to silently do nothing; serve it first so the capsule always pays off."""
	if not is_instance_valid(ball):
		return
	if not ball.is_active:
		if ball.is_parked and is_instance_valid(game):
			game.launch_ball()
		if not ball.is_active:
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
	extra.classic_level = ball.classic_level
	extra.classic_angle = ball.classic_angle
	_apply_active_effects_to(extra)
	extra.is_active = true
	extra.is_parked = false
	var mag: float = extra.effective_speed() if Rules.on("modern_speed") else ball.velocity.length()
	extra.velocity = direction.normalized() * mag
	_wire_extra(extra)

func _split_classic():
	"""Classic Split Ball: every ball in play gains a twin travelling the mirror
	direction. A ball held on the paddle gets a held twin one level slower."""
	var sources := all_balls()
	var room: int = CLASSIC_BALL_LIMIT - sources.size()
	for src in sources:
		if room <= 0:
			break
		if not (src.is_active or src.is_parked):
			continue
		var twin: Ball = BallScript.new()
		twin.is_primary = false
		twin.position = src.position
		game.playfield.add_child(twin)
		for prop in ["speed", "speed_multiplier", "radius_scale", "pierce_mode",
				"grab_enabled", "classic_fire", "classic_thru", "classic_level",
				"classic_angle", "bounce_count", "stall_bounces", "collision_count",
				"is_active", "is_parked", "park_offset_x"]:
			twin.set(prop, src.get(prop))
		if src.is_parked:
			twin.classic_level = maxi(src.classic_level - 1, BallScript.CLASSIC_MIN_LEVEL)
		twin.velocity = Vector2(-src.velocity.x, src.velocity.y)
		_wire_extra(twin)
		room -= 1

func _wire_extra(extra) -> void:
	extra.brick_hit.connect(game._on_brick_hit)
	extra.paddle_hit.connect(game._on_paddle_hit)
	extra.wall_hit.connect(game._on_wall_hit)
	extra.stalled.connect(game._on_ball_stalled)
	extra.ball_lost.connect(_on_extra_ball_lost)
	extra_balls.append(extra)

func take_alive_extra_ball():
	"""Hand an in-play extra to Game so it can be promoted to primary.

	Used when the primary is lost while survivors remain: the player must not
	lose a life while a ball is still in play.
	"""
	for b in extra_balls:
		# A ball held by Grab Paddle is not is_active but is very much still in
		# play; treating it as gone spent a life while a ball was on the paddle.
		if is_instance_valid(b) and (b.is_active or b.is_parked):
			extra_balls.erase(b)
			if b.ball_lost.is_connected(_on_extra_ball_lost):
				b.ball_lost.disconnect(_on_extra_ball_lost)
			return b
	return null

func _on_extra_ball_lost(lost_ball):
	extra_balls.erase(lost_ball)
	if is_instance_valid(lost_ball):
		lost_ball.queue_free()

func active_ball_count() -> int:
	var n := 0
	for b in all_balls():
		if b.is_active:
			n += 1
	return n

func clear_all():
	"""Reset every effect and remove extra balls (life lost / board change)."""
	for effect_type in effect_timers.keys():
		powerup_expired.emit(effect_type)
	effect_timers.clear()

	for b in extra_balls:
		if is_instance_valid(b):
			b.queue_free()
	extra_balls.clear()

	if is_instance_valid(paddle):
		paddle.paddle_width = paddle.base_width()
		paddle.set_guns_active(false)
		paddle.bullets_pierce = false
	if is_instance_valid(ball):
		ball.speed_multiplier = 1.0
		ball.radius_scale = 1.0
		ball.pierce_mode = BallScript.Pierce.NONE
		ball.grab_enabled = false
		ball.classic_fire = false
		ball.classic_thru = false
	if is_instance_valid(game):
		game.set_falling_bricks(false)

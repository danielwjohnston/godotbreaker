extends Node
class_name PowerUpManager

# Preload scripts
var PowerUpScript = preload("res://scripts/powerup.gd")
var ExtraBallScript = preload("res://scripts/extra_ball.gd")

# Active power-up effects
var active_effects: Dictionary = {}
var effect_timers: Dictionary = {}
var extra_balls: Array = []

# References
var paddle
var ball
var game

signal powerup_activated(type: int, duration: float)
signal powerup_expired(type: int)

func _ready():
	# Will be connected by game.gd
	pass

func setup(p, b, g):
	"""Set up references from game."""
	paddle = p
	ball = b
	game = g

func activate_powerup(powerup_type: int):
	"""Activate a power-up effect."""
	var duration = 0.0

	var already_active = effect_timers.has(powerup_type)
	
	match powerup_type:
		PowerUpScript.Type.EXPAND_PADDLE:
			if not already_active: _expand_paddle()
			duration = 12.0
		PowerUpScript.Type.SHRINK_PADDLE:
			if not already_active: _shrink_paddle()
			duration = 10.0
		PowerUpScript.Type.SLOW_BALL:
			if not already_active: _slow_ball()
			duration = 8.0
		PowerUpScript.Type.FAST_BALL:
			if not already_active: _fast_ball()
			duration = 12.0
		PowerUpScript.Type.EXTRA_LIFE:
			_extra_life()
			return
		PowerUpScript.Type.MULTIBALL:
			_multiball()
			duration = 20.0
		PowerUpScript.Type.REVEAL_BRICKS:
			_reveal_bricks()
			return

	# Track active effect
	if duration > 0:
		active_effects[powerup_type] = duration
		effect_timers[powerup_type] = duration
		powerup_activated.emit(powerup_type, duration)

func _physics_process(delta):
	"""Update power-up timers."""
	var expired = []

	for effect_type in effect_timers.keys():
		effect_timers[effect_type] -= delta
		if effect_timers[effect_type] <= 0:
			expired.append(effect_type)

	# Expire effects
	for effect_type in expired:
		_expire_powerup(effect_type)

# Power-up implementations

func _expand_paddle():
	"""Increase paddle size."""
	paddle.paddle_width = 100.0

func _shrink_paddle():
	"""Decrease paddle size."""
	paddle.paddle_width = 35.0

func _slow_ball():
	"""Decrease ball speed."""
	ball.speed = ball.speed * 0.5
	ball.velocity = ball.velocity.normalized() * ball.speed

func _fast_ball():
	"""Increase ball speed."""
	ball.speed = ball.speed * 1.5
	ball.velocity = ball.velocity.normalized() * ball.speed

func _extra_life():
	"""Grant extra life."""
	game.lives += 1
	game.lives_changed.emit(game.lives)

func _multiball():
	"""Spawn additional balls."""
	# Spawn 2 extra balls at angles
	var angles = [30.0, -30.0]  # degrees
	for angle_deg in angles:
		var angle_rad = deg_to_rad(angle_deg)
		var direction = Vector2(cos(angle_rad), sin(angle_rad))
		_spawn_extra_ball(direction)

func _reveal_bricks():
	"""Spawn bonus bricks at random locations."""
	# Spawn 3 bonus standard bricks at random locations
	var brick_script = game.BrickScript
	var spacing = 60.0
	var start_x = 80.0
	var start_y = 150.0

	for i in range(3):
		var x = start_x + game.rng.randi() % 3 * spacing
		var y = start_y + game.rng.randi() % 2 * spacing
		var brick = brick_script.new()
		brick.position = Vector2(x, y)
		brick.setup("standard")
		brick.destroyed.connect(func(b): game._on_brick_destroyed(b))
		game.bricks_container.add_child(brick)
		game.bricks_remaining += 1

func _spawn_extra_ball(direction: Vector2):
	"""Spawn a new ball at paddle position."""
	var extra_ball = ExtraBallScript.new()
	extra_ball.position = paddle.position + Vector2(0, -30)
	extra_ball.setup(direction, game)
	game.bricks_container.add_child(extra_ball)

	# Connect signals
	extra_ball.brick_hit.connect(func(_pos): game._on_brick_hit(_pos))
	extra_ball.paddle_hit.connect(func(px): game._on_paddle_hit(px))
	extra_ball.ball_lost.connect(func(): extra_balls.erase(extra_ball))

	extra_balls.append(extra_ball)

func _expire_powerup(powerup_type: int):
	"""Expire a power-up and restore normal state."""
	active_effects.erase(powerup_type)
	effect_timers.erase(powerup_type)

	match powerup_type:
		PowerUpScript.Type.EXPAND_PADDLE:
			paddle.paddle_width = 60.0
		PowerUpScript.Type.SHRINK_PADDLE:
			paddle.paddle_width = 60.0
		PowerUpScript.Type.SLOW_BALL:
			ball.speed = ball.speed * 2.0
			ball.velocity = ball.velocity.normalized() * ball.speed
		PowerUpScript.Type.FAST_BALL:
			ball.speed = ball.speed / 1.5
			ball.velocity = ball.velocity.normalized() * ball.speed
		PowerUpScript.Type.MULTIBALL:
			# Extra balls continue to live until lost
			pass

	powerup_expired.emit(powerup_type)

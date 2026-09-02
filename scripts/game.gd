extends Node
class_name Game

# Preload scripts
var BrickScript = preload("res://scripts/brick.gd")
var PowerUpScript = preload("res://scripts/powerup.gd")
var PowerUpManagerScript = preload("res://scripts/powerup_manager.gd")
var AudioManagerScript = preload("res://scripts/audio_manager.gd")
var HUDScript = preload("res://scripts/hud.gd")
var GameOverScreenScript = preload("res://scripts/game_over_screen.gd")
var BrickExplosionScript = preload("res://scripts/brick_explosion.gd")
var BoardGeneratorScript = preload("res://scripts/board_generator.gd")
var CampaignManagerScript = preload("res://scripts/campaign_manager.gd")

# Game state
var score: int = 0
var lives: int = 3
var bricks_remaining: int = 0
var is_game_over: bool = false
var is_board_complete_flag: bool = false
var current_level: int = 1
var board_generator
var campaign_manager
var use_campaign_mode: bool = false

# Managers
var rng = RandomNumberGenerator.new()
var audio_manager
var powerup_manager

# References
@onready var paddle = %Paddle
@onready var ball = %Ball
@onready var bricks_container = %Bricks

# HUD
var camera: Camera2D
var shake_intensity: float = 0.0
var shake_decay: float = 5.0
var hud: CanvasLayer
var game_over_screen: CanvasLayer

signal score_changed(new_score: int)
signal lives_changed(new_lives: int)
signal game_over

func _ready():
	rng.seed = hash("DXBALL")

	process_mode = Node.PROCESS_MODE_ALWAYS
	if has_node("Playfield"):
		$Playfield.process_mode = Node.PROCESS_MODE_PAUSABLE

	# Initialize Camera for screen shake
	camera = Camera2D.new()
	camera.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	camera.position = Vector2(0, 0)
	add_child(camera)

	# Initialize managers
	audio_manager = AudioManagerScript.new()
	add_child(audio_manager)

	powerup_manager = PowerUpManagerScript.new()
	add_child(powerup_manager)
	powerup_manager.setup(paddle, ball, self)

	# Initialize HUD
	hud = HUDScript.new()
	add_child(hud)
	hud.connect_to_game(self)

	# Initialize Game Over Screen
	game_over_screen = GameOverScreenScript.new()
	add_child(game_over_screen)
	game_over_screen.visible = false

	# Initialize Campaign Mode (optional)
	if use_campaign_mode:
		campaign_manager = CampaignManagerScript.new()
		add_child(campaign_manager)
		campaign_manager.start_level(current_level)
		board_generator = campaign_manager.board_generator
		# Display level info on HUD
		var level_name = campaign_manager.get_level_name(current_level)
		hud.set_level_display(level_name)
	else:
		board_generator = BoardGeneratorScript.new()
		add_child(board_generator)

	# Connect ball signals
	ball.ball_lost.connect(_on_ball_lost)
	ball.brick_hit.connect(_on_brick_hit)
	ball.paddle_hit.connect(_on_paddle_hit)

	# Connect power-up signals
	powerup_manager.powerup_activated.connect(_on_powerup_activated)
	powerup_manager.powerup_expired.connect(_on_powerup_expired)

	# Create test board
	_create_test_board()

	# Start game
	_reset_ball()


func _input(event: InputEvent):
	if event.is_action_pressed("ui_cancel") or (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE):
		get_tree().paused = not get_tree().paused
		if get_tree().paused:
			hud.show_message("PAUSED", 9999.0, Color.YELLOW)
		else:
			hud.show_message("", 0.0)
			
	if get_tree().paused:
		return
		

	"""Handle game input."""
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_SPACE:
				if not ball.is_active:
					_launch_ball()
			KEY_R:
				get_tree().reload_current_scene()
			KEY_ESCAPE:
				get_tree().quit()

func _create_test_board():
	is_board_complete_flag = false
	"""Create board - use campaign or progression."""
	bricks_remaining = 0

	if use_campaign_mode:
		bricks_remaining = board_generator.create_board(current_level, bricks_container, self)
	else:
		# Progression mode: cycle through boards
		var board_num = int(score / 1000) % 3
		match board_num:
			0:
				_create_board_basic()
			1:
				_create_board_multi_hit()
			2:
				_create_board_explosive()

func _create_board_basic():
	"""Basic board: simple progression."""
	bricks_remaining = 0
	var start_x = 40.0
	var start_y = 40.0
	var spacing_x = 48.0
	var spacing_y = 24.0

	# Row 1: Standard (easy)
	for col in range(4):
		_create_brick(start_x + col * spacing_x, start_y + 0 * spacing_y, "standard")
		bricks_remaining += 1

	# Row 2: Mix of standard and multi-hit
	for col in range(4):
		var type = "multi_hit" if col % 2 == 0 else "standard"
		_create_brick(start_x + col * spacing_x, start_y + 1 * spacing_y, type)
		bricks_remaining += 1

	# Row 3: Denser (standard)
	for col in range(4):
		_create_brick(start_x + col * spacing_x, start_y + 2 * spacing_y, "standard")
		bricks_remaining += 1

	# Row 4: Explosive brick in center for spectacle
	_create_brick(start_x + 0 * spacing_x, start_y + 3 * spacing_y, "standard")
	bricks_remaining += 1
	_create_brick(start_x + 1 * spacing_x, start_y + 3 * spacing_y, "explosive")
	bricks_remaining += 1
	_create_brick(start_x + 2 * spacing_x, start_y + 3 * spacing_y, "standard")
	bricks_remaining += 1
	_create_brick(start_x + 3 * spacing_x, start_y + 3 * spacing_y, "standard")
	bricks_remaining += 1

func _create_board_multi_hit():
	"""Multi-hit challenge: harder durability."""
	bricks_remaining = 0
	var start_x = 40.0
	var start_y = 40.0
	var spacing_x = 48.0
	var spacing_y = 24.0

	# Rows of multi-hit bricks
	for row in range(4):
		for col in range(4):
			var type = "multi_hit"
			_create_brick(start_x + col * spacing_x, start_y + row * spacing_y, type)
			bricks_remaining += 1

func _create_board_explosive():
	"""Explosive challenge: chain reactions."""
	bricks_remaining = 0
	var start_x = 40.0
	var start_y = 40.0
	var spacing_x = 48.0
	var spacing_y = 24.0

	# Pattern with explosive bricks
	for row in range(4):
		for col in range(4):
			var type = "explosive" if (row + col) % 2 == 0 else "standard"
			_create_brick(start_x + col * spacing_x, start_y + row * spacing_y, type)
			bricks_remaining += 1

func _create_brick(x: float, y: float, type: String):
	"""Create a single brick."""
	var brick = BrickScript.new()
	brick.position = Vector2(x, y)
	brick.setup(type)
	brick.destroyed.connect(_on_brick_destroyed)
	bricks_container.add_child(brick)
	return brick

func _launch_ball():
	"""Launch ball from paddle."""
	ball.launch_from_paddle(paddle.position.x)

func _reset_ball():
	"""Reset ball to paddle position."""
	ball.reset_position(paddle.position.x)

func _on_ball_lost():
	if is_board_complete_flag or is_game_over:
		return
	"""Handle ball loss."""
	lives -= 1
	lives_changed.emit(lives)

	if lives <= 0:
		_game_over()
	else:
		await get_tree().create_timer(0.5).timeout
		_reset_ball()

func _on_brick_hit(_brick_pos: Vector2):
	"""Handle ball hitting brick (physics handled by ball/brick)."""
	pass

func _on_paddle_hit(_paddle_x: float):
	"""Handle paddle hit."""
	audio_manager.play_paddle_hit()

func _on_brick_destroyed(brick):
	"""Handle brick destruction."""
	score += brick.points
	score_changed.emit(score)
	bricks_remaining -= 1
	audio_manager.play_brick_destroyed()

	# Spawn explosion effect
	_spawn_explosion_at(brick.position, brick.color)
	shake_screen(brick.points / 10.0)

	# Randomly spawn power-ups (30% chance)
	if rng.randf() < 0.3:
		_spawn_powerup_at(brick.position)

	if bricks_remaining <= 0:
		_board_complete()

func _spawn_explosion_at(position: Vector2, color: Color = Color.WHITE):
	"""Spawn brick destruction explosion effect."""
	var explosion = BrickExplosionScript.new()
	explosion.start_color = color
	explosion.position = position
	bricks_container.add_child(explosion)

func _spawn_powerup_at(position: Vector2):
	"""Spawn a random power-up at given position."""
	var powerup = PowerUpScript.new()
	powerup.position = position
	bricks_container.add_child(powerup)

	# Random power-up type
	var types = [0, 1, 2, 3, 4]  # Exclude MULTIBALL/REVEAL for now
	var random_type = types[randi() % types.size()]
	powerup.setup(random_type)

	# Connect collection
	powerup.collected.connect(func(type): powerup_manager.activate_powerup(type))
	audio_manager.play_powerup_spawn()

func _board_complete():
	is_board_complete_flag = true
	ball.is_active = false
	"""Handle board completion."""
	score += 1000
	score_changed.emit(score)
	audio_manager.play_board_complete()

	await get_tree().create_timer(2.0).timeout

	if use_campaign_mode and campaign_manager:
		campaign_manager.complete_level(score)

	# Clear existing bricks
	for child in bricks_container.get_children():
		child.queue_free()

	if use_campaign_mode:
		# Load next campaign level
		campaign_manager.next_level()
		_create_test_board()
	else:
		# Progression mode: cycle boards
		_create_test_board()

	_reset_ball()

func _on_powerup_activated(powerup_type: int, duration: float):
	"""Handle power-up activation."""
	audio_manager.play_powerup_collect()
	print("Power-up activated: type=%d duration=%.1f" % [powerup_type, duration])
	
	var powerup_names = {
		0: "EXPAND PADDLE",
		1: "SHRINK PADDLE",
		2: "SLOW BALL",
		3: "FAST BALL",
		4: "EXTRA LIFE",
		5: "MULTIBALL",
		6: "REVEAL BRICKS"
	}
	var name = powerup_names.get(powerup_type, "POWER-UP")
	var color = Color.CYAN
	if powerup_type == 1 or powerup_type == 3:
		color = Color.RED
	elif powerup_type == 4:
		color = Color.GREEN
	hud.show_message(name, 2.0, color)


func _on_powerup_expired(powerup_type: int):
	"""Handle power-up expiration."""
	print("Power-up expired: type=%d" % powerup_type)

func _game_over():
	"""Handle game over."""
	is_game_over = true
	ball.is_active = false
	audio_manager.play_game_over()
	game_over.emit()
	game_over_screen.show_game_over(score)
	print("GAME OVER - Final Score: ", score)


func shake_screen(intensity: float = 5.0):
	shake_intensity = max(shake_intensity, intensity)

func _process(delta):
	if shake_intensity > 0:
		shake_intensity = move_toward(shake_intensity, 0, shake_decay * delta * shake_intensity)
		if shake_intensity < 0.1:
			shake_intensity = 0.0
			camera.position = Vector2(0, 0)
		else:
			camera.position = Vector2(
				rng.randf_range(-shake_intensity, shake_intensity),
				rng.randf_range(-shake_intensity, shake_intensity)
			)


func _on_brick_damaged(brick):
	audio_manager.play_brick_damaged()

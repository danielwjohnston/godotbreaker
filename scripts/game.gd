extends Node
class_name Game

# Preload scripts
var BrickScript = preload("res://scripts/brick.gd")

# Game state
var score: int = 0
var lives: int = 3
var bricks_remaining: int = 0
var is_game_over: bool = false

# References
@onready var paddle = %Paddle
@onready var ball = %Ball
@onready var bricks_container = %Bricks

signal score_changed(new_score: int)
signal lives_changed(new_lives: int)
signal game_over

func _ready():
	# Connect ball signals
	ball.ball_lost.connect(_on_ball_lost)
	ball.brick_hit.connect(_on_brick_hit)
	ball.paddle_hit.connect(_on_paddle_hit)

	# Create test board
	_create_test_board()

	# Start game
	_reset_ball()

func _input(event: InputEvent):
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
	"""Create a simple test board with 16 bricks (4×4 grid)."""
	bricks_remaining = 0
	var brick_width = 32.0
	var brick_height = 16.0
	var start_x = 64.0
	var start_y = 40.0
	var spacing_x = 40.0
	var spacing_y = 24.0

	# 4 rows × 4 columns = 16 bricks
	for row in range(4):
		for col in range(4):
			var brick = _create_brick(
				start_x + col * spacing_x,
				start_y + row * spacing_y,
				"standard"
			)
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
	"""Handle paddle hit (audio would play here)."""
	pass

func _on_brick_destroyed(brick):
	"""Handle brick destruction."""
	score += brick.points
	score_changed.emit(score)
	bricks_remaining -= 1

	if bricks_remaining <= 0:
		_board_complete()

func _board_complete():
	"""Handle board completion."""
	score += 1000
	score_changed.emit(score)

	await get_tree().create_timer(1.0).timeout
	get_tree().reload_current_scene()

func _game_over():
	"""Handle game over."""
	is_game_over = true
	ball.is_active = false
	game_over.emit()
	print("GAME OVER - Final Score: ", score)

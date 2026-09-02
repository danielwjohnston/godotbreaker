extends AnimatableBody2D
class_name Paddle

# Paddle dimensions
var paddle_width: float = 60.0
var paddle_height: float = 10.0

# Playfield bounds
var min_x: float = paddle_width / 2.0
var max_x: float = 640.0 - paddle_width / 2.0

# Control
var target_x: float = 320.0

func _ready():
	position = Vector2(320, 470)
	modulate = Color.WHITE

	# Create collision shape
	var shape = RectangleShape2D.new()
	shape.size = Vector2(paddle_width, paddle_height)

	var collision_shape = CollisionShape2D.new()
	collision_shape.shape = shape
	add_child(collision_shape)

	# Create visual rectangle
	var rect = ColorRect.new()
	rect.color = Color.WHITE
	rect.size = Vector2(paddle_width, paddle_height)
	rect.position = Vector2(-paddle_width / 2, -paddle_height / 2)
	add_child(rect)

func _input(event: InputEvent):
	"""Handle mouse input for paddle control (CRITICAL: immediate response)."""
	if event is InputEventMouseMotion:
		target_x = event.position.x

func _physics_process(_delta):
	"""Update paddle position (no acceleration, direct mapping)."""
	# Direct mapping: mouse X → paddle X
	# Clamp to playfield bounds
	var new_x = clamp(target_x, min_x, max_x)
	position.x = new_x

func get_impact_zone(ball_x: float) -> float:
	"""Calculate where ball hits paddle (0.0=left, 1.0=right)."""
	var left_edge = position.x - paddle_width / 2.0
	var impact_offset = ball_x - left_edge
	return clamp(impact_offset / paddle_width, 0.0, 1.0)

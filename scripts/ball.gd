extends Area2D
class_name Ball

# Physics (CRITICAL: deterministic)
var velocity: Vector2 = Vector2.ZERO
var speed: float = 200.0  # pixels/frame at 60 FPS
var min_speed: float = 200.0
var max_speed: float = 600.0
var speed_increment: float = 5.0
var min_vertical_component: float = 0.3  # 30% of speed minimum vertical

# State
var is_active: bool = false
var collision_count: int = 0

@onready var playfield_bounds = Rect2(0, 0, 640, 480)
@onready var loss_threshold: float = playfield_bounds.size.y + 20

signal ball_lost
signal brick_hit(brick_pos: Vector2)
signal paddle_hit(paddle_x: float)

func _ready():
	area_entered.connect(_on_area_entered)
	position = Vector2(320, 400)
	modulate = Color.WHITE
	scale = Vector2(1, 1)

	# Create collision shape (circle)
	var shape = CircleShape2D.new()
	shape.radius = 4.0
	var collision_shape = CollisionShape2D.new()
	collision_shape.shape = shape
	add_child(collision_shape)

	# Create visual circle
	var circle = ColorRect.new()
	circle.color = Color.YELLOW
	circle.size = Vector2(8, 8)
	circle.position = Vector2(-4, -4)
	add_child(circle)

func _physics_process(delta):
	if not is_active:
		return

	# Deterministic motion (no delta time multiplication; frame-based)
	position += velocity

	# Check loss condition
	if position.y > loss_threshold:
		is_active = false
		ball_lost.emit()
		return

	# Enforce playfield bounds (walls)
	if position.x < 5:
		_reflect_vertical()
		position.x = 5
	elif position.x > playfield_bounds.size.x - 5:
		_reflect_vertical()
		position.x = playfield_bounds.size.x - 5

	if position.y < 5:
		_reflect_horizontal()
		position.y = 5

func launch_from_paddle(paddle_x: float):
	"""Launch ball from paddle with deterministic angle based on impact zone."""
	is_active = true
	collision_count = 0
	speed = min_speed

	# Impact zone: 0.0 (left) to 1.0 (right) on paddle
	# Paddle is ~60px wide, centered at paddle_x
	var paddle_width = 60.0
	var left_edge = paddle_x - paddle_width / 2.0
	var right_edge = paddle_x + paddle_width / 2.0

	# Clamp impact to paddle bounds
	var impact_x = clamp(paddle_x, left_edge, right_edge)
	var impact_zone = (impact_x - left_edge) / paddle_width

	# Map impact zone to angle: -60° (left) to +60° (right)
	var angle_deg = lerp(-60.0, 60.0, impact_zone)
	var angle_rad = deg_to_rad(angle_deg)

	# Set velocity with minimum vertical component
	var new_vel = Vector2(cos(angle_rad), -sin(angle_rad)) * speed
	_enforce_minimum_vertical(new_vel)
	velocity = new_vel

func _reflect_vertical():
	"""Reflect off left/right wall."""
	velocity.x = -velocity.x

func _reflect_horizontal():
	"""Reflect off top wall."""
	velocity.y = -velocity.y

func _enforce_minimum_vertical(vel: Vector2):
	"""Ensure velocity has minimum vertical component."""
	if abs(vel.y) < min_vertical_component * speed:
		vel.y = sign(vel.y if vel.y != 0 else -1) * (min_vertical_component * speed)

func _on_area_entered(area):
	"""Handle collisions with paddle and bricks."""
	if not is_active:
		return

	# Paddle collision - check by name since we don't have type checking
	if area.name == "Paddle":
		launch_from_paddle(area.position.x)
		paddle_hit.emit(area.position.x)
		return

	# Brick collision - check for take_damage method
	if area.has_method("take_damage"):
		_handle_brick_collision(area)
		brick_hit.emit(area.position)

func _handle_brick_collision(brick):
	"""Bounce off brick and increment speed."""
	# Determine impact side
	var relative_pos = (position - brick.position).normalized()

	# Simple reflection: use relative position to determine normal
	if abs(relative_pos.x) > abs(relative_pos.y):
		# Hit left or right
		_reflect_vertical()
	else:
		# Hit top or bottom
		_reflect_horizontal()

	# Increment speed
	collision_count += 1
	speed = clamp(speed + speed_increment, min_speed, max_speed)
	velocity = velocity.normalized() * speed

	# Ensure minimum vertical component
	_enforce_minimum_vertical(velocity)

	# Damage brick
	brick.take_damage()

func reset_position(paddle_x: float):
	"""Reset ball to rest on paddle."""
	is_active = false
	collision_count = 0
	speed = min_speed
	position = Vector2(paddle_x, 440)
	velocity = Vector2.ZERO

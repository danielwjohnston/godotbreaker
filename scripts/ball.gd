extends CharacterBody2D
class_name Ball

# Physics (CRITICAL: deterministic)
var speed: float = 200.0  # pixels/second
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
	position = Vector2(320, 400)
	modulate = Color.WHITE
	scale = Vector2(1, 1)

	var shape = CircleShape2D.new()
	shape.radius = 4.0
	var collision_shape = CollisionShape2D.new()
	collision_shape.shape = shape
	add_child(collision_shape)

	var circle = ColorRect.new()
	circle.color = Color.YELLOW
	circle.size = Vector2(8, 8)
	circle.position = Vector2(-4, -4)
	add_child(circle)

func reset_position(paddle_x: float):
	"""Reset to paddle position, inactive."""
	is_active = false
	velocity = Vector2.ZERO
	position = Vector2(paddle_x, 460)

func _physics_process(delta):
	if not is_active:
		return

	# Deterministic motion with proper continuous collision detection via move_and_collide
	var collision = move_and_collide(velocity * delta)
	
	if collision:
		var collider = collision.get_collider()
		
		# Resolve Paddle explicitly
		if collider.name == "Paddle":
			launch_from_paddle(collider.position.x)
			paddle_hit.emit(collider.position.x)
		# Resolve Bricks
		elif collider.has_method("take_damage"):
			_handle_brick_collision(collider, collision.get_normal())
			brick_hit.emit(collider.position)
		else:
			# General bounce for walls or unknown
			velocity = velocity.bounce(collision.get_normal())

	# Check loss condition
	if position.y > loss_threshold:
		is_active = false
		ball_lost.emit()
		return

	# Enforce playfield bounds (walls) in case they were missed by move_and_collide (failsafe)
	if position.x < 5:
		velocity.x = abs(velocity.x)
		position.x = 5
	elif position.x > playfield_bounds.size.x - 5:
		velocity.x = -abs(velocity.x)
		position.x = playfield_bounds.size.x - 5
		
	if position.y < 5:
		velocity.y = abs(velocity.y)
		position.y = 5

func launch_from_paddle(paddle_x: float):
	is_active = true
	collision_count = 0
	
	var paddle_width = 60.0
	var left_edge = paddle_x - paddle_width / 2.0
	var right_edge = paddle_x + paddle_width / 2.0

	var impact_x = clamp(position.x, left_edge, right_edge)
	var impact_zone = (impact_x - left_edge) / paddle_width

	var angle_deg = lerp(-60.0, 60.0, impact_zone)
	# For top launch, 0 degrees is straight UP. So -90 degrees in Godot coords.
	# Wait, in Godot, Up is -Y. 
	# A standard angle in radians: cos(a), sin(a). 
	# If we want straight up to be -Y and X=0, angle is -PI/2.
	# Let's map impact_zone [0, 1] to [-150 deg, -30 deg], where -90 is straight up.
	# Or just:
	var angle_rad = deg_to_rad(-90.0 + angle_deg)

	velocity = Vector2(cos(angle_rad), sin(angle_rad)) * speed
	_enforce_minimum_vertical()

func _handle_brick_collision(brick, normal: Vector2):
	collision_count += 1
	if collision_count % 10 == 0:
		speed = min(speed + speed_increment, max_speed)
	
	velocity = velocity.bounce(normal).normalized() * speed
	_enforce_minimum_vertical()
	
	brick.take_damage(1)

func _enforce_minimum_vertical():
	var min_y = min_vertical_component * speed
	if abs(velocity.y) < min_y:
		velocity.y = min_y * sign(velocity.y if velocity.y != 0 else -1)
		# re-normalize to maintain constant speed
		velocity = velocity.normalized() * speed

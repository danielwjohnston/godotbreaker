extends Area2D
class_name Brick

# Brick properties
var health: int = 1
var brick_type: String = "standard"  # standard, multi_hit, explosive, invulnerable
var points: int = 10
var color: Color = Color.RED

# State
var is_destroyed: bool = false

signal destroyed(brick: Brick)
signal damaged(brick: Brick)

func _ready():
	area_entered.connect(_on_area_entered)
	position = position  # Ensure position is set from scene

	# Set up visual
	modulate = color

	# Create collision shape
	var shape = RectangleShape2D.new()
	shape.size = Vector2(32, 16)

	var collision_shape = CollisionShape2D.new()
	collision_shape.shape = shape
	add_child(collision_shape)

func setup(type: String, h: int = 1, p: int = 10, c: Color = Color.RED):
	"""Configure brick properties."""
	brick_type = type
	health = h
	points = p
	color = c
	modulate = color

	match brick_type:
		"standard":
			health = 1
			points = 10
		"multi_hit":
			health = clamp(h, 2, 4)
			points = 10 * health
		"explosive":
			health = 1
			points = 50
		"invulnerable":
			health = 999
			points = 0
			modulate = Color.GRAY

func take_damage() -> bool:
	"""Apply damage and return true if destroyed."""
	if is_destroyed or brick_type == "invulnerable":
		return false

	health -= 1
	damaged.emit(self)

	if health <= 0:
		destroy()
		return true

	# Update visual state for multi-hit
	if brick_type == "multi_hit":
		modulate = color.darkened((1.0 - float(health) / 4.0) * 0.5)

	return false

func destroy():
	"""Mark brick as destroyed and emit signal."""
	if is_destroyed:
		return

	is_destroyed = true
	destroyed.emit(self)
	queue_free()

func _on_area_entered(_area):
	"""Called when ball enters brick (collision handled by ball)."""
	pass

extends Area2D
class_name PowerUp

# Power-up types and properties
enum Type { EXPAND_PADDLE, SHRINK_PADDLE, SLOW_BALL, FAST_BALL, EXTRA_LIFE, MULTIBALL, REVEAL_BRICKS }

var powerup_type: Type
var duration: float = 15.0  # seconds
var time_remaining: float = 0.0
var is_falling: bool = false

signal collected(type: Type)
signal expired

func _ready():
	body_entered.connect(_on_body_entered)
	modulate = Color.YELLOW
	scale = Vector2(0.5, 0.5)

func setup(type: Type):
	"""Initialize power-up with type."""
	powerup_type = type
	time_remaining = duration
	is_falling = true

	match type:
		Type.EXPAND_PADDLE:
			modulate = Color.BLUE
			duration = 12.0
		Type.SHRINK_PADDLE:
			modulate = Color.RED
			duration = 10.0
		Type.SLOW_BALL:
			modulate = Color.GREEN
			duration = 8.0
		Type.FAST_BALL:
			modulate = Color.ORANGE
			duration = 12.0
		Type.EXTRA_LIFE:
			modulate = Color.GOLD
			duration = 0.0  # Instant
		Type.MULTIBALL:
			modulate = Color.CYAN
			duration = 20.0
		Type.REVEAL_BRICKS:
			modulate = Color.PURPLE
			duration = 0.0  # Instant

func _physics_process(delta):
	"""Fall and handle expiry."""
	if not is_falling:
		return

	position.y += 150 * delta  # Fall speed

	# Check if fallen below screen
	if position.y > 500:
		queue_free()
		return

	# Update duration
	if duration > 0:
		time_remaining -= delta
		if time_remaining <= 0:
			expired.emit()
			queue_free()

func _on_body_entered(body):
	"""Handle collision with paddle."""
	if body.name == "Paddle":
		is_falling = false
		collected.emit(powerup_type)
		queue_free()

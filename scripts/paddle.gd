extends AnimatableBody2D
class_name Paddle

## Mouse-driven paddle.
##
## Per GAME_SPEC / NOSTALGIA_MODEL, mouse->paddle mapping is DIRECT: no
## smoothing, no acceleration, no interpolation. The paddle position is written
## on the same frame the motion event arrives.

const DEFAULT_WIDTH := 60.0
const PADDLE_HEIGHT := 10.0
const PLAYFIELD_WIDTH := 640.0
const PADDLE_COLOR := Color(0.85, 0.88, 0.95)

var paddle_width: float = DEFAULT_WIDTH: set = _set_paddle_width
var target_x: float = PLAYFIELD_WIDTH / 2.0

var _collision_shape: CollisionShape2D
var _visual: ColorRect

func _ready():
	add_to_group("paddle")
	target_x = position.x

	_collision_shape = get_node_or_null("CollisionShape2D")
	if _collision_shape == null:
		_collision_shape = CollisionShape2D.new()
		add_child(_collision_shape)
	# Own a unique shape instance; the scene's sub-resource may be shared.
	var shape := RectangleShape2D.new()
	shape.size = Vector2(paddle_width, PADDLE_HEIGHT)
	_collision_shape.shape = shape

	_visual = ColorRect.new()
	_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_visual)

	_apply_width()

func _set_paddle_width(value: float) -> void:
	paddle_width = clampf(value, 20.0, 240.0)
	_apply_width()

func _apply_width() -> void:
	"""Keep collision shape, visual, and travel bounds in sync with paddle_width.

	Previously paddle_width was a plain variable: power-ups changed the number
	but neither the collision shape nor the movement bounds ever followed, so
	expand/shrink had no gameplay effect.
	"""
	if _collision_shape and _collision_shape.shape is RectangleShape2D:
		(_collision_shape.shape as RectangleShape2D).size = Vector2(paddle_width, PADDLE_HEIGHT)
	if _visual:
		_visual.size = Vector2(paddle_width, PADDLE_HEIGHT)
		_visual.position = Vector2(-paddle_width / 2.0, -PADDLE_HEIGHT / 2.0)
		_visual.color = PADDLE_COLOR

func min_x() -> float:
	return paddle_width / 2.0

func max_x() -> float:
	return PLAYFIELD_WIDTH - paddle_width / 2.0

func _input(event: InputEvent):
	if event is InputEventMouseMotion:
		# Do NOT use event.position: under canvas_items stretch it is in window
		# space, so on a 1280x960 window over a 640x480 viewport it arrives at
		# 2x and the paddle pins to the right edge. get_global_mouse_position()
		# is already through the canvas transform and is correct at any scale.
		target_x = get_global_mouse_position().x

func _physics_process(_delta):
	position.x = clampf(target_x, min_x(), max_x())

func get_impact_zone(ball_x: float) -> float:
	"""Where the ball struck the paddle: 0.0 = left edge, 1.0 = right edge."""
	var left_edge := position.x - paddle_width / 2.0
	return clampf((ball_x - left_edge) / paddle_width, 0.0, 1.0)

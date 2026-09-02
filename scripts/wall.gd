extends StaticBody2D
class_name Wall

## Playfield boundary. Exists as a real PhysicsBody2D so that the ball's
## move_and_collide() resolves wall bounces through the same code path as
## brick and paddle collisions, rather than through ad-hoc position clamping.

const WALL_COLOR := Color(0.22, 0.24, 0.32)

func _ready():
	add_to_group("wall")
	_build_visual()

func _build_visual():
	# A CollisionShape2D does not render at runtime; draw an explicit rect
	# matching the shape so the playfield boundary is visible to the player.
	var cs := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if cs == null or cs.shape == null:
		return
	var rect_shape := cs.shape as RectangleShape2D
	if rect_shape == null:
		return

	var visual := ColorRect.new()
	visual.color = WALL_COLOR
	visual.size = rect_shape.size
	# ColorRect draws from its top-left; the shape is centred on the body.
	visual.position = -rect_shape.size / 2.0
	visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(visual)

extends StaticBody2D
class_name Brick

## A destructible playfield block.
##
## Bricks are StaticBody2D so that Ball.move_and_collide() resolves against them.
## A CollisionShape2D does NOT render at runtime, so every brick also builds an
## explicit ColorRect visual sized to its collision shape.

# Grid cell in board_generator is 40x20; leave a 2px gutter so adjacent bricks
# read as separate blocks rather than one solid mass.
const BRICK_SIZE := Vector2(38, 18)

var health: int = 1
var brick_type: String = "standard"
var points: int = 10
var color: Color = Color.RED
var max_health: int = 1

var is_destroyed: bool = false

var _visual: ColorRect
var _collision_shape: CollisionShape2D

signal destroyed(brick: Brick)
signal damaged(brick: Brick)

func _ready():
	add_to_group("brick")

	var shape := RectangleShape2D.new()
	shape.size = BRICK_SIZE
	_collision_shape = CollisionShape2D.new()
	_collision_shape.shape = shape
	add_child(_collision_shape)

	_visual = ColorRect.new()
	_visual.size = BRICK_SIZE
	_visual.position = -BRICK_SIZE / 2.0
	_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_visual)

	_refresh_visual()

func setup(type: String, h: int = 1, p: int = 10, c: Color = Color.RED):
	"""Configure brick properties. Safe to call before or after _ready()."""
	brick_type = type
	color = c
	points = p

	match brick_type:
		"standard":
			health = 1
			points = 10
		"multi_hit":
			health = clampi(h, 2, 4)
			points = 10 * health
		"explosive":
			health = 1
			points = 50
		"invulnerable":
			health = -1  # sentinel: never destructible
			points = 0
			color = Color(0.45, 0.45, 0.5)

	max_health = maxi(health, 1)
	_refresh_visual()

func is_indestructible() -> bool:
	return brick_type == "invulnerable"

func take_damage(amount: int = 1) -> bool:
	"""Apply damage. Returns true if this call destroyed the brick.

	The default argument keeps this compatible with both `take_damage()` and
	`take_damage(1)` call sites.
	"""
	if is_destroyed or is_indestructible():
		return false

	health -= amount
	damaged.emit(self)

	if health <= 0:
		destroy()
		return true

	_refresh_visual()
	return false

func destroy():
	"""Mark destroyed and emit exactly once."""
	if is_destroyed:
		return
	is_destroyed = true
	# queue_free() is deferred, so the collider would still be solid for the rest
	# of this frame. Disable it now.
	if _collision_shape:
		_collision_shape.set_deferred("disabled", true)
	destroyed.emit(self)
	queue_free()

func _refresh_visual():
	if _visual == null:
		return
	if is_indestructible():
		_visual.color = color
		return
	# Darken progressively as a multi-hit brick loses health so damage is readable.
	var wear := 1.0 - (float(health) / float(max_health))
	_visual.color = color.darkened(wear * 0.55)

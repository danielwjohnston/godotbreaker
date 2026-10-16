extends Area2D
class_name Bullet

## Projectile fired by the Shooting Paddle power-up.
## Travels straight up and destroys the first destructible brick it meets.

const SIZE := Vector2(3, 9)
const SPEED := 460.0
const COLOR := Color(1.0, 0.86, 0.35)

var speed: float = SPEED
## Classic Thru Brick: destroy every brick in the column, indestructible too.
var pierce: bool = false

signal hit_brick(brick)

func _ready():
	add_to_group("bullet")
	body_entered.connect(_on_body_entered)

	var shape := RectangleShape2D.new()
	shape.size = SIZE
	var cs := CollisionShape2D.new()
	cs.shape = shape
	add_child(cs)

	var visual := ColorRect.new()
	visual.color = COLOR
	visual.size = SIZE
	visual.position = -SIZE / 2.0
	visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(visual)

func _physics_process(delta: float):
	position.y -= speed * delta
	if position.y < -10.0:
		queue_free()

func _on_body_entered(body):
	if body is Brick:
		body.last_hit_by = Brick.Hit.BULLET
		if pierce:
			hit_brick.emit(body)
			body.destroy()
			return
		if body.is_indestructible():
			queue_free()
			return
		hit_brick.emit(body)
		body.take_damage(1)
		queue_free()

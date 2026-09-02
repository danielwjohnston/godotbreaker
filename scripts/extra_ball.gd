extends Area2D
class_name ExtraBall

var velocity: Vector2 = Vector2.ZERO
var speed: float = 200.0
var is_active: bool = true
var game_ref

signal brick_hit(position: Vector2)
signal paddle_hit(paddle_x: float)
signal ball_lost

func _ready():
	area_entered.connect(_on_area_entered)

func setup(initial_velocity: Vector2, game_instance):
	velocity = initial_velocity.normalized() * speed
	game_ref = game_instance

func _physics_process(_delta):
	if not is_active:
		return

	position += velocity

	# Wall bouncing
	if position.x < 8 or position.x > 632:
		velocity.x *= -1
		position.x = clamp(position.x, 8, 632)

	if position.y < 8:
		velocity.y *= -1
		position.y = 8

	# Ball loss
	if position.y > 720:
		is_active = false
		ball_lost.emit()
		queue_free()

func _on_area_entered(area):
	if not is_active:
		return

	if area.is_in_group("paddle"):
		velocity.y = abs(velocity.y) * -1
		paddle_hit.emit(area.position.x)

	elif area.is_in_group("brick"):
		var brick = area
		var collision_point = global_position
		var brick_center = brick.global_position

		var diff = collision_point - brick_center
		if abs(diff.x) > abs(diff.y):
			velocity.x *= -1
		else:
			velocity.y *= -1

		brick_hit.emit(collision_point)

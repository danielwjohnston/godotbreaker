extends Node2D

var lifetime: float = 0.3
var elapsed: float = 0.0
var start_color: Color = Color.YELLOW
var end_color: Color = Color.TRANSPARENT

func _ready():
	modulate = start_color

func _physics_process(delta):
	elapsed += delta
	var progress = elapsed / lifetime

	# Fade out
	modulate.a = 1.0 - progress
	scale = Vector2.ONE * (1.0 + progress * 0.5)

	if elapsed >= lifetime:
		queue_free()

func _draw():
	draw_circle(Vector2.ZERO, 8.0, modulate)

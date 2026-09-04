extends Node2D
class_name PowerUpIcon

## Draws a pictogram for a power-up type.
##
## Capsules used to carry TEXT ("WIDE", "BOOM"), which read as falling words
## rather than as objects in the world. The original used icons; these are our
## own drawings of the same ideas.

const PowerUpScript = preload("res://scripts/powerup.gd")

var powerup_type: int = 0
var ink: Color = Color(0.06, 0.06, 0.09)

func setup(t: int):
	powerup_type = t
	queue_redraw()

func _bar(w: float, h: float, y: float = 0.0):
	draw_rect(Rect2(-w / 2.0, y - h / 2.0, w, h), ink)

func _chevron(x: float, dir: float):
	var pts := PackedVector2Array([
		Vector2(x - 2.0 * dir, -3.5), Vector2(x + 2.0 * dir, 0.0), Vector2(x - 2.0 * dir, 3.5)])
	draw_polyline(pts, ink, 1.6)

func _burst(c: Vector2, r: float):
	for i in range(8):
		var a := TAU * float(i) / 8.0
		draw_line(c, c + Vector2(cos(a), sin(a)) * r, ink, 1.3)

func _draw():
	var T = PowerUpScript.Type
	match powerup_type:
		T.EXPAND_PADDLE:
			_bar(18.0, 3.5); _chevron(-11.0, -1.0); _chevron(11.0, 1.0)
		T.SHRINK_PADDLE:
			_bar(9.0, 3.5); _chevron(-8.0, 1.0); _chevron(8.0, -1.0)
		T.SUPER_SHRINK:
			_bar(5.0, 3.5); _chevron(-8.0, 1.0); _chevron(8.0, -1.0)
		T.GRAB_PADDLE:
			_bar(14.0, 3.0, 3.0); draw_circle(Vector2(0, -2.5), 3.0, ink)
		T.SHOOTING_PADDLE:
			_bar(14.0, 3.0, 3.0)
			draw_line(Vector2(-4, 1), Vector2(-4, -5), ink, 1.6)
			draw_line(Vector2(4, 1), Vector2(4, -5), ink, 1.6)
		T.KILL_PADDLE:
			draw_line(Vector2(-5, -5), Vector2(5, 5), ink, 2.2)
			draw_line(Vector2(5, -5), Vector2(-5, 5), ink, 2.2)
		T.SPLIT_BALL:
			draw_circle(Vector2(-7, 1), 2.8, ink)
			draw_circle(Vector2(0, -3), 2.8, ink)
			draw_circle(Vector2(7, 1), 2.8, ink)
		T.SHRINK_BALL:
			draw_arc(Vector2.ZERO, 6.5, 0.0, TAU, 20, ink, 1.2)
			draw_circle(Vector2.ZERO, 2.2, ink)
		T.FAST_BALL:
			_chevron(-5.0, 1.0); _chevron(0.0, 1.0); _chevron(5.0, 1.0)
		T.SLOW_BALL:
			_chevron(3.0, -1.0); _chevron(-2.0, -1.0)
		T.FIREBALL:
			draw_colored_polygon(PackedVector2Array([
				Vector2(0, -6), Vector2(4, 0), Vector2(2.5, 5),
				Vector2(-2.5, 5), Vector2(-4, 0)]), ink)
		T.THRU_BRICK:
			_bar(16.0, 3.0, 3.5)
			draw_line(Vector2(0, 6), Vector2(0, -6), ink, 1.6)
			draw_polyline(PackedVector2Array([
				Vector2(-2.5, -3.5), Vector2(0, -6.5), Vector2(2.5, -3.5)]), ink, 1.6)
		T.SET_OFF_EXPLODING:
			_burst(Vector2.ZERO, 6.5)
		T.MULTIPLY_EXPLODING:
			_burst(Vector2(-5, 1), 4.2); _burst(Vector2(5, -1), 4.2)
		T.LEVEL_WARP:
			_chevron(-3.0, 1.0); _chevron(2.0, 1.0)
			draw_line(Vector2(7, -5), Vector2(7, 5), ink, 1.8)
		T.ZAP_BRICKS:
			draw_colored_polygon(PackedVector2Array([
				Vector2(1.5, -7), Vector2(-4, 0.5), Vector2(-0.5, 0.5),
				Vector2(-2, 7), Vector2(4, -0.5), Vector2(0.5, -0.5)]), ink)
		T.FALLING_BRICKS:
			for x in [-6.0, 0.0, 6.0]:
				draw_line(Vector2(x, -5), Vector2(x, 3), ink, 1.5)
				draw_polyline(PackedVector2Array([
					Vector2(x - 2.2, 1.0), Vector2(x, 4.0), Vector2(x + 2.2, 1.0)]), ink, 1.5)
		T.EXTRA_LIFE:
			draw_line(Vector2(-6, 0), Vector2(6, 0), ink, 2.6)
			draw_line(Vector2(0, -6), Vector2(0, 6), ink, 2.6)
		_:
			draw_circle(Vector2.ZERO, 3.0, ink)

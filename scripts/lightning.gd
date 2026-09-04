extends Node2D
class_name Lightning

## Anti-stall strike.
##
## Multiple independent accounts of the original describe a rising electronic
## tone when a board drags on with a brick or two left, followed by the last
## brick being destroyed by lightning. That matches the shipped Voltage.wav.
## Without it a board with one hard-to-reach brick stalls indefinitely.

const LIFETIME := 0.42
const SEGMENTS := 9
const JAG := 11.0

var target: Vector2 = Vector2.ZERO
var _elapsed: float = 0.0
var _points: PackedVector2Array

func strike(to: Vector2, rng: RandomNumberGenerator):
	target = to
	_points = PackedVector2Array()
	var from := Vector2(to.x + rng.randf_range(-40.0, 40.0), -10.0)
	for i in range(SEGMENTS + 1):
		var t := float(i) / float(SEGMENTS)
		var p := from.lerp(to, t)
		if i > 0 and i < SEGMENTS:
			p.x += rng.randf_range(-JAG, JAG)
		_points.append(p)
	queue_redraw()

func _process(delta: float):
	_elapsed += delta
	if _elapsed >= LIFETIME:
		queue_free()
		return
	queue_redraw()

func _draw():
	if _points.size() < 2:
		return
	var fade: float = clampf(1.0 - (_elapsed / LIFETIME), 0.0, 1.0)
	# Wide soft glow under a bright core.
	draw_polyline(_points, Color(0.45, 0.75, 1.0, 0.35 * fade), 7.0)
	draw_polyline(_points, Color(0.80, 0.92, 1.0, 0.85 * fade), 2.4)

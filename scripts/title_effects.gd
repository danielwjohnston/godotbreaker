extends Control
class_name TitleEffects

## The title screen's demo-scene dressing, after the original's: copper bars
## behind the logo, a waving dot flag on each side, and a sine scroller along
## the bottom. Everything is drawn from code -- no artwork is copied.

const SCROLL_TEXT := "DX-BALL  --  the original's rules, in Godot  --  "\
	+ "choose Classic, Combo or All New under Rules & Addons  --  "\
	+ "catch blue capsules, dodge red ones, think twice about grey  --  "\
	+ "the faster the ball, the more each brick is worth  --  "\
	+ "F5 next tune, F6 music off, F7 sound off  --  P pauses  --  "\
	+ "Ctrl-F1 or the Board Editor button builds your own boards  --  "
const SCROLL_SPEED := 70.0
const SCROLL_Y := 462.0
const BAR_COLOURS := [Color(0.55, 0.20, 0.85), Color(0.20, 0.45, 0.95),
	Color(0.10, 0.80, 0.85), Color(0.95, 0.55, 0.15), Color(0.90, 0.20, 0.45)]
## A short fade-in over the title when the game first starts.
const INTRO_SECONDS := 1.6

var _t: float = 0.0
var _intro: float = 0.0
var _font: Font

const PlayfieldCfg = preload("res://scripts/playfield.gd")

func _ready():
	# Explicit, not anchored: under a CanvasLayer the anchors left this 0 x 0,
	# and everything sized from it -- the bars, the scroller -- vanished.
	position = Vector2.ZERO
	size = PlayfieldCfg.SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	visibility_changed.connect(func(): set_process(is_visible_in_tree()))
	if DisplayServer.get_name() != "headless":
		_intro = INTRO_SECONDS

func _process(delta: float):
	_t += delta
	_intro = maxf(0.0, _intro - delta)
	queue_redraw()

func _draw():
	_draw_copper_bars()
	_draw_dot_flag(Vector2(18, 190), 1.0)
	_draw_dot_flag(Vector2(484, 190), -1.0)
	_draw_scroller()
	if _intro > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, _intro / INTRO_SECONDS))

func _draw_copper_bars():
	"""Gradient bars bobbing behind the logo, each fading in from black to its
	colour and out again, as copper-list bars did."""
	for i in range(BAR_COLOURS.size()):
		var c: Color = BAR_COLOURS[i]
		var centre := 92.0 + 44.0 * sin(_t * 1.4 + i * 0.85)
		var half := 9.0
		for line in range(int(-half), int(half) + 1):
			var k := 1.0 - absf(line) / half
			draw_rect(Rect2(0, centre + line, size.x, 1), Color(c.r, c.g, c.b, 0.55 * k * k))

func _draw_dot_flag(origin: Vector2, direction: float):
	"""A grid of dots waving like a flag."""
	var cols := 9
	var rows := 14
	for y in range(rows):
		for x in range(cols):
			var wave := sin(_t * 2.4 + x * 0.55 * direction + y * 0.25)
			var p := origin + Vector2(x * 15.0, y * 17.0 + wave * 5.0)
			var bright := 0.35 + 0.3 * (wave + 1.0) * 0.5
			draw_circle(p, 1.8 + wave * 0.6, Color(0.55, 0.75, 1.0, bright))

func _draw_scroller():
	"""Text sliding right to left, each letter riding a sine wave."""
	var font_size := 16
	var advance := 11.0
	var span := SCROLL_TEXT.length() * advance
	var offset := fmod(_t * SCROLL_SPEED, span)
	for i in range(SCROLL_TEXT.length()):
		var x := size.x - offset + i * advance
		if x > span - offset + size.x:
			continue
		if x < -advance:
			x += span
		if x < -advance or x > size.x:
			continue
		var y := SCROLL_Y + sin(_t * 3.0 + x * 0.025) * 7.0
		var hue := fmod(_t * 0.15 + x / size.x * 0.6, 1.0)
		draw_char(_font, Vector2(x, y), SCROLL_TEXT[i], font_size, Color.from_hsv(hue, 0.55, 1.0))

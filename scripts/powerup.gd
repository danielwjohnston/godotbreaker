extends Area2D
class_name PowerUp

## A falling collectible capsule.
##
## Two defects previously made these completely non-functional:
##   1. no CollisionShape2D  -> an Area2D with no shape detects nothing, so the
##      capsule could never be caught;
##   2. no visual child      -> a CollisionShape2D does not render, so the
##      capsule was invisible while it fell.
## Both are fixed here. Effect DURATION is owned by PowerUpManager; this node
## only owns the capsule's fall and capture.

enum Type { EXPAND_PADDLE, SHRINK_PADDLE, SLOW_BALL, FAST_BALL, EXTRA_LIFE, MULTIBALL, REVEAL_BRICKS }

const CAPSULE_SIZE := Vector2(26, 14)
const FALL_SPEED := 130.0
const DESPAWN_Y := 500.0  # just past the 480px playfield floor

const TYPE_COLORS := {
	Type.EXPAND_PADDLE: Color(0.35, 0.65, 1.0),
	Type.SHRINK_PADDLE: Color(1.0, 0.35, 0.35),
	Type.SLOW_BALL: Color(0.4, 0.95, 0.5),
	Type.FAST_BALL: Color(1.0, 0.62, 0.2),
	Type.EXTRA_LIFE: Color(1.0, 0.85, 0.25),
	Type.MULTIBALL: Color(0.4, 0.9, 0.95),
	Type.REVEAL_BRICKS: Color(0.78, 0.45, 1.0),
}

const TYPE_GLYPHS := {
	Type.EXPAND_PADDLE: "W",
	Type.SHRINK_PADDLE: "N",
	Type.SLOW_BALL: "S",
	Type.FAST_BALL: "F",
	Type.EXTRA_LIFE: "+",
	Type.MULTIBALL: "M",
	Type.REVEAL_BRICKS: "R",
}

var powerup_type: int = Type.EXPAND_PADDLE
var is_falling: bool = true

var _visual: ColorRect
var _glyph: Label

signal collected(type: int)

func _ready():
	add_to_group("powerup")
	body_entered.connect(_on_body_entered)

	var shape := RectangleShape2D.new()
	shape.size = CAPSULE_SIZE
	var collision_shape := CollisionShape2D.new()
	collision_shape.shape = shape
	add_child(collision_shape)

	_visual = ColorRect.new()
	_visual.size = CAPSULE_SIZE
	_visual.position = -CAPSULE_SIZE / 2.0
	_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_visual)

	_glyph = Label.new()
	_glyph.size = CAPSULE_SIZE + Vector2(0, 8)
	_glyph.position = -(CAPSULE_SIZE + Vector2(0, 8)) / 2.0
	_glyph.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_glyph.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_glyph.add_theme_font_size_override("font_size", 11)
	_glyph.add_theme_color_override("font_color", Color(0.05, 0.05, 0.08))
	_glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_glyph)

	_refresh_visual()

func setup(type: int):
	"""Initialize capsule appearance for a power-up type."""
	powerup_type = type
	is_falling = true
	_refresh_visual()

func _refresh_visual():
	if _visual:
		_visual.color = TYPE_COLORS.get(powerup_type, Color.WHITE)
	if _glyph:
		_glyph.text = TYPE_GLYPHS.get(powerup_type, "?")

func _physics_process(delta):
	if not is_falling:
		return

	position.y += FALL_SPEED * delta

	if position.y > DESPAWN_Y:
		queue_free()

func _on_body_entered(body):
	"""Captured by the paddle."""
	if not is_falling:
		return
	if body.is_in_group("paddle"):
		is_falling = false
		collected.emit(powerup_type)
		queue_free()

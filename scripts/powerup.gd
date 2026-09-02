extends Area2D
class_name PowerUp

## A falling collectible capsule.
##
## Two defects previously made these completely non-functional: no
## CollisionShape2D (an Area2D with no shape detects nothing, so the capsule
## could never be caught) and no visual child (a CollisionShape2D does not
## render, so it was invisible while falling). Both are fixed here.
##
## Effect semantics live in PowerUpManager; this node owns only the capsule's
## fall and its capture. See docs/POWERUP_INTERACTIONS.md.

enum Type {
	EXPAND_PADDLE, SHRINK_PADDLE, SUPER_SHRINK, GRAB_PADDLE, SHOOTING_PADDLE, KILL_PADDLE,
	SPLIT_BALL, SHRINK_BALL, FAST_BALL, SLOW_BALL, FIREBALL,
	THRU_BRICK, SET_OFF_EXPLODING, LEVEL_WARP, ZAP_BRICKS, MULTIPLY_EXPLODING, FALLING_BRICKS,
	EXTRA_LIFE,
}

const CAPSULE_SIZE := Vector2(28, 14)
const FALL_SPEED := 130.0
const DESPAWN_Y := 500.0  # just past the 480px playfield floor

const GOOD := Color(0.36, 0.68, 1.0)
const BALLMOD := Color(0.45, 0.88, 0.62)
const BOARDMOD := Color(0.80, 0.55, 1.0)
const BONUS := Color(1.0, 0.84, 0.28)
const HAZARD := Color(0.95, 0.30, 0.32)

## label, colour, harmful
const SPECS := {
	Type.EXPAND_PADDLE:      ["WIDE", GOOD, false],
	Type.SHRINK_PADDLE:      ["NARROW", HAZARD, true],
	Type.SUPER_SHRINK:       ["TINY", HAZARD, true],
	Type.GRAB_PADDLE:        ["GRAB", GOOD, false],
	Type.SHOOTING_PADDLE:    ["GUNS", GOOD, false],
	Type.KILL_PADDLE:        ["SKULL", HAZARD, true],
	Type.SPLIT_BALL:         ["SPLIT", BALLMOD, false],
	Type.SHRINK_BALL:        ["SMALL", HAZARD, true],
	Type.FAST_BALL:          ["FAST", HAZARD, true],
	Type.SLOW_BALL:          ["SLOW", BALLMOD, false],
	Type.FIREBALL:           ["FIRE", BALLMOD, false],
	Type.THRU_BRICK:         ["THRU", BALLMOD, false],
	Type.SET_OFF_EXPLODING:  ["BOOM", BOARDMOD, false],
	Type.LEVEL_WARP:         ["WARP", BOARDMOD, false],
	Type.ZAP_BRICKS:         ["ZAP", BOARDMOD, false],
	Type.MULTIPLY_EXPLODING: ["MULTI", BOARDMOD, false],
	Type.FALLING_BRICKS:     ["DROP", HAZARD, true],
	Type.EXTRA_LIFE:         ["1UP", BONUS, false],
}

var powerup_type: int = Type.EXPAND_PADDLE
var is_falling: bool = true

var _visual: ColorRect
var _label: Label

signal collected(type: int)

static func label_for(t: int) -> String:
	return SPECS.get(t, ["?", Color.WHITE, false])[0]

static func color_for(t: int) -> Color:
	return SPECS.get(t, ["?", Color.WHITE, false])[1]

static func is_harmful(t: int) -> bool:
	return SPECS.get(t, ["?", Color.WHITE, false])[2]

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

	# Padded box so the glyph's line-height cannot overflow the capsule.
	var box := CAPSULE_SIZE + Vector2(0, 8)
	_label = Label.new()
	_label.size = box
	_label.position = -box / 2.0
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 9)
	_label.add_theme_color_override("font_color", Color(0.06, 0.06, 0.09))
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)

	_refresh_visual()

func setup(type: int):
	powerup_type = type
	is_falling = true
	_refresh_visual()

func _refresh_visual():
	if _visual:
		_visual.color = color_for(powerup_type)
	if _label:
		_label.text = label_for(powerup_type)

func _physics_process(delta: float):
	if not is_falling:
		return
	position.y += FALL_SPEED * delta
	if position.y > DESPAWN_Y:
		queue_free()

func _on_body_entered(body):
	if not is_falling:
		return
	if body.is_in_group("paddle"):
		is_falling = false
		collected.emit(powerup_type)
		queue_free()

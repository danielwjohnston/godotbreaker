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

## The original signalled a capsule's nature by colour, per its README:
##   "Catch blue bonuses for good options, red ones for bad options, and
##    grey ones for mixed blessings."
## Three categories, not an arbitrary palette. Our colours, their semantics.
enum Kind { GOOD, BAD, MIXED }

const GOOD := Color(0.30, 0.62, 1.00)   # blue  - good option
const BAD := Color(0.95, 0.27, 0.29)    # red   - bad option
const MIXED := Color(0.62, 0.64, 0.68)  # grey  - mixed blessing

## label, kind
const SPECS := {
	Type.EXPAND_PADDLE:      ["WIDE", Kind.GOOD],
	Type.SHRINK_PADDLE:      ["NARROW", Kind.BAD],
	Type.SUPER_SHRINK:       ["TINY", Kind.BAD],
	Type.GRAB_PADDLE:        ["GRAB", Kind.GOOD],
	Type.SHOOTING_PADDLE:    ["GUNS", Kind.GOOD],
	Type.KILL_PADDLE:        ["SKULL", Kind.BAD],
	Type.SPLIT_BALL:         ["SPLIT", Kind.GOOD],
	Type.SHRINK_BALL:        ["SMALL", Kind.MIXED],
	Type.FAST_BALL:          ["FAST", Kind.MIXED],
	Type.SLOW_BALL:          ["SLOW", Kind.GOOD],
	Type.FIREBALL:           ["FIRE", Kind.GOOD],
	Type.THRU_BRICK:         ["THRU", Kind.GOOD],
	Type.SET_OFF_EXPLODING:  ["BOOM", Kind.GOOD],
	Type.LEVEL_WARP:         ["WARP", Kind.GOOD],
	Type.ZAP_BRICKS:         ["ZAP", Kind.GOOD],
	Type.MULTIPLY_EXPLODING: ["MULTI", Kind.MIXED],
	Type.FALLING_BRICKS:     ["DROP", Kind.BAD],
	Type.EXTRA_LIFE:         ["1UP", Kind.GOOD],
}

const KIND_COLORS := { Kind.GOOD: GOOD, Kind.BAD: BAD, Kind.MIXED: MIXED }

var powerup_type: int = Type.EXPAND_PADDLE
var is_falling: bool = true

var _visual: ColorRect
var _label: Label

signal collected(type: int)

static func label_for(t: int) -> String:
	return SPECS.get(t, ["?", Kind.MIXED])[0]

static func kind_for(t: int) -> int:
	return SPECS.get(t, ["?", Kind.MIXED])[1]

static func color_for(t: int) -> Color:
	return KIND_COLORS.get(kind_for(t), Color.WHITE)

static func is_harmful(t: int) -> bool:
	return kind_for(t) == Kind.BAD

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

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
const STANDARD_COLOR := Color(0.90, 0.18, 0.18)
const EXPLOSIVE_COLOR := Color(1.00, 0.55, 0.15)
## An invisible brick once its first hit has revealed it.
const REVEALED_COLOR := Color(0.78, 0.80, 0.92)
## A hardening brick before its first hit turns it to steel.
const HARDENING_COLOR := Color(0.36, 0.62, 0.66)

## What struck the brick last. Classic scoring and classic capsule launches
## depend on the source, so every hitter stamps the brick before damaging it.
enum Hit { NONE, BALL, BULLET, EXPLOSION, DETONATE, LIGHTNING }

var health: int = 1
var brick_type: String = "standard"
var points: int = 10
var color: Color = Color.RED
var max_health: int = 1

var is_destroyed: bool = false

var last_hit_by: int = Hit.NONE
## Speed level of the ball that struck it (classic scoring is 2 x level).
var hit_level: int = 5
## The striking ball's velocity BEFORE it bounced, px/sec. A classic capsule
## leaves the brick with this velocity's x and half its y.
var hit_velocity: Vector2 = Vector2.ZERO
## Destroyed outright by Thru Brick while it still had more to it than one
## ordinary hit (a multi-hit brick not on its last hit, a hidden, hardening or
## steel brick). The original rolls no capsule for those.
var smashed_early: bool = false

var _visual: ColorRect
var _lit: ColorRect
var _shade: ColorRect
var _collision_shape: CollisionShape2D

signal destroyed(brick: Brick)
signal damaged(brick: Brick)
## An indestructible brick turned breakable, so it now counts toward clearing
## the board (classic Zap, Fireball and Multiply can all do this).
signal became_destructible(brick: Brick)
## A hardening brick took its first hit and is now steel. That counts as
## clearing it, exactly as in the original.
signal hardened(brick: Brick)

func _ready():
	add_to_group("brick")

	var shape := RectangleShape2D.new()
	shape.size = BRICK_SIZE
	_collision_shape = CollisionShape2D.new()
	_collision_shape.shape = shape
	add_child(_collision_shape)

	# Drop shadow first, so it renders behind the face.
	var shadow := ColorRect.new()
	shadow.color = Color(0, 0, 0, 0.42)
	shadow.size = BRICK_SIZE
	shadow.position = -BRICK_SIZE / 2.0 + Vector2(3, 3)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shadow)

	_visual = ColorRect.new()
	_visual.size = BRICK_SIZE
	_visual.position = -BRICK_SIZE / 2.0
	_visual.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_visual)

	# Bevel. A flat rectangle reads as a sticker; a lit top edge and a shaded
	# bottom edge make it read as a solid block with a light source above-left.
	_lit = ColorRect.new()
	_lit.size = Vector2(BRICK_SIZE.x, 3)
	_lit.position = -BRICK_SIZE / 2.0
	_lit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_lit)

	var lit_side := ColorRect.new()
	lit_side.color = Color(1, 1, 1, 0.22)
	lit_side.size = Vector2(3, BRICK_SIZE.y)
	lit_side.position = -BRICK_SIZE / 2.0
	lit_side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lit_side)

	_shade = ColorRect.new()
	_shade.size = Vector2(BRICK_SIZE.x, 3)
	_shade.position = Vector2(-BRICK_SIZE.x / 2.0, BRICK_SIZE.y / 2.0 - 3)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)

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
		"invisible":
			health = 1   # its first hit only reveals it (see take_damage)
			points = 10
		"hardening":
			health = 1
			points = 10

	max_health = maxi(health, 1)
	# Invisible bricks collide but are not drawn until revealed.
	visible = brick_type != "invisible"
	_refresh_visual()

func is_indestructible() -> bool:
	return brick_type == "invulnerable"

func ignite() -> void:
	"""Classic Fireball / Multiply: become an explosive charge, whatever it was."""
	if is_destroyed or brick_type == "explosive":
		return
	var was_solid := is_indestructible()
	setup("explosive", 1, 50, EXPLOSIVE_COLOR)
	if was_solid:
		became_destructible.emit(self)

func smash() -> void:
	"""Thru Brick: destroy outright, whatever is left of it."""
	smashed_early = is_indestructible() or brick_type in ["invisible", "hardening"] \
		or (brick_type == "multi_hit" and health > 1)
	destroy()

func reveal() -> void:
	"""An invisible brick becomes an ordinary, visible one."""
	if brick_type == "invisible":
		setup("standard", 1, 10, REVEALED_COLOR)

func soften() -> void:
	"""Classic Zap: indestructible bricks turn breakable, multi-hit bricks go to
	their last hit, invisible bricks show, hardening bricks turn ordinary."""
	if is_destroyed:
		return
	if brick_type == "invisible":
		reveal()
	elif brick_type == "hardening":
		setup("standard", 1, 10, STANDARD_COLOR)
	elif is_indestructible():
		setup("standard", 1, 10, STANDARD_COLOR)
		became_destructible.emit(self)
	elif brick_type == "multi_hit" and health > 1:
		health = 1
		_refresh_visual()

func take_damage(amount: int = 1) -> bool:
	"""Apply damage. Returns true if this call destroyed the brick.

	The default argument keeps this compatible with both `take_damage()` and
	`take_damage(1)` call sites.
	"""
	if is_destroyed or is_indestructible():
		return false

	# The original's two transforming bricks: an invisible one is revealed as
	# an ordinary brick, a hardening one turns to steel. Neither is destroyed.
	if brick_type == "invisible":
		reveal()
		damaged.emit(self)
		return false
	if brick_type == "hardening":
		setup("invulnerable", 9999, 0)
		hardened.emit(self)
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
		if _lit:
			_lit.color = color.lightened(0.40)
		if _shade:
			_shade.color = color.darkened(0.40)
		return
	# Darken progressively as a multi-hit brick loses health so damage is readable.
	var wear := 1.0 - (float(health) / float(max_health))
	var face := color.darkened(wear * 0.55)
	_visual.color = face
	if _lit:
		_lit.color = face.lightened(0.45)
	if _shade:
		_shade.color = face.darkened(0.45)

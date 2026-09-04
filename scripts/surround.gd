extends Node2D
class_name Surround

## Fills the area outside the logical playfield on displays that are not 4:3.
##
## With stretch aspect "expand" the viewport takes the display's real shape, so
## on an ultrawide there is live space either side of the play area. Left bare it
## reads as a bug; framed, it reads as an arcade cabinet bezel — and it is where
## per-chapter decoration will eventually live.

const PlayfieldCfg = preload("res://scripts/playfield.gd")

const SURROUND := Color(0.05, 0.055, 0.075)
const EDGE := Color(0.22, 0.24, 0.32)
const EDGE_W := 2.0

func _ready():
	z_index = -100          # behind everything in the playfield
	get_viewport().size_changed.connect(queue_redraw)

func _draw():
	var vp: Vector2 = get_viewport().get_visible_rect().size
	var origin: Vector2 = PlayfieldCfg.origin_in(vp)
	var field := Rect2(origin, PlayfieldCfg.SIZE)

	# Everything outside the field, in local space (this node sits at 0,0).
	var me := -position
	draw_rect(Rect2(me, vp), SURROUND)
	# Punch the field back out so the playfield's own background shows.
	draw_rect(Rect2(me + field.position, field.size), Color(0.08, 0.08, 0.11))
	# A bezel edge so the boundary is deliberate.
	draw_rect(Rect2(me + field.position, field.size), EDGE, false, EDGE_W)

extends Node2D
class_name Surround

## Fills the area outside the logical playfield on displays that are not 4:3.
##
## With stretch aspect "expand" the viewport takes the display's real shape, so
## on an ultrawide there is live space either side of the play area. Left bare it
## reads as a bug; framed, it reads as an arcade cabinet bezel — and it is where
## per-chapter decoration will eventually live.

const PlayfieldCfg = preload("res://scripts/playfield.gd")
const BoardGen = preload("res://scripts/board_generator.gd")
## The playfield backdrop (the original had MBBKGRND.PCX; this is our own): a
## dark vertical gradient with a faint grid on the brick cells, kept low enough
## in contrast that bricks and ball always read first.
const FIELD_TOP := Color(0.10, 0.10, 0.15)
const FIELD_BOTTOM := Color(0.06, 0.06, 0.08)
const GRID := Color(0.55, 0.65, 0.95, 0.045)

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
	# The field itself: gradient, then the brick grid.
	var top := me + field.position
	var bands := 48
	for i in range(bands):
		var y := top.y + field.size.y * i / bands
		draw_rect(Rect2(Vector2(top.x, y), Vector2(field.size.x, field.size.y / bands + 1.0)),
			FIELD_TOP.lerp(FIELD_BOTTOM, float(i) / (bands - 1)))
	var grid_origin := top + Vector2(BoardGen.START_X, BoardGen.START_Y)
	var grid_size := Vector2(BoardGen.GRID_COLS * BoardGen.BRICK_W, BoardGen.GRID_ROWS * BoardGen.BRICK_H)
	for c in range(BoardGen.GRID_COLS + 1):
		var x := grid_origin.x + c * BoardGen.BRICK_W
		draw_line(Vector2(x, grid_origin.y), Vector2(x, grid_origin.y + grid_size.y), GRID, 1.0)
	for r in range(BoardGen.GRID_ROWS + 1):
		var y := grid_origin.y + r * BoardGen.BRICK_H
		draw_line(Vector2(grid_origin.x, y), Vector2(grid_origin.x + grid_size.x, y), GRID, 1.0)
	# A bezel edge so the boundary is deliberate.
	draw_rect(Rect2(me + field.position, field.size), EDGE, false, EDGE_W)

extends Control
class_name BoardEditor

## The board editor, as the original shipped one (Ctrl-F1 at its title screen).
##
## Paints the campaign's 50 boards on the game's own 12x14 grid, at the cells'
## real positions. Edits are saved to the player's board set
## (BoardGenerator.USER_BOARD_PATH), which then replaces the shipped one;
## "Originals" goes back to the shipped boards. A board can be played straight
## from here.

const BoardGen = preload("res://scripts/board_generator.gd")
const BrickScript = preload("res://scripts/brick.gd")

## [letter, name, swatch colour]. "." erases.
const PALETTE := [
	["S", "Standard", BrickScript.STANDARD_COLOR],
	["M", "Multi-hit", Color(0.25, 0.45, 0.95)],
	["E", "Explosive", BrickScript.EXPLOSIVE_COLOR],
	["I", "Steel", Color(0.45, 0.45, 0.50)],
	["V", "Invisible", BrickScript.REVEALED_COLOR],
	["R", "Hardening", BrickScript.HARDENING_COLOR],
	[".", "Erase", Color(0.10, 0.10, 0.14)],
]

var generator            # the game's BoardGenerator
var boards: Array = []   # working copy: [{name, rows: Array[String] of GRID_COLS chars}]
var index: int = 0       # board being edited, 0-based
var brush: int = 0       # PALETTE index
var dirty: bool = false
var _painting: String = ""
var _confirm_reset: bool = false

var _title: Label
var _status: Label
var _swatches: Array = []

signal play_board(level: int)
signal closed

func setup(gen) -> void:
	generator = gen

const PlayfieldCfg = preload("res://scripts/playfield.gd")

func _ready():
	# Explicit, not anchored: under a CanvasLayer the anchors left this 0 x 0,
	# so nothing behind the grid was covered and no click reached _gui_input.
	position = Vector2.ZERO
	size = PlayfieldCfg.SIZE
	mouse_filter = Control.MOUSE_FILTER_STOP

	_title = _label("", 16, Color.WHITE, Vector2(120, 10), Vector2(400, 24))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_button("<", Vector2(80, 8), Vector2(36, 28), func(): select_board(index - 1))
	_button(">", Vector2(524, 8), Vector2(36, 28), func(): select_board(index + 1))

	for i in range(PALETTE.size()):
		var swatch := Button.new()
		swatch.text = "%d %s" % [i + 1, PALETTE[i][1]]
		swatch.position = Vector2(8 + i * 89, 350)
		swatch.size = Vector2(86, 26)
		swatch.add_theme_font_size_override("font_size", 11)
		swatch.toggle_mode = true
		swatch.pressed.connect(set_brush.bind(i))
		add_child(swatch)
		_swatches.append(swatch)

	_status = _label("", 12, Color(0.75, 0.80, 0.90), Vector2(0, 384), Vector2(640, 18))
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var hint := _label("Left button paints, right button erases  ·  keys 1-7 pick a brick", 11,
		Color(0.55, 0.60, 0.70), Vector2(0, 402), Vector2(640, 16))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var x := 20
	for spec in [["Play", play_current], ["Save", save], ["Revert", revert_board],
			["Originals", reset_to_originals], ["Back", close]]:
		_button(spec[0], Vector2(x, 428), Vector2(112, 36), spec[1])
		x += 122

func open() -> void:
	"""Start editing from the boards the game is playing now."""
	boards.clear()
	for b in generator.boards:
		boards.append({"name": b.get("name", ""), "rows": _grid(b.get("rows", []))})
	dirty = false
	_confirm_reset = false
	select_board(index)
	set_brush(brush)
	visible = true

func close() -> void:
	visible = false
	closed.emit()

static func _grid(rows: Array) -> Array:
	"""Rows padded to the full 12 x 14 grid, '.' for empty."""
	var out: Array = []
	for y in range(BoardGen.GRID_ROWS):
		var line := String(rows[y]) if y < rows.size() else ""
		line = line.replace(" ", ".").substr(0, BoardGen.GRID_COLS)
		while line.length() < BoardGen.GRID_COLS:
			line += "."
		out.append(line)
	return out

func select_board(i: int) -> void:
	if boards.is_empty():
		return
	index = posmod(i, boards.size())
	_refresh()

func set_brush(i: int) -> void:
	brush = clampi(i, 0, PALETTE.size() - 1)
	for j in range(_swatches.size()):
		_swatches[j].set_pressed_no_signal(j == brush)

func cell_at(pos: Vector2) -> Vector2i:
	var cell := BoardGen.cell_of(pos)
	return cell if BoardGen.in_grid(cell) else Vector2i(-1, -1)

func paint(cell: Vector2i, letter: String) -> void:
	if not BoardGen.in_grid(cell):
		return
	var rows: Array = boards[index]["rows"]
	var line: String = rows[cell.y]
	if line[cell.x] == letter:
		return
	rows[cell.y] = line.left(cell.x) + letter + line.substr(cell.x + 1)
	dirty = true
	_refresh()

func letter_at(cell: Vector2i) -> String:
	return boards[index]["rows"][cell.y][cell.x]

func save() -> bool:
	var ok: bool = generator.save_custom(boards)
	if ok:
		dirty = false
	_refresh("Saved. The game now plays your boards." if ok else "Could not save the boards.")
	return ok

func revert_board() -> void:
	"""Throw away unsaved changes to this board."""
	boards[index]["rows"] = _grid(generator.boards[index].get("rows", []))
	_refresh("Board %d reverted." % (index + 1))

func reset_to_originals() -> void:
	"""Two presses: back to the boards the game shipped with."""
	if not _confirm_reset:
		_confirm_reset = true
		_refresh("Press Originals again to discard every edit and restore the shipped boards.")
		return
	_confirm_reset = false
	generator.reset_custom()
	open()
	_refresh("The shipped boards are back.")

func play_current() -> void:
	if dirty:
		save()
	visible = false
	play_board.emit(index + 1)

func walled_in() -> int:
	"""Bricks the ball could never reach, assuming every hardening brick has
	turned to steel -- the editor's warning, the same check the test suite
	makes of the shipped boards."""
	return BoardGen.unreachable(boards[index]["rows"], "IR", "SMEV") \
		+ BoardGen.unreachable(boards[index]["rows"], "I", "R")

func _refresh(note: String = "") -> void:
	if boards.is_empty():
		return
	var board: Dictionary = boards[index]
	# Shipped names already lead with their number ("34. Lattice").
	var shown_name: String = board["name"]
	var dot := shown_name.find(". ")
	if dot > 0 and shown_name.left(dot).is_valid_int():
		shown_name = shown_name.substr(dot + 2)
	_title.text = "BOARD %d of %d:  %s%s" % [index + 1, boards.size(), shown_name,
		"  *" if dirty else ""]
	var count := 0
	for line in board["rows"]:
		for c in String(line):
			if c in "SMEVR":
				count += 1
	var trapped := walled_in()
	var info := "%d bricks to clear" % count
	if count == 0:
		info += "  --  this board has nothing to clear"
	if trapped > 0:
		info += "  --  WARNING: %d can never be reached" % trapped
	_status.text = note if not note.is_empty() else info
	queue_redraw()

func _draw():
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.03, 0.03, 0.05))
	if boards.is_empty():
		return
	var rows: Array = boards[index]["rows"]
	for y in range(BoardGen.GRID_ROWS):
		for x in range(BoardGen.GRID_COLS):
			var centre: Vector2 = BoardGen.cell_center(Vector2i(x, y))
			var rect := Rect2(centre - Vector2(BoardGen.BRICK_W, BoardGen.BRICK_H) / 2.0,
				Vector2(BoardGen.BRICK_W, BoardGen.BRICK_H))
			var letter: String = rows[y][x]
			if letter == ".":
				draw_rect(rect, Color(0.25, 0.27, 0.35, 0.5), false, 1.0)
				continue
			var colour := Color.WHITE
			for p in PALETTE:
				if p[0] == letter:
					colour = p[2]
			draw_rect(rect.grow(-1.0), colour)
			if letter == "V":   # invisible in play: drawn hatched here
				draw_line(rect.position + Vector2(4, 4), rect.end - Vector2(4, 4),
					Color(0.1, 0.1, 0.15), 1.5)
			elif letter == "R":
				draw_rect(rect.grow(-4.0), Color(0.85, 0.9, 0.95, 0.6), false, 1.5)

func _gui_input(event: InputEvent):
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_painting = PALETTE[brush][0]
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			_painting = "."
		var cell := cell_at(event.position)
		if cell.x >= 0 and not _painting.is_empty():
			paint(cell, _painting)
	elif event is InputEventMouseButton and not event.pressed:
		_painting = ""
	elif event is InputEventMouseMotion and not _painting.is_empty():
		var cell := cell_at(event.position)
		if cell.x >= 0:
			paint(cell, _painting)

func _unhandled_key_input(event: InputEvent):
	if not visible or not (event is InputEventKey) or not event.pressed:
		return
	if event.keycode >= KEY_1 and event.keycode <= KEY_7:
		set_brush(event.keycode - KEY_1)
		get_viewport().set_input_as_handled()

func _label(text: String, size_px: int, colour: Color, pos: Vector2, box: Vector2) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = box
	l.add_theme_font_size_override("font_size", size_px)
	l.add_theme_color_override("font_color", colour)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l

func _button(text: String, pos: Vector2, box: Vector2, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = pos
	b.size = box
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(action)
	add_child(b)
	return b

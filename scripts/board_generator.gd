extends Node
class_name BoardGenerator

## Loads the campaign board set from data.
##
## Boards were previously GDScript array literals, so content could not grow
## without editing code. They now live in boards/campaign.txt and are parsed at
## startup; see tools/gen_boards.py. The original shipped its boards as an
## external data file (DEFAULT.BDS) with an editor, which is the same shape.

const BrickScript = preload("res://scripts/brick.gd")
const BOARD_PATH := "res://boards/campaign.txt"

# 12 columns x 40px = 480px, centred in a 640px playfield.
const GRID_COLS := 12
const BRICK_W := 40.0
const BRICK_H := 20.0
const START_X := 80.0
const START_Y := 60.0
## Rows a brick may occupy. Row 13 ends at y=340, well above the paddle at 450:
## the original's 20-row grid likewise ends at y=350 with its paddle at 450, and
## that grid floor is what stops Falling Bricks reaching the ball-loss line.
const GRID_ROWS := 14

## The player's own edits from the board editor. When present it replaces the
## shipped set, as the original's editor rewrote its DEFAULT.BDS.
const USER_BOARD_PATH := "user://dx_ball_boards.txt"
## Used only if the data file is missing or empty, so the game still runs.
const FALLBACK := ["SSSSSSSSSSSS", "SSSSSSSSSSSS", "SSSSSSSSSSSS"]

var boards: Array = []      # Array[Dictionary]: {name: String, rows: Array[String]}
## True when the boards came from the player's edited set.
var using_custom: bool = false

func _ready():
	load_boards()

func load_boards() -> int:
	boards.clear()
	var text := ""
	using_custom = false
	for path in [USER_BOARD_PATH, BOARD_PATH]:
		if not FileAccess.file_exists(path):
			continue
		var f := FileAccess.open(path, FileAccess.READ)
		if f:
			text = f.get_as_text()
		if not text.strip_edges().is_empty():
			using_custom = path == USER_BOARD_PATH
			break
	if text.strip_edges().is_empty():
		push_warning("BoardGenerator: %s missing or empty; using fallback board" % BOARD_PATH)
		boards.append({"name": "Fallback", "rows": FALLBACK.duplicate()})
		return boards.size()

	var current_name := ""
	var current_rows: Array = []
	for raw_line in text.split("\n"):
		var line: String = raw_line.replace("\r", "")
		if line.begins_with("#"):
			# A comment line starts a new board only if it follows a completed one.
			if not current_rows.is_empty():
				boards.append({"name": current_name, "rows": current_rows})
				current_rows = []
			current_name = line.substr(1).strip_edges()
			continue
		if line.strip_edges().is_empty():
			if not current_rows.is_empty():
				boards.append({"name": current_name, "rows": current_rows})
				current_rows = []
			continue
		current_rows.append(line)
	if not current_rows.is_empty():
		boards.append({"name": current_name, "rows": current_rows})

	return boards.size()

func save_custom(edited: Array) -> bool:
	"""Write an edited board set to the player's file and play from it."""
	var f := FileAccess.open(USER_BOARD_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(board_text(edited))
	f = null
	return load_boards() > 0 and using_custom

func reset_custom() -> void:
	"""Back to the shipped boards."""
	if FileAccess.file_exists(USER_BOARD_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(USER_BOARD_PATH))
	load_boards()

static func board_text(board_set: Array) -> String:
	"""The data-file form of a board set. Empty cells are written as '.', since
	a row of spaces would read back as the blank line that ends a board."""
	var out := "# DX-Ball campaign board set (edited in the game's board editor)\n"
	out += "# S standard  M multi-hit  E explosive  I indestructible\n"
	out += "# V invisible  R hardening (turns indestructible when hit)  . empty\n\n"
	for board in board_set:
		out += "# %s\n" % board.get("name", "Untitled")
		var lines: Array = []
		for row in board.get("rows", []):
			var cells: String = String(row).replace(" ", ".").substr(0, GRID_COLS)
			while cells.ends_with("."):
				cells = cells.left(cells.length() - 1)
			lines.append(cells if not cells.is_empty() else ".")
		while lines.size() > 1 and lines[-1] == ".":
			lines.pop_back()
		if lines.is_empty():
			lines.append(".")
		for line in lines:
			out += line + "\n"
		out += "\n"
	return out

static func unreachable(rows: Array, walls: String = "I", counted: String = "SMEVR") -> int:
	"""Bricks the ball can never reach: a flood fill from outside the grid in
	which only `walls` cells block. Pass walls "IR" for the worst case, every
	hardening brick already steel."""
	var h: int = rows.size()
	if h == 0:
		return 0
	var w: int = GRID_COLS
	var seen := {Vector2i(0, 0): true}
	var queue: Array = [Vector2i(0, 0)]
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_back()
		for d in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
			var n: Vector2i = cur + d
			if n.x < 0 or n.x > w + 1 or n.y < 0 or n.y > h + 1 or seen.has(n):
				continue
			var ch := " "
			if n.y >= 1 and n.y <= h and n.x >= 1 and n.x <= w:
				var line: String = rows[n.y - 1]
				if n.x - 1 < line.length():
					ch = line[n.x - 1]
			if walls.contains(ch):
				continue
			seen[n] = true
			queue.append(n)
	var trapped := 0
	for y in range(h):
		var line: String = rows[y]
		for x in range(mini(line.length(), w)):
			if counted.contains(line[x]) and not seen.has(Vector2i(x + 1, y + 1)):
				trapped += 1
	return trapped

func board_count() -> int:
	return maxi(boards.size(), 1)

func get_board_for_level(level: int) -> Dictionary:
	"""Level is 1-based. Past the end of the set, wrap rather than dead-end."""
	if boards.is_empty():
		load_boards()
	var idx: int = (maxi(level, 1) - 1) % board_count()
	return boards[idx]

func get_board_name(level: int) -> String:
	var b := get_board_for_level(level)
	var n: String = b.get("name", "")
	return n if not n.is_empty() else "Level %d" % level

func create_board(level: int, bricks_container: Node, game_ref) -> int:
	"""Spawn a level's bricks. Returns the DESTRUCTIBLE brick count.

	Indestructible bricks are deliberately excluded from the count: counting them
	would make the board impossible to complete.
	"""
	var board := get_board_for_level(level)
	var rows: Array = board.get("rows", FALLBACK)
	var destructible := 0

	for row in range(rows.size()):
		var line: String = rows[row]
		for col in range(mini(line.length(), GRID_COLS)):
			var ch := line[col]
			if ch == " " or ch == ".":
				continue

			spawn_brick(Vector2i(col, row), ch, bricks_container, game_ref)
			if ch != "I":
				destructible += 1

	return destructible

static func cell_center(cell: Vector2i) -> Vector2:
	return Vector2(START_X + cell.x * BRICK_W + BRICK_W / 2.0,
		START_Y + cell.y * BRICK_H + BRICK_H / 2.0)

static func cell_of(pos: Vector2) -> Vector2i:
	return Vector2i(floori((pos.x - START_X) / BRICK_W), floori((pos.y - START_Y) / BRICK_H))

static func in_grid(cell: Vector2i) -> bool:
	return cell.x >= 0 and cell.x < GRID_COLS and cell.y >= 0 and cell.y < GRID_ROWS

static func spawn_brick(cell: Vector2i, ch: String, bricks_container: Node, game_ref):
	"""Place one brick on the grid and wire it to the game. Board letters:
	S standard, M multi-hit, E explosive, I indestructible, V invisible,
	R hardening (turns indestructible when first hit)."""
	var brick = BrickScript.new()
	brick.position = cell_center(cell)
	bricks_container.add_child(brick)

	match ch:
		"S": brick.setup("standard", 1, 10, BrickScript.STANDARD_COLOR)
		"M": brick.setup("multi_hit", 3, 20, Color(0.25, 0.45, 0.95))
		"E": brick.setup("explosive", 1, 50, BrickScript.EXPLOSIVE_COLOR)
		"I": brick.setup("invulnerable", 9999, 0, Color(0.45, 0.45, 0.50))
		"V": brick.setup("invisible", 1, 10, BrickScript.REVEALED_COLOR)
		"R": brick.setup("hardening", 1, 10, BrickScript.HARDENING_COLOR)
		_:  brick.setup("standard", 1, 10, BrickScript.STANDARD_COLOR)

	brick.destroyed.connect(game_ref._on_brick_destroyed)
	brick.damaged.connect(game_ref._on_brick_damaged)
	brick.became_destructible.connect(game_ref._on_brick_became_destructible)
	brick.hardened.connect(game_ref._on_brick_hardened)
	return brick

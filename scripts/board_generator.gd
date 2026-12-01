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

## Used only if the data file is missing or empty, so the game still runs.
const FALLBACK := ["SSSSSSSSSSSS", "SSSSSSSSSSSS", "SSSSSSSSSSSS"]

var boards: Array = []      # Array[Dictionary]: {name: String, rows: Array[String]}

func _ready():
	load_boards()

func load_boards() -> int:
	boards.clear()
	var text := ""
	if FileAccess.file_exists(BOARD_PATH):
		var f := FileAccess.open(BOARD_PATH, FileAccess.READ)
		if f:
			text = f.get_as_text()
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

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

			var brick = BrickScript.new()
			brick.position = Vector2(
				START_X + col * BRICK_W + BRICK_W / 2.0,
				START_Y + row * BRICK_H + BRICK_H / 2.0)
			bricks_container.add_child(brick)

			match ch:
				"S": brick.setup("standard", 1, 10, Color(0.90, 0.18, 0.18))
				"M": brick.setup("multi_hit", 3, 20, Color(0.25, 0.45, 0.95))
				"E": brick.setup("explosive", 1, 50, Color(1.00, 0.55, 0.15))
				"I": brick.setup("invulnerable", 9999, 0, Color(0.45, 0.45, 0.50))
				_:  brick.setup("standard", 1, 10, Color(0.90, 0.18, 0.18))

			if ch != "I":
				destructible += 1

			brick.destroyed.connect(game_ref._on_brick_destroyed)
			brick.damaged.connect(game_ref._on_brick_damaged)

	return destructible

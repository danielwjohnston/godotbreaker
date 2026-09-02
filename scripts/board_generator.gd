extends Node
class_name BoardGenerator

# Preload scripts
var BrickScript = preload("res://scripts/brick.gd")

# Board parameters by difficulty
const EASY_BOARDS = [
	{"name": "Basic", "rows": 4, "cols": 4, "types": ["standard", "standard", "standard", "multi_hit"]},
	{"name": "Multi-Hit", "rows": 4, "cols": 4, "types": ["multi_hit"]},
	{"name": "Explosive", "rows": 4, "cols": 4, "types": ["standard", "explosive"]},
]

const MEDIUM_BOARDS = [
	{"name": "Tight Squeeze", "rows": 5, "cols": 4, "types": ["standard", "multi_hit"]},
	{"name": "Explosive Chain", "rows": 5, "cols": 4, "types": ["explosive", "standard"]},
	{"name": "Mixed", "rows": 5, "cols": 4, "types": ["standard", "multi_hit", "explosive"]},
]

const HARD_BOARDS = [
	{"name": "Invulnerable", "rows": 5, "cols": 5, "types": ["invulnerable", "standard"]},
	{"name": "Dense", "rows": 6, "cols": 4, "types": ["standard", "multi_hit", "explosive"]},
	{"name": "Chaos", "rows": 5, "cols": 5, "types": ["standard", "multi_hit", "explosive", "invulnerable"]},
]

const EXTREME_BOARDS = [
	{"name": "Nightmare", "rows": 6, "cols": 5, "types": ["multi_hit", "explosive", "invulnerable"]},
	{"name": "Mayhem", "rows": 7, "cols": 5, "types": ["multi_hit", "explosive", "invulnerable", "standard"]},
	{"name": "Apocalypse", "rows": 7, "cols": 6, "types": ["multi_hit", "explosive", "invulnerable"]},
]

func get_board_for_level(level: int) -> Dictionary:
	"""Get board configuration for campaign level (1-12)."""
	var tier = (level - 1) / 3
	var board_index = (level - 1) % 3

	match tier:
		0:  # Levels 1-3: EASY
			return EASY_BOARDS[board_index]
		1:  # Levels 4-6: MEDIUM
			return MEDIUM_BOARDS[board_index]
		2:  # Levels 7-9: HARD
			return HARD_BOARDS[board_index]
		3:  # Levels 10-12: EXTREME
			return EXTREME_BOARDS[board_index % EXTREME_BOARDS.size()]
		_:  # Fallback to random extreme
			return EXTREME_BOARDS[randi() % EXTREME_BOARDS.size()]

func create_board(level: int, bricks_container: Node, game_ref) -> int:
	"""Generate and spawn board for given level. Returns brick count."""
	var config = get_board_for_level(level)
	var brick_count = 0

	var start_x = 40.0
	var start_y = 40.0
	var spacing_x = 48.0
	var spacing_y = 24.0

	# Generate brick grid
	for row in range(config["rows"]):
		for col in range(config["cols"]):
			var type_list = config["types"]
			var type = type_list[randi() % type_list.size()]

			var brick = BrickScript.new()
			brick.position = Vector2(start_x + col * spacing_x, start_y + row * spacing_y)
			brick.setup(type)
			brick.destroyed.connect(func(b): game_ref._on_brick_destroyed(b))
			bricks_container.add_child(brick)
			brick_count += 1

	return brick_count

func get_difficulty_tier(level: int) -> String:
	"""Get difficulty tier name for level."""
	var tier = (level - 1) / 3
	match tier:
		0:
			return "EASY"
		1:
			return "MEDIUM"
		2:
			return "HARD"
		3:
			return "EXTREME"
		_:
			return "UNKNOWN"

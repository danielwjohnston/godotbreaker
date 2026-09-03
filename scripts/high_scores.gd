extends Node
class_name HighScores

## Persistent top-10 table. The original shipped SCORE.DAT; we had no
## meta-progression at all, so a run left no trace once it ended.

const SAVE_PATH := "user://dx_ball_scores.json"
const TABLE_SIZE := 10
const NAME_LENGTH := 3
const DEFAULT_NAME := "AAA"

var entries: Array = []   # [{name: String, score: int, level: int}], score-descending

signal table_changed

func _ready():
	load_table()

func load_table() -> bool:
	entries.clear()
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return false
	var parsed = JSON.parse_string(f.get_as_text())
	if typeof(parsed) != TYPE_ARRAY:
		push_warning("HighScores: malformed table at %s; starting empty" % SAVE_PATH)
		return false
	for e in parsed:
		if typeof(e) == TYPE_DICTIONARY and e.has("score"):
			entries.append({
				"name": str(e.get("name", DEFAULT_NAME)).substr(0, NAME_LENGTH),
				"score": int(e.get("score", 0)),
				"level": int(e.get("level", 1)),
			})
	_sort()
	return true

func save_table() -> bool:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		push_warning("HighScores: cannot write %s" % SAVE_PATH)
		return false
	f.store_string(JSON.stringify(entries))
	return true

func _sort():
	entries.sort_custom(func(a, b): return int(a["score"]) > int(b["score"]))
	if entries.size() > TABLE_SIZE:
		entries.resize(TABLE_SIZE)

func qualifies(score: int) -> bool:
	"""A score of zero never qualifies, even on an empty table."""
	if score <= 0:
		return false
	if entries.size() < TABLE_SIZE:
		return true
	return score > int(entries[TABLE_SIZE - 1]["score"])

func rank_for(score: int) -> int:
	"""1-based rank this score would take, or -1 if it does not place."""
	if not qualifies(score):
		return -1
	var r := 1
	for e in entries:
		if int(e["score"]) >= score:
			r += 1
	return r

func submit(player_name: String, score: int, level: int) -> int:
	"""Insert if it qualifies. Returns the 1-based rank, or -1."""
	if not qualifies(score):
		return -1
	var clean := player_name.to_upper().strip_edges().substr(0, NAME_LENGTH)
	if clean.is_empty():
		clean = DEFAULT_NAME
	entries.append({"name": clean, "score": score, "level": level})
	_sort()
	save_table()
	table_changed.emit()
	for i in range(entries.size()):
		if int(entries[i]["score"]) == score and str(entries[i]["name"]) == clean:
			return i + 1
	return -1

func top(n: int = TABLE_SIZE) -> Array:
	return entries.slice(0, mini(n, entries.size()))

func best_score() -> int:
	return int(entries[0]["score"]) if not entries.is_empty() else 0

func clear_table():
	entries.clear()
	save_table()
	table_changed.emit()

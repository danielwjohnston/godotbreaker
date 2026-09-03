extends Node
class_name CampaignManager

var BoardGeneratorScript = preload("res://scripts/board_generator.gd")
var CampaignPersistenceScript = preload("res://scripts/campaign_persistence.gd")

var current_level: int = 1
var unlocked_levels: int = 1
var level_stats: Dictionary = {}
var campaign_high_score: int = 0
var board_generator
var persistence

signal level_changed(level: int)
signal level_complete(level: int)

func _ready():
	board_generator = BoardGeneratorScript.new()
	add_child(board_generator)

	persistence = CampaignPersistenceScript.new()
	add_child(persistence)

	_load_campaign_state()

func _load_campaign_state():
	"""Load campaign progress from save file."""
	if persistence and persistence.has_save():
		persistence.load_campaign(self)
	else:
		# Start new campaign
		current_level = 1
		unlocked_levels = 1
		level_stats = {}
		campaign_high_score = 0

func start_level(level: int):
	"""Start a campaign level."""
	if level > unlocked_levels and level > 1:
		print("Level %d not yet unlocked" % level)
		return

	current_level = level
	level_changed.emit(level)

func complete_level(score: int):
	"""Mark current level as complete."""
	if current_level not in level_stats:
		level_stats[current_level] = {"best_score": 0, "attempts": 0}

	var stats = level_stats[current_level]
	stats["attempts"] += 1
	stats["best_score"] = max(stats["best_score"], score)

	campaign_high_score = max(campaign_high_score, score)

	# Unlock next level
	if current_level >= unlocked_levels and unlocked_levels < total_levels():
		unlocked_levels = current_level + 1

	# Auto-save progress
	if persistence:
		persistence.save_campaign(self)

	level_complete.emit(current_level)

func total_levels() -> int:
	return board_generator.board_count() if board_generator else 1

func get_level_name(level: int) -> String:
	"""Get name of level from board generator."""
	return board_generator.get_board_name(level) if board_generator else "Level %d" % level

func get_level_stats(level: int) -> Dictionary:
	"""Get stats for a specific level."""
	if level in level_stats:
		return level_stats[level]
	return {"best_score": 0, "attempts": 0}

func next_level():
	"""Progress to next level."""
	if current_level < total_levels():
		start_level(current_level + 1)
	else:
		# Campaign complete
		print("Campaign complete!")

func restart_level():
	"""Restart current level."""
	start_level(current_level)

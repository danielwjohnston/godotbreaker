extends Node
class_name CampaignPersistence

const SAVE_PATH = "user://dx_ball_campaign.save"

func save_campaign(campaign_manager) -> bool:
	"""Save campaign progress to file."""
	var data = {
		"version": 1,
		"current_level": campaign_manager.current_level,
		"unlocked_levels": campaign_manager.unlocked_levels,
		"campaign_high_score": campaign_manager.campaign_high_score,
		"level_stats": campaign_manager.level_stats,
		"timestamp": Time.get_ticks_msec()
	}

	var json_string = JSON.stringify(data)
	var file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)

	if file == null:
		print("ERROR: Could not open file for writing: ", SAVE_PATH)
		return false

	file.store_string(json_string)
	print("Campaign saved: %d levels unlocked, high score: %d" % [data["unlocked_levels"], data["campaign_high_score"]])
	return true

func load_campaign(campaign_manager) -> bool:
	"""Load campaign progress from file."""
	if not FileAccess.file_exists(SAVE_PATH):
		print("No save file found: %s" % SAVE_PATH)
		return false

	var file = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		print("ERROR: Could not open file for reading: ", SAVE_PATH)
		return false

	var json_string = file.get_as_text()
	var json = JSON.new()
	var parse_result = json.parse(json_string)

	if parse_result != OK:
		print("ERROR: Failed to parse save file")
		return false

	var data = json.get_data()

	# Validate version
	if data.get("version", 0) != 1:
		print("WARNING: Save file version mismatch")

	# Restore campaign state
	campaign_manager.current_level = data.get("current_level", 1)
	campaign_manager.unlocked_levels = data.get("unlocked_levels", 1)
	campaign_manager.campaign_high_score = data.get("campaign_high_score", 0)
	# JSON object keys are STRINGS. Assigning them straight back left the manager
	# doing int lookups against string keys: every `if level in level_stats` missed,
	# attempt counts reset to 0 each session and the dict accumulated both "1" and 1.
	var raw_stats: Dictionary = data.get("level_stats", {})
	campaign_manager.level_stats = {}
	for k in raw_stats.keys():
		campaign_manager.level_stats[int(k)] = raw_stats[k]

	print("Campaign loaded: Level %d, %d levels unlocked, high score: %d" % [
		campaign_manager.current_level,
		campaign_manager.unlocked_levels,
		campaign_manager.campaign_high_score
	])
	return true

func delete_save() -> bool:
	"""Delete save file (complete reset)."""
	if FileAccess.file_exists(SAVE_PATH):
		var error = DirAccess.remove_absolute(SAVE_PATH)
		if error == OK:
			print("Save file deleted")
			return true
		else:
			print("ERROR: Could not delete save file")
			return false
	return true

func has_save() -> bool:
	"""Check if a save file exists."""
	return FileAccess.file_exists(SAVE_PATH)

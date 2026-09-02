extends CanvasLayer
class_name CampaignStatsScreen

var campaign_manager: CampaignManager

func _ready():
	# Create background
	var bg = ColorRect.new()
	bg.color = Color.BLACK
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	add_child(bg)

	# Title
	var title = Label.new()
	title.text = "CAMPAIGN PROGRESS"
	title.position = Vector2(150, 20)
	title.add_theme_font_size_override("font_size", 48)
	add_child(title)

	# Display progression
	if campaign_manager:
		var y = 100
		var spacing = 40

		# Campaign high score
		var high_score_label = Label.new()
		high_score_label.text = "Campaign High Score: %d" % campaign_manager.campaign_high_score
		high_score_label.position = Vector2(50, y)
		high_score_label.add_theme_font_size_override("font_size", 24)
		add_child(high_score_label)
		y += spacing + 20

		# Current level
		var current_label = Label.new()
		current_label.text = "Current Level: %d / 12" % campaign_manager.current_level
		current_label.position = Vector2(50, y)
		current_label.add_theme_font_size_override("font_size", 24)
		add_child(current_label)
		y += spacing

		# Unlocked levels
		var unlocked_label = Label.new()
		unlocked_label.text = "Unlocked: %d / 12" % campaign_manager.unlocked_levels
		unlocked_label.position = Vector2(50, y)
		unlocked_label.add_theme_font_size_override("font_size", 24)
		add_child(unlocked_label)
		y += spacing + 20

		# Level stats
		var stats_title = Label.new()
		stats_title.text = "LEVEL STATS:"
		stats_title.position = Vector2(50, y)
		stats_title.add_theme_font_size_override("font_size", 20)
		add_child(stats_title)
		y += spacing

		for level in range(1, campaign_manager.unlocked_levels + 1):
			var stats = campaign_manager.get_level_stats(level)
			var tier = campaign_manager.board_generator.get_difficulty_tier(level)
			var config = campaign_manager.board_generator.get_board_for_level(level)

			var stat_label = Label.new()
			stat_label.text = "Lv%d [%s] %s - Best: %d (Attempts: %d)" % [
				level, tier, config["name"], stats["best_score"], stats["attempts"]
			]
			stat_label.position = Vector2(70, y)
			stat_label.add_theme_font_size_override("font_size", 16)
			add_child(stat_label)
			y += 30

	# Instructions
	var hint = Label.new()
	hint.text = "Press ESC to close"
	hint.position = Vector2(200, 680)
	hint.add_theme_font_size_override("font_size", 16)
	add_child(hint)

func setup(campaign_mgr: CampaignManager):
	"""Connect to campaign manager."""
	campaign_manager = campaign_mgr

func show_stats():
	"""Display campaign stats."""
	visible = true

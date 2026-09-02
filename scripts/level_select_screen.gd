extends CanvasLayer
class_name LevelSelectScreen

var campaign_manager: CampaignManager
var selected_level: int = 1
var level_buttons: Array = []

func _ready():
	# Create background
	var bg = ColorRect.new()
	bg.color = Color.BLACK
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	add_child(bg)

	# Title
	var title = Label.new()
	title.text = "SELECT LEVEL"
	title.position = Vector2(200, 20)
	title.add_theme_font_size_override("font_size", 48)
	add_child(title)

	# Create level grid (3×4 = 12 levels)
	for level in range(1, 13):
		var row = (level - 1) / 4
		var col = (level - 1) % 4

		var x = 100 + col * 150
		var y = 100 + row * 100

		var btn = Control.new()
		btn.position = Vector2(x, y)
		btn.custom_minimum_size = Vector2(120, 80)
		add_child(btn)

		# Button background
		var rect = ColorRect.new()
		rect.color = Color.DARK_GRAY
		rect.size = Vector2(120, 80)
		btn.add_child(rect)

		# Level text
		var label = Label.new()
		label.text = "Level %d" % level
		label.add_theme_font_size_override("font_size", 20)
		label.position = Vector2(20, 15)
		btn.add_child(label)

		# Tier text
		if campaign_manager:
			var tier = Label.new()
			tier.text = campaign_manager.board_generator.get_difficulty_tier(level)
			tier.add_theme_font_size_override("font_size", 14)
			tier.position = Vector2(10, 45)
			btn.add_child(tier)

		level_buttons.append(btn)

	# Instructions
	var hint = Label.new()
	hint.text = "Click to select • ESC to exit"
	hint.position = Vector2(100, 520)
	hint.add_theme_font_size_override("font_size", 18)
	add_child(hint)

func setup(campaign_mgr: CampaignManager):
	"""Connect to campaign manager."""
	campaign_manager = campaign_mgr

func select_level(level: int) -> bool:
	"""Select and start a level."""
	if campaign_manager and level <= campaign_manager.unlocked_levels:
		selected_level = level
		campaign_manager.start_level(level)
		visible = false
		return true
	return false

func show_level_select():
	"""Show the level select screen."""
	visible = true

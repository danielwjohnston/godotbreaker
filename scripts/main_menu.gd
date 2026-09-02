extends CanvasLayer
class_name MainMenu

signal start_new_campaign
signal continue_campaign
signal play_arcade

var campaign_persistence: CampaignPersistence
var has_save: bool = false

func _ready():
	# Create background
	var bg = ColorRect.new()
	bg.color = Color.BLACK
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	add_child(bg)

	# Title
	var title = Label.new()
	title.text = "DX-BALL"
	title.position = Vector2(200, 100)
	title.add_theme_font_size_override("font_size", 72)
	add_child(title)

	var subtitle = Label.new()
	subtitle.text = "Arcade Breakout"
	subtitle.position = Vector2(250, 200)
	subtitle.add_theme_font_size_override("font_size", 28)
	add_child(subtitle)

	# Check for existing save
	campaign_persistence = CampaignPersistence.new()
	add_child(campaign_persistence)
	has_save = campaign_persistence.has_save()

	# Buttons
	var y = 350
	var button_width = 300
	var button_height = 60
	var center_x = 160

	# New Campaign Button
	var new_btn = _create_button("New Campaign", center_x, y, button_width, button_height)
	new_btn.pressed.connect(_on_new_campaign_pressed)
	add_child(new_btn)
	y += 100

	# Continue Campaign Button
	if has_save:
		var continue_btn = _create_button("Continue Campaign", center_x, y, button_width, button_height)
		continue_btn.pressed.connect(_on_continue_campaign_pressed)
		add_child(continue_btn)
		y += 100
	else:
		var no_save_label = Label.new()
		no_save_label.text = "(No save file)"
		no_save_label.position = Vector2(center_x + 80, y - 20)
		no_save_label.add_theme_font_size_override("font_size", 16)
		add_child(no_save_label)
		y += 100

	# Arcade Mode Button
	var arcade_btn = _create_button("Arcade Mode", center_x, y, button_width, button_height)
	arcade_btn.pressed.connect(_on_arcade_mode_pressed)
	add_child(arcade_btn)
	y += 100

	# Quit Button
	var quit_btn = _create_button("Quit", center_x, y, button_width, button_height)
	quit_btn.pressed.connect(_on_quit_pressed)
	add_child(quit_btn)

func _create_button(text: String, x: float, y: float, width: float, height: float) -> Button:
	"""Create a styled button."""
	var btn = Button.new()
	btn.text = text
	btn.position = Vector2(x, y)
	btn.size = Vector2(width, height)
	btn.add_theme_font_size_override("font_size", 24)
	return btn

func _on_new_campaign_pressed():
	"""Start a new campaign."""
	if has_save:
		campaign_persistence.delete_save()
	start_new_campaign.emit()
	visible = false

func _on_continue_campaign_pressed():
	"""Continue existing campaign."""
	continue_campaign.emit()
	visible = false

func _on_arcade_mode_pressed():
	"""Play arcade mode (no campaign)."""
	play_arcade.emit()
	visible = false

func _on_quit_pressed():
	"""Quit the game."""
	get_tree().quit()

func show_menu():
	"""Display the main menu."""
	visible = true

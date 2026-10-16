extends CanvasLayer
class_name MainMenu

const Rules = preload("res://scripts/rules.gd")

signal start_new_campaign
signal continue_campaign
signal play_arcade

var campaign_persistence: CampaignPersistence
var has_save: bool = false

## Rules screen. Lives on the title menu because gameplay reads the rules at
## the moment of each decision, so they must only change between games.
var options_panel: Control
var preset_buttons: Dictionary = {}    # Rules.Preset -> Button
var addon_boxes: Dictionary = {}       # addon key -> CheckBox
var _rules_label: Label
var _preset_label: Label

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
	title.position = Vector2(170, 40)
	title.add_theme_font_size_override("font_size", 72)
	add_child(title)

	var subtitle = Label.new()
	subtitle.text = "Arcade Breakout"
	subtitle.position = Vector2(210, 120)
	subtitle.add_theme_font_size_override("font_size", 28)
	add_child(subtitle)

	_rules_label = Label.new()
	_rules_label.position = Vector2(170, 154)
	_rules_label.size = Vector2(300, 20)
	_rules_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rules_label.add_theme_font_size_override("font_size", 16)
	_rules_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.3))
	add_child(_rules_label)

	# Check for existing save
	campaign_persistence = CampaignPersistence.new()
	add_child(campaign_persistence)
	has_save = campaign_persistence.has_save()

	# Buttons
	var y = 176
	var button_width = 300
	var button_height = 46
	var center_x = 170

	# New Campaign Button
	var new_btn = _create_button("New Campaign", center_x, y, button_width, button_height)
	new_btn.pressed.connect(_on_new_campaign_pressed)
	add_child(new_btn)
	y += 58

	# Continue Campaign Button
	if has_save:
		var continue_btn = _create_button("Continue Campaign", center_x, y, button_width, button_height)
		continue_btn.pressed.connect(_on_continue_campaign_pressed)
		add_child(continue_btn)
		y += 58
	else:
		var no_save_label = Label.new()
		no_save_label.text = "(No save file)"
		no_save_label.position = Vector2(center_x + 80, y - 20)
		no_save_label.add_theme_font_size_override("font_size", 16)
		add_child(no_save_label)
		y += 58

	# Arcade Mode Button
	var arcade_btn = _create_button("Arcade Mode", center_x, y, button_width, button_height)
	arcade_btn.pressed.connect(_on_arcade_mode_pressed)
	add_child(arcade_btn)
	y += 58

	var rules_btn = _create_button("Rules & Addons", center_x, y, button_width, button_height)
	rules_btn.pressed.connect(open_options)
	add_child(rules_btn)
	y += 58

	# Quit Button
	var quit_btn = _create_button("Quit", center_x, y, button_width, button_height)
	quit_btn.pressed.connect(_on_quit_pressed)
	add_child(quit_btn)

	_build_options_panel()
	_refresh_rules_ui()

func _build_options_panel():
	options_panel = Control.new()
	options_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	options_panel.visible = false
	add_child(options_panel)

	var bg = ColorRect.new()
	bg.color = Color(0.03, 0.03, 0.05)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	options_panel.add_child(bg)

	var title = Label.new()
	title.text = "RULES"
	title.position = Vector2(0, 8)
	title.size = Vector2(640, 40)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	options_panel.add_child(title)

	# Presets set every addon at once. Classic is the original game.
	var group := ButtonGroup.new()
	var x := 95
	for p in [Rules.Preset.CLASSIC, Rules.Preset.COMBO, Rules.Preset.ALL_NEW]:
		var b := _create_button(Rules.preset_name(p), x, 52, 145, 38)
		b.toggle_mode = true
		b.button_group = group
		b.add_theme_font_size_override("font_size", 18)
		b.pressed.connect(_on_preset_pressed.bind(p))
		options_panel.add_child(b)
		preset_buttons[p] = b
		x += 155

	_preset_label = Label.new()
	_preset_label.position = Vector2(0, 94)
	_preset_label.size = Vector2(640, 20)
	_preset_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_preset_label.add_theme_font_size_override("font_size", 13)
	_preset_label.add_theme_color_override("font_color", Color(0.7, 0.74, 0.82))
	options_panel.add_child(_preset_label)

	# One row per addon: the toggle, and what it changes.
	var y := 118
	for a in Rules.ADDONS:
		var box := CheckBox.new()
		box.text = a[1]
		box.position = Vector2(28, y)
		box.size = Vector2(250, 30)
		box.add_theme_font_size_override("font_size", 15)
		box.toggled.connect(_on_addon_toggled.bind(a[0]))
		options_panel.add_child(box)
		addon_boxes[a[0]] = box

		var help := Label.new()
		# Wrap BEFORE sizing: with wrap off, the label's minimum width is the
		# whole line, and setting the size first clamps it to that.
		help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		help.add_theme_font_size_override("font_size", 11)
		help.text = a[2]
		help.position = Vector2(284, y + 4)
		help.size = Vector2(336, 30)
		help.add_theme_color_override("font_color", Color(0.62, 0.66, 0.74))
		options_panel.add_child(help)
		y += 34

	var back := _create_button("Back", 245, 430, 150, 38)
	back.add_theme_font_size_override("font_size", 18)
	back.pressed.connect(close_options)
	options_panel.add_child(back)

func open_options():
	_refresh_rules_ui()
	options_panel.visible = true

func close_options():
	options_panel.visible = false
	_refresh_rules_ui()

func _on_preset_pressed(p: int):
	Rules.apply_preset(p)
	Rules.save_settings()
	_refresh_rules_ui()

func _on_addon_toggled(on: bool, key: String):
	Rules.set_addon(key, on)
	Rules.save_settings()
	_refresh_rules_ui()

func _refresh_rules_ui():
	if _rules_label:
		_rules_label.text = "Rules: %s" % Rules.preset_name()
	if _preset_label:
		var notes := {
			Rules.Preset.CLASSIC: "The original DX-Ball rules. Every addon off.",
			Rules.Preset.COMBO: "Original rules with english & spin, smart drops and quick anti-stall.",
			Rules.Preset.ALL_NEW: "Every addon on: this project's own rules.",
			Rules.Preset.CUSTOM: "Custom mix of addons.",
		}
		_preset_label.text = notes.get(Rules.preset, "")
	for p in preset_buttons:
		preset_buttons[p].set_pressed_no_signal(p == Rules.preset)
	for k in addon_boxes:
		addon_boxes[k].set_pressed_no_signal(Rules.on(k))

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
	if options_panel:
		options_panel.visible = false
	_refresh_rules_ui()

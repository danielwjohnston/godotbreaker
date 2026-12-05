extends CanvasLayer
class_name MainMenu

const Rules = preload("res://scripts/rules.gd")
const PowerUpScript = preload("res://scripts/powerup.gd")
const PowerUpIconScript = preload("res://scripts/powerup_icon.gd")
const TitleEffectsScript = preload("res://scripts/title_effects.gd")
const BoardEditorScript = preload("res://scripts/board_editor.gd")

## The original's title screen carried a bonus table; this is ours. Effects are
## the Classic ones -- the remix is described on the Rules screen.
const GUIDE := [
	[PowerUpScript.Type.EXPAND_PADDLE, "Expand Paddle", "Wider paddle, up to four widths."],
	[PowerUpScript.Type.SHRINK_PADDLE, "Shrink Paddle", "Narrower paddle."],
	[PowerUpScript.Type.SUPER_SHRINK, "Super Shrink", "Tiny paddle."],
	[PowerUpScript.Type.GRAB_PADDLE, "Grab Paddle", "Catches the ball; click to aim and let go."],
	[PowerUpScript.Type.SHOOTING_PADDLE, "Shooting Paddle", "Click to fire at the bricks."],
	[PowerUpScript.Type.KILL_PADDLE, "Kill Paddle", "Costs a life."],
	[PowerUpScript.Type.SPLIT_BALL, "Split Ball", "Every ball splits in two."],
	[PowerUpScript.Type.SHRINK_BALL, "Shrink Ball", "A smaller ball."],
	[PowerUpScript.Type.FAST_BALL, "Fast Ball", "Faster ball: more points a brick."],
	[PowerUpScript.Type.SLOW_BALL, "Slow Ball", "Slower ball."],
	[PowerUpScript.Type.FIREBALL, "FireBall", "Every brick it touches explodes."],
	[PowerUpScript.Type.THRU_BRICK, "Thru Brick", "Smashes through every brick, steel too."],
	[PowerUpScript.Type.SET_OFF_EXPLODING, "Set Off Exploding", "Sets off every explosive brick."],
	[PowerUpScript.Type.MULTIPLY_EXPLODING, "Multiply Exploding", "Explosives spread to their neighbours."],
	[PowerUpScript.Type.ZAP_BRICKS, "Zap Bricks", "Steel, hidden and tough bricks turn ordinary."],
	[PowerUpScript.Type.FALLING_BRICKS, "Falling Bricks", "Bricks drop a row at every paddle hit."],
	[PowerUpScript.Type.LEVEL_WARP, "Level Warp", "Skip to the next board."],
	[PowerUpScript.Type.EXTRA_LIFE, "Extra Life", "One more life."],
]

signal start_new_campaign
signal continue_campaign
signal play_arcade
signal play_board(level: int)

var campaign_persistence: CampaignPersistence
var has_save: bool = false

## Rules screen. Lives on the title menu because gameplay reads the rules at
## the moment of each decision, so they must only change between games.
var options_panel: Control
var preset_buttons: Dictionary = {}    # Rules.Preset -> Button
var addon_boxes: Dictionary = {}       # addon key -> CheckBox
var _rules_label: Label
var _preset_label: Label
var guide_panel: Control
var editor
var _board_generator
## Full-window backgrounds: the menu's and its two panels'.
var _backdrops: Array = []

func _ready():
	# Create background
	var bg = ColorRect.new()
	bg.color = Color.BLACK
	add_child(bg)
	_backdrops.append(bg)

	# Copper bars, dot flags and the scroller sit behind everything else.
	add_child(TitleEffectsScript.new())

	# Title
	var title = Label.new()
	title.text = "DX-BALL"
	title.position = Vector2(170, 26)
	title.add_theme_font_size_override("font_size", 72)
	add_child(title)

	var subtitle = Label.new()
	subtitle.text = "Arcade Breakout"
	subtitle.position = Vector2(210, 104)
	subtitle.add_theme_font_size_override("font_size", 28)
	add_child(subtitle)

	_rules_label = Label.new()
	_rules_label.position = Vector2(170, 142)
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
	var y = 172
	var button_width = 300
	var button_height = 40
	var center_x = 170

	# New Campaign Button
	var new_btn = _create_button("New Campaign", center_x, y, button_width, button_height)
	new_btn.pressed.connect(_on_new_campaign_pressed)
	add_child(new_btn)
	y += 48

	# Continue Campaign Button. Shown greyed out with no save, rather than as
	# an empty gap with a stray "(No save file)" label under New Campaign.
	var continue_btn = _create_button("Continue Campaign", center_x, y, button_width, button_height)
	continue_btn.pressed.connect(_on_continue_campaign_pressed)
	continue_btn.disabled = not has_save
	continue_btn.tooltip_text = "" if has_save else "No campaign saved yet"
	add_child(continue_btn)
	y += 48

	# Arcade Mode Button
	var arcade_btn = _create_button("Arcade Mode", center_x, y, button_width, button_height)
	arcade_btn.pressed.connect(_on_arcade_mode_pressed)
	add_child(arcade_btn)
	y += 48

	# The rest in pairs, half width, to leave the bottom to the scroller.
	var half: int = (button_width - 8) / 2
	var pairs := [[["Rules & Addons", open_options], ["Power-ups & Keys", open_guide]],
		[["Board Editor", open_editor], ["Quit", _on_quit_pressed]]]
	if Playfield.web:
		pairs[1] = [["Board Editor", open_editor]]   # a browser tab has no Quit
	for pair in pairs:
		var x: int = center_x
		var w: int = half if pair.size() == 2 else button_width
		for spec in pair:
			var b := _create_button(spec[0], x, y, w, button_height)
			b.add_theme_font_size_override("font_size", 15)
			b.pressed.connect(spec[1])
			add_child(b)
			x += half + 8
		y += 48

	_build_options_panel()
	_build_guide_panel()
	editor = BoardEditorScript.new()
	editor.visible = false
	add_child(editor)
	editor.play_board.connect(func(level): play_board.emit(level))
	_refresh_rules_ui()

	# Laid out on the 640x480 field: centre it in whatever window we have.
	_fit_to_window()
	get_viewport().size_changed.connect(_fit_to_window)

func _fit_to_window():
	Playfield.centre_layer(self, _backdrops)

func set_board_generator(gen) -> void:
	_board_generator = gen
	editor.setup(gen)

func open_editor():
	"""The original opened its editor with Ctrl-F1 at the title screen."""
	if _board_generator == null:
		return
	editor.open()

func editor_open() -> bool:
	return editor != null and editor.visible

func _build_guide_panel():
	guide_panel = Control.new()
	guide_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	guide_panel.visible = false
	add_child(guide_panel)

	var bg = ColorRect.new()
	bg.color = Color(0.03, 0.03, 0.05)
	guide_panel.add_child(bg)
	_backdrops.append(bg)

	var title := _guide_label("POWER-UPS", 26, Color.WHITE, Vector2(0, 6), Vector2(640, 34))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var legend := _guide_label("Blue capsules help  ·  red ones hurt  ·  grey ones are mixed blessings",
		12, Color(0.7, 0.74, 0.82), Vector2(0, 42), Vector2(640, 18))
	legend.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var per_column := ceili(GUIDE.size() / 2.0)
	for i in range(GUIDE.size()):
		var entry: Array = GUIDE[i]
		var col := i / per_column
		var row := i % per_column
		var origin := Vector2(18 + col * 312, 68 + row * 38)

		var capsule := ColorRect.new()
		capsule.color = PowerUpScript.color_for(entry[0])
		capsule.position = origin + Vector2(0, 4)
		capsule.size = PowerUpScript.CAPSULE_SIZE
		guide_panel.add_child(capsule)
		var icon = PowerUpIconScript.new()
		icon.position = PowerUpScript.CAPSULE_SIZE / 2.0
		capsule.add_child(icon)
		icon.setup(entry[0])

		_guide_label(entry[1], 13, Color.WHITE, origin + Vector2(40, -2), Vector2(260, 18))
		var desc := _guide_label(entry[2], 11, Color(0.68, 0.72, 0.80),
			origin + Vector2(40, 15), Vector2(262, 18))
		desc.clip_text = true

	for line in [["Mouse moves the paddle  ·  click or Space serves, lets go and fires", 400],
			["P or Esc pauses  ·  F5 next tune  ·  F6 music on/off  ·  F7 sound on/off", 416]]:
		var keys := _guide_label(line[0], 11, Color(1.0, 0.86, 0.3),
			Vector2(0, line[1]), Vector2(640, 16))
		keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var back := _create_button("Back", 245, 440, 150, 34)
	back.add_theme_font_size_override("font_size", 18)
	back.pressed.connect(close_guide)
	guide_panel.add_child(back)

func _guide_label(text: String, size: int, colour: Color, pos: Vector2, box: Vector2) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.size = box
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	guide_panel.add_child(l)
	return l

func open_guide():
	guide_panel.visible = true

func close_guide():
	guide_panel.visible = false

func _build_options_panel():
	options_panel = Control.new()
	options_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	options_panel.visible = false
	add_child(options_panel)

	var bg = ColorRect.new()
	bg.color = Color(0.03, 0.03, 0.05)
	options_panel.add_child(bg)
	_backdrops.append(bg)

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
	if guide_panel:
		guide_panel.visible = false
	if editor:
		editor.visible = false
	_refresh_rules_ui()

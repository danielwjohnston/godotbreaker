extends CanvasLayer
class_name HUD

## In-game heads-up display.
##
## This is the ONLY HUD. game.tscn previously also declared static Score/Lives
## labels, so two overlapping HUDs rendered at once — the static pair never
## updated and sat on top of the live one.
##
## All coordinates target the 640x480 base viewport declared in project.godot.
## level_label was previously placed at y=680, i.e. entirely offscreen.

const VIEWPORT := Vector2(640, 480)
const MARGIN := 8.0

var score_label: Label
var lives_label: Label
var level_label: Label
var message_label: Label

var message_timer: float = 0.0
var game_ref

func _ready():
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	score_label = _make_label(root, "Score: 0", 14)
	score_label.position = Vector2(MARGIN, MARGIN)
	score_label.size = Vector2(200, 20)

	level_label = _make_label(root, "", 14)
	level_label.position = Vector2(VIEWPORT.x / 2.0 - 100.0, MARGIN)
	level_label.size = Vector2(200, 20)
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	lives_label = _make_label(root, "Lives: 3", 14)
	lives_label.position = Vector2(VIEWPORT.x - 200.0 - MARGIN, MARGIN)
	lives_label.size = Vector2(200, 20)
	lives_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	# Was 26pt dead-centre, which read as another floating word over the
	# playfield. Smaller, and parked just under the HUD line.
	message_label = _make_label(root, "", 15)
	message_label.position = Vector2(VIEWPORT.x / 2.0 - 160.0, 30.0)
	message_label.size = Vector2(320, 40)
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

func _make_label(parent: Control, text: String, font_size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", Color(0.92, 0.94, 1.0))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func connect_to_game(game):
	game_ref = game
	game.score_changed.connect(_on_score_changed)
	game.lives_changed.connect(_on_lives_changed)

func _on_score_changed(new_score: int):
	if score_label:
		score_label.text = "Score: %d" % new_score

func _on_lives_changed(new_lives: int):
	if lives_label:
		lives_label.text = "Lives: %d" % maxi(new_lives, 0)

func set_level_display(text: String):
	if level_label:
		level_label.text = text

func show_message(text: String, duration: float = 2.0, color: Color = Color.WHITE):
	if message_label == null:
		return
	message_label.text = text
	message_label.modulate = color
	message_label.modulate.a = 1.0
	message_timer = duration

func clear_message():
	if message_label:
		message_label.text = ""
	message_timer = 0.0

func _process(delta):
	if message_timer <= 0.0:
		return
	message_timer -= delta
	if message_timer < 0.5 and message_label:
		message_label.modulate.a = clampf(message_timer / 0.5, 0.0, 1.0)
	if message_timer <= 0.0:
		clear_message()

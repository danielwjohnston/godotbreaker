extends CanvasLayer
class_name HUD

var score_label: Label
var lives_label: Label
var board_label: Label
var level_label: Label
var message_label: Label
var message_timer: float = 0.0
var game_ref

func _ready():

	# Create labels
	var container = Control.new()
	container.anchor_right = 1.0
	container.anchor_bottom = 1.0
	add_child(container)

	# Score label (top-left)
	score_label = Label.new()
	score_label.position = Vector2(10, 10)
	score_label.text = "Score: 0"
	container.add_child(score_label)

	# Lives label (top-right)
	lives_label = Label.new()
	lives_label.position = Vector2(550, 10)
	lives_label.text = "Lives: 3"
	container.add_child(lives_label)

	# Board label (center)
	board_label = Label.new()
	board_label.position = Vector2(270, 10)
	board_label.text = "Board 1"
	container.add_child(board_label)

	# Level label (bottom center) - for campaign mode
	level_label = Label.new()
	level_label.position = Vector2(300, 680)
	level_label.text = ""
	level_label.add_theme_font_size_override("font_size", 20)
	container.add_child(level_label)
	# Message label (center screen)
	message_label = Label.new()
	message_label.position = Vector2(320, 300)
	message_label.text = ""
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.add_theme_font_size_override("font_size", 24)
	message_label.modulate = Color.WHITE
	# Center the pivot/anchor
	message_label.anchor_left = 0.5
	message_label.anchor_right = 0.5
	message_label.offset_left = -150
	message_label.offset_right = 150
	container.add_child(message_label)


func connect_to_game(game):
	"""Connect HUD to game signals."""
	game_ref = game
	game.score_changed.connect(_on_score_changed)
	game.lives_changed.connect(_on_lives_changed)

func _on_score_changed(new_score: int):
	"""Update score display."""
	if score_label:
		score_label.text = "Score: %d" % new_score

func _on_lives_changed(new_lives: int):
	"""Update lives display."""
	if lives_label:
		lives_label.text = "Lives: %d" % new_lives

func set_level_display(level_text: String):
	"""Set level display for campaign mode."""
	if level_label:
		level_label.text = level_text


func show_message(text: String, duration: float = 2.0, color: Color = Color.WHITE):
	if message_label:
		message_label.text = text
		message_label.modulate = color
		message_label.modulate.a = 1.0
		message_timer = duration

func _process(delta):
	if message_timer > 0:
		message_timer -= delta
		if message_timer < 0.5:
			message_label.modulate.a = message_timer / 0.5
		if message_timer <= 0:
			message_label.text = ""

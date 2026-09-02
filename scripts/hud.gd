extends CanvasLayer
class_name HUD

var score_label: Label
var lives_label: Label
var board_label: Label
var level_label: Label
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

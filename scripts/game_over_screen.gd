extends CanvasLayer
class_name GameOverScreen

var final_score: int = 0
var game_ref

func _ready():
	# Create background
	var bg = ColorRect.new()
	bg.color = Color.BLACK
	bg.anchor_right = 1.0
	bg.anchor_bottom = 1.0
	add_child(bg)

	# Game Over label
	var title = Label.new()
	title.text = "GAME OVER"
	title.position = Vector2(250, 150)
	title.add_theme_font_size_override("font_size", 64)
	add_child(title)

	# Score label
	var score_label = Label.new()
	score_label.text = "Final Score: %d" % final_score
	score_label.position = Vector2(200, 280)
	score_label.add_theme_font_size_override("font_size", 48)
	add_child(score_label)

	# Restart hint
	var hint = Label.new()
	hint.text = "Press R to Restart or ESC to Quit"
	hint.position = Vector2(150, 400)
	hint.add_theme_font_size_override("font_size", 24)
	add_child(hint)

func show_game_over(score: int):
	final_score = score
	visible = true

extends CanvasLayer
class_name GameOverScreen

## Game-over presentation: final score, initials entry when the run places, and
## the persistent top-10 table.

const PlayfieldCfg = preload("res://scripts/playfield.gd")
## Laid out on the logical field; centre_layer() centres it in the window.
var VIEWPORT: Vector2 = PlayfieldCfg.SIZE
# Preload rather than referencing the class_name: a newly added script's
# class_name is not resolvable until Godot rescans.
const HighScoresScript = preload("res://scripts/high_scores.gd")

var final_score: int = 0
var final_level: int = 1
var high_scores                      # HighScores, injected by Game
var is_entering_name: bool = false   # Game checks this so it does not steal keys

var _title: Label
var _score_label: Label
var _prompt: Label
var _table: Label
var _hint: Label
var _bg: ColorRect
var _initials: String = ""

signal name_submitted(player_name: String, rank: int)

func _ready():
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS

	_bg = ColorRect.new()
	_bg.color = Color(0.03, 0.03, 0.05, 0.94)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)

	_title = _label("GAME OVER", 44, Color(1.0, 0.42, 0.42), 20.0)
	_score_label = _label("", 22, Color(0.95, 0.95, 1.0), 74.0)
	_prompt = _label("", 18, Color(1.0, 0.86, 0.3), 108.0)
	_table = _label("", 14, Color(0.82, 0.86, 0.95), 146.0)
	_hint = _label("R restart" if Playfield.web else "R restart   ·   Q quit", 14, Color(0.6, 0.64, 0.72), 442.0)

	_fit_to_window()
	get_viewport().size_changed.connect(_fit_to_window)

func _fit_to_window():
	PlayfieldCfg.centre_layer(self, [_bg])

func _label(text: String, size: int, colour: Color, y: float) -> Label:
	var l := Label.new()
	l.text = text
	l.position = Vector2(0, y)
	l.size = Vector2(VIEWPORT.x, 40)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l

func show_game_over(score: int, level: int = 1, campaign_complete: bool = false):
	final_score = score
	final_level = level
	visible = true
	_title.text = "CAMPAIGN COMPLETE" if campaign_complete else "GAME OVER"
	_title.add_theme_color_override("font_color",
		Color(0.5, 1.0, 0.6) if campaign_complete else Color(1.0, 0.42, 0.42))
	_score_label.text = "Final Score  %d        Level  %d" % [score, level]

	if high_scores and high_scores.qualifies(score):
		is_entering_name = true
		_initials = ""
		_refresh_entry()
	else:
		is_entering_name = false
		_prompt.text = ""
		_refresh_table()

func _refresh_entry():
	var shown := _initials
	while shown.length() < HighScoresScript.NAME_LENGTH:
		shown += "_"
	var rank: int = high_scores.rank_for(final_score)
	_prompt.text = "NEW HIGH SCORE  (rank %d)     %s" % [rank, " ".join(shown.split())]
	if _prompt.text.find("_") == -1 and _initials.length() < HighScoresScript.NAME_LENGTH:
		pass
	_prompt.text = "NEW HIGH SCORE  (rank %d)     %s     ENTER to confirm" % [rank, shown]
	_refresh_table()

func _refresh_table():
	if high_scores == null:
		_table.text = ""
		return
	var lines := ["-- HIGH SCORES --"]
	var rows: Array = high_scores.top()
	if rows.is_empty():
		lines.append("(none yet)")
	for i in range(rows.size()):
		lines.append("%2d.  %-3s  %7d   Lv %d"
			% [i + 1, rows[i]["name"], rows[i]["score"], rows[i]["level"]])
	_table.text = "\n".join(lines)
	_table.size = Vector2(VIEWPORT.x, 300)

func _input(event: InputEvent):
	if not visible or not is_entering_name:
		return
	if not (event is InputEventKey and event.pressed and not event.echo):
		return

	if event.keycode == KEY_BACKSPACE:
		if _initials.length() > 0:
			_initials = _initials.substr(0, _initials.length() - 1)
			_refresh_entry()
		get_viewport().set_input_as_handled()
		return

	if event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER:
		var rank: int = high_scores.submit(_initials, final_score, final_level)
		is_entering_name = false
		_prompt.text = "Recorded at rank %d" % rank if rank > 0 else ""
		_refresh_table()
		name_submitted.emit(_initials, rank)
		get_viewport().set_input_as_handled()
		return

	if event.keycode >= KEY_A and event.keycode <= KEY_Z:
		if _initials.length() < HighScoresScript.NAME_LENGTH:
			_initials += char(event.keycode)
			_refresh_entry()
		get_viewport().set_input_as_handled()

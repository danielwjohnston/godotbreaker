extends CanvasLayer
class_name DevConsole

## Developer / cheat overlay.
##
## The original shipped cheats of its own (Ctrl-F1 reset paddle, Ctrl-F2 grab,
## Ctrl-F3 shooting, Ctrl-F4 expand) and a level editor on Ctrl-F1 at the title
## screen, so this is in keeping rather than a debug wart. Those four codes are
## supported verbatim; the panel adds every other effect so each one can be
## triggered on demand instead of waited for.

const PowerUpScript = preload("res://scripts/powerup.gd")
const PlayfieldCfg = preload("res://scripts/playfield.gd")
var VIEWPORT: Vector2 = PlayfieldCfg.SIZE

var game
var is_open: bool = false
var selected: int = 0

var _panel: ColorRect
var _title: Label
var _list: Label
var _status: Label
var _toast: Label
var _toast_timer: float = 0.0

func _ready():
	VIEWPORT = get_viewport().get_visible_rect().size
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false

	_panel = ColorRect.new()
	_panel.color = Color(0.04, 0.05, 0.08, 0.92)
	_panel.position = Vector2(40, 30)
	_panel.size = Vector2(560, 420)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)

	_title = _mk("DEV / CHEAT  —  ` to close", 16, Color(1.0, 0.85, 0.3), 40)
	_list = _mk("", 12, Color(0.86, 0.90, 0.98), 74)
	_list.size = Vector2(560, 300)
	_status = _mk("", 12, Color(0.55, 0.85, 1.0), 396)

	# The toast lives outside the panel so cheats fired with the panel closed
	# still report what they did.
	_toast = Label.new()
	_toast.position = Vector2(0, 60)
	_toast.size = Vector2(VIEWPORT.x, 24)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_font_size_override("font_size", 15)
	_toast.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast)

func _mk(text: String, size: int, colour: Color, y: float) -> Label:
	var l := Label.new()
	l.text = text
	l.position = Vector2(56, y)
	l.size = Vector2(540, 24)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l

func setup(g):
	game = g

func _types() -> Array:
	return game.DROPPABLE_POWERUPS if game else []

func toggle():
	is_open = not is_open
	visible = is_open
	_panel.visible = is_open
	_title.visible = is_open
	_list.visible = is_open
	_status.visible = is_open
	if is_open:
		_refresh()

func _refresh():
	if game == null:
		return
	var types := _types()
	var lines: Array = []
	var available: Array = game.droppable_now()
	for i in range(types.size()):
		var t: int = types[i]
		var mark := ">" if i == selected else " "
		# Show which capsules the game would actually offer right now.
		var offered := "  " if available.has(t) else " ·"
		lines.append("%s %-6s%s   %s" % [mark, PowerUpScript.label_for(t), offered,
			_kind_name(PowerUpScript.kind_for(t))])
	_list.text = "\n".join(lines)
	_status.text = ("[ ] select   ENTER fire   ·=not offered on this board\n"
		+ "N next level   L +life   I invincible:%s   K clear board\n"
		+ "1 reset paddle   2 grab   3 guns   4 expand   (Ctrl-F1..F4 also, if free)") \
		% ("ON" if game.dev_invincible else "off")

func _kind_name(k: int) -> String:
	match k:
		PowerUpScript.Kind.GOOD: return "good"
		PowerUpScript.Kind.BAD: return "bad"
	return "mixed"

func toast(msg: String):
	_toast.text = msg
	_toast.modulate.a = 1.0
	_toast_timer = 1.6

func _process(delta: float):
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer < 0.5:
			_toast.modulate.a = clampf(_toast_timer / 0.5, 0.0, 1.0)
		if _toast_timer <= 0.0:
			_toast.text = ""

func handle_key(event: InputEventKey) -> bool:
	"""Returns true if the key was consumed."""
	if game == null:
		return false

	# The original's four cheat codes. NOTE: on macOS all four of these are
	# system shortcuts (Ctrl-F1 keyboard access, Ctrl-F2 menu bar, Ctrl-F3 Dock,
	# Ctrl-F4 window cycling) and are swallowed before the game sees them, and
	# F-keys need `fn` held unless the user has enabled standard function keys.
	# They are kept for authenticity; 1-4 below are the ones that actually work.
	if event.ctrl_pressed:
		match event.keycode:
			KEY_F1:
				game.paddle.paddle_width = game.paddle.DEFAULT_WIDTH
				toast("CHEAT: paddle reset"); return true
			KEY_F2:
				game.powerup_manager.activate_powerup(PowerUpScript.Type.GRAB_PADDLE)
				toast("CHEAT: grab paddle"); return true
			KEY_F3:
				game.powerup_manager.activate_powerup(PowerUpScript.Type.SHOOTING_PADDLE)
				toast("CHEAT: shooting paddle"); return true
			KEY_F4:
				game.powerup_manager.activate_powerup(PowerUpScript.Type.EXPAND_PADDLE)
				toast("CHEAT: expand paddle"); return true

	if event.keycode == KEY_QUOTELEFT:
		toggle(); return true

	# Mac-safe equivalents of the four classic cheats. No modifier, no F-keys,
	# no collision with system shortcuts.
	match event.keycode:
		KEY_1:
			game.paddle.paddle_width = game.paddle.DEFAULT_WIDTH
			toast("CHEAT: paddle reset"); return true
		KEY_2:
			game.powerup_manager.activate_powerup(PowerUpScript.Type.GRAB_PADDLE)
			toast("CHEAT: grab paddle"); return true
		KEY_3:
			game.powerup_manager.activate_powerup(PowerUpScript.Type.SHOOTING_PADDLE)
			toast("CHEAT: shooting paddle"); return true
		KEY_4:
			game.powerup_manager.activate_powerup(PowerUpScript.Type.EXPAND_PADDLE)
			toast("CHEAT: expand paddle"); return true

	if not is_open:
		return false

	var types := _types()
	match event.keycode:
		KEY_BRACKETLEFT:
			selected = (selected - 1 + types.size()) % types.size()
			_refresh(); return true
		KEY_BRACKETRIGHT:
			selected = (selected + 1) % types.size()
			_refresh(); return true
		KEY_ENTER, KEY_KP_ENTER:
			var t: int = types[selected]
			game.powerup_manager.activate_powerup(t)
			toast("fired: %s" % PowerUpScript.label_for(t))
			_refresh(); return true
		KEY_N:
			game.dev_next_level(); toast("next level"); _refresh(); return true
		KEY_L:
			game.grant_extra_life(); toast("+1 life"); return true
		KEY_I:
			game.dev_invincible = not game.dev_invincible
			toast("invincible %s" % ("ON" if game.dev_invincible else "off"))
			_refresh(); return true
		KEY_K:
			game.dev_clear_board(); toast("board cleared"); _refresh(); return true
	return false

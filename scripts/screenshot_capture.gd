extends Node

## Captures the real rendered viewport to PNG so gameplay can be visually
## verified without any screen-recording permission.

const GameScene = preload("res://scenes/game.tscn")
const OUT_DIR := "/tmp/dxshots"

var game: Node
var _frame := 0

func _ready():
	game = GameScene.instantiate()
	add_child(game)
	await get_tree().process_frame
	await get_tree().physics_frame

	await _shoot("01_title_menu")
	game.main_menu.open_options()
	await _shoot("01b_rules_screen")
	game.main_menu.close_options()
	game.main_menu.open_guide()
	await _shoot("01c_powerup_guide")
	game.main_menu.close_guide()
	game.main_menu.open_editor()
	game.main_menu.editor.select_board(33)
	await _shoot("01d_board_editor")
	game.main_menu.editor.close()

	# Dismiss the title menu into play.
	game._on_menu_arcade()
	await get_tree().physics_frame
	await _shoot("02_board_start")

	game.launch_ball()
	await _play(240)
	await _shoot("03_rally")

	await _play(420)
	await _shoot("04_mid_board")

	# Show a spread of capsule types plus split ball and the shooting paddle.
	var PU = load("res://scripts/powerup.gd")
	game.powerup_manager.activate_powerup(PU.Type.SPLIT_BALL)
	game.powerup_manager.activate_powerup(PU.Type.SHOOTING_PADDLE)
	game.powerup_manager.activate_powerup(PU.Type.EXPAND_PADDLE)
	var showcase = [PU.Type.FIREBALL, PU.Type.GRAB_PADDLE, PU.Type.KILL_PADDLE,
		PU.Type.ZAP_BRICKS, PU.Type.EXTRA_LIFE, PU.Type.LEVEL_WARP]
	var x := 90.0
	for t in showcase:
		var cap = PU.new()
		cap.position = Vector2(x, 250.0)
		game.playfield.add_child(cap)
		cap.setup(t)
		x += 78.0
	await _play(60)
	await _shoot("05_powerups_showcase")

	print("captured to %s" % OUT_DIR)
	get_tree().quit(0)

func _play(n: int):
	for i in range(n):
		_frame += 1
		if game.ball.is_active:
			game.paddle.target_x = game.ball.position.x + 16.0 * sin(_frame * 0.07)
		await get_tree().physics_frame

func _ensure_out_dir():
	# /tmp is periodically cleaned, so create the directory rather than assuming.
	DirAccess.make_dir_recursive_absolute(OUT_DIR)

func _shoot(name: String):
	_ensure_out_dir()
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := "%s/%s.png" % [OUT_DIR, name]
	var err := img.save_png(path)
	print("  %s -> %s" % ["ok " if err == OK else "ERR", path])

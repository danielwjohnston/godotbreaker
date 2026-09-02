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

	await _shoot("01_board_start")

	game.launch_ball()
	await _play(240)
	await _shoot("02_rally")

	await _play(420)
	await _shoot("03_mid_board")

	# Force a power-up drop and a multiball so both are visible.
	game.powerup_manager.activate_powerup(load("res://scripts/powerup.gd").Type.MULTIBALL)
	game._drop_powerup(Vector2(300, 220))
	game._drop_powerup(Vector2(380, 180))
	await _play(70)
	await _shoot("04_multiball_and_powerups")

	print("captured to %s" % OUT_DIR)
	get_tree().quit(0)

func _play(n: int):
	for i in range(n):
		_frame += 1
		if game.ball.is_active:
			game.paddle.target_x = game.ball.position.x + 16.0 * sin(_frame * 0.07)
		await get_tree().physics_frame

func _shoot(name: String):
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := "%s/%s.png" % [OUT_DIR, name]
	var err := img.save_png(path)
	print("  %s -> %s" % ["ok " if err == OK else "ERR", path])

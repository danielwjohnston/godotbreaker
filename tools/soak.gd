extends SceneTree
## Soak test: play for a long stretch of game time and watch for anything that
## piles up. A paddle that follows the ball plays the campaign; every 30 s of
## game time it prints object, node, orphan and memory counts, so a leak shows
## as a column that keeps rising.
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/soak.gd -- 40
##   godot --headless --fixed-fps 60 --path . --script res://tools/soak.gd -- 60 lose
##
## The number is minutes of game time; --fixed-fps runs them as fast as the
## machine can. `lose` leaves the paddle still, so games end quickly and the
## scene is reloaded hundreds of times.
##
## It plays the real campaign and saves progress and high scores to user://,
## the same files the game itself uses.

var minutes := 20.0
var lose := false
var t := 0.0
var next_report := 0.0
var games := 1
var boards := 0
var aim := 0.0
var last_level := -1
var rng := RandomNumberGenerator.new()

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		minutes = float(args[0])
	lose = args.has("lose")
	rng.seed = 7
	var scene = load("res://scenes/game.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	print("soak: %.0f game minutes%s" % [minutes, " (losing on purpose)" if lose else ""])

func _physics_process(delta: float) -> bool:
	t += delta
	var game = current_scene
	if game == null or not game.is_node_ready():
		return false
	if game.awaiting_menu:
		game.main_menu.start_new_campaign.emit()
		return false
	if game.is_game_over:
		games += 1
		reload_current_scene()
		return false
	if game.current_level != last_level:
		if last_level != -1:
			boards += 1
		last_level = game.current_level
	# Follow the lowest ball in play, off-centre by a varying amount so the
	# returns are not all the same angle.
	var target = null
	for b in get_nodes_in_group("ball"):
		if b.is_active and (target == null or b.global_position.y > target.global_position.y):
			target = b
	if target != null and not lose:
		game.paddle.target_x = target.global_position.x + aim
		if target.global_position.y < 300.0:
			aim = rng.randf_range(-25.0, 25.0)
	if game.ball.is_parked and not game.is_board_complete_flag:
		game.launch_ball()
	if t >= next_report:
		next_report += 30.0
		_report(game)
	return t >= minutes * 60.0

func _report(game):
	var am = game.audio_manager
	print("t=%5.0fs game=%d level=%2d boards=%3d score=%7d | objects=%6d nodes=%5d orphans=%4d static=%6.1fMB | audio players=%d" % [
		t, games, game.current_level, boards, game.score,
		Performance.get_monitor(Performance.OBJECT_COUNT),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		am.get_child_count() if am else -1])

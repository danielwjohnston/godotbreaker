extends SceneTree
## Soak test: play for a long stretch of game time and watch for anything that
## piles up. A paddle that follows the ball plays the campaign; every 30 s of
## game time it prints object, node, orphan and memory counts, so a leak shows
## as a column that keeps rising.
##
##   godot --headless --fixed-fps 60 --path . --script res://tools/soak.gd -- 40
##   godot --headless --fixed-fps 60 --path . --script res://tools/soak.gd -- 60 lose
##   godot --headless --fixed-fps 60 --path . --script res://tools/soak.gd -- 40 all_new
##
## The number is minutes of game time; --fixed-fps runs them as fast as the
## machine can. `lose` leaves the paddle still, so games end quickly and the
## scene is reloaded hundreds of times. `classic`, `combo` or `all_new` picks
## the rules (default: whatever the saved settings say). `from=36` starts every
## game on board 36, as the board editor's Play does, to reach the late boards
## and the campaign's end. Every error the engine logs is counted, and the
## distinct ones are listed at the end.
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
var _falling := false
var last_level := -1
var highest := 0
var rng := RandomNumberGenerator.new()
var preset := -1
var from_board := 1
var errors := EngineErrors.new()

class EngineErrors extends Logger:
	var count := 0
	var distinct := {}
	var _lock := Mutex.new()
	func _log_error(function: String, _file: String, _line: int, code: String,
			rationale: String, _editor_notify: bool, _error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		_lock.lock()
		count += 1
		var key := "%s: %s" % [function, rationale if rationale != "" else code]
		distinct[key] = distinct.get(key, 0) + 1
		_lock.unlock()
	func _log_message(_message: String, _error: bool) -> void:
		pass

func _initialize():
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		minutes = float(args[0])
	lose = args.has("lose")
	for name in ["classic", "combo", "all_new"]:
		if args.has(name):
			preset = ["classic", "combo", "all_new"].find(name)
	for a in args:
		if a.begins_with("from="):
			from_board = int(a.trim_prefix("from="))
	OS.add_logger(errors)
	rng.seed = 7
	var scene = load("res://scenes/game.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	print("soak: %.0f game minutes%s%s%s" % [minutes, " (losing on purpose)" if lose else "",
		(", rules " + ["Classic", "Combo", "All New"][preset]) if preset >= 0 else "",
		(", from board %d" % from_board) if from_board > 1 else ""])

func _physics_process(delta: float) -> bool:
	t += delta
	var game = current_scene
	if game == null or not game.is_node_ready():
		return false
	if game.awaiting_menu:
		# The game loads the saved rules at start-up; a new game re-reads them.
		if preset >= 0:
			# Loaded by path: global class names are not known yet when a
			# --script is parsed.
			var rules = load("res://scripts/rules.gd")
			rules.apply_preset([rules.Preset.CLASSIC, rules.Preset.COMBO, rules.Preset.ALL_NEW][preset])
		# Headless runs are seeded for the suite; give every soak game its own
		# capsules and fuses, drawn from this run's seed.
		game.rng.seed = rng.randi()
		if from_board > 1:
			game.main_menu.play_board.emit(from_board)
		else:
			game.main_menu.start_new_campaign.emit()
		return false
	if game.is_game_over:
		if game.current_level > highest:
			highest = game.current_level
		if not lose:
			print("game %d over on board %d, score %d%s" % [games, game.current_level, game.score,
				" (campaign complete)" if game.current_level >= game.board_generator.board_count() and game.lives > 0 else ""])
		games += 1
		reload_current_scene()
		return false
	if game.current_level != last_level:
		if last_level != -1 and game.current_level > last_level:
			boards += 1
		last_level = game.current_level
	# Follow the lowest ball in play, off-centre by an amount picked afresh for
	# every catch, so the returns are not all the same angle. (Re-aiming only
	# when the ball rose past mid-field kept one shot forever on a board whose
	# steel floor turned the ball back below that line.)
	var target = null
	for b in get_nodes_in_group("ball"):
		if b.is_active and (target == null or b.global_position.y > target.global_position.y):
			target = b
	if target != null and not lose:
		var falling: bool = target.velocity.y > 0.0
		if falling and not _falling:
			aim = rng.randf_range(-25.0, 25.0)
		_falling = falling
		game.paddle.target_x = target.global_position.x + aim
	if game.ball.is_parked and not game.is_board_complete_flag:
		game.launch_ball()
	if t >= next_report:
		next_report += 30.0
		_report(game)
	if t >= minutes * 60.0:
		OS.remove_logger(errors)
		highest = maxi(highest, current_scene.current_level)
		print("soak done: %d games, %d boards cleared, furthest board %d, %d engine errors" % [
			games, boards, highest, errors.count])
		for k in errors.distinct:
			print("  %5d x %s" % [errors.distinct[k], k])
		return true
	return false

func _report(game):
	var am = game.audio_manager
	print("t=%5.0fs game=%d level=%2d boards=%3d score=%7d | objects=%6d nodes=%5d orphans=%4d static=%6.1fMB | audio players=%d errors=%d" % [
		t, games, game.current_level, boards, game.score,
		Performance.get_monitor(Performance.OBJECT_COUNT),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT),
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		am.get_child_count() if am else -1, errors.count])

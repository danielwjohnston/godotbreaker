extends Node

## Assertive headless gameplay harness.
##
## WHY THIS EXISTS
## The previous "QA test" (scripts/qa_test.gd) instantiated the scene, looped 60
## times and printed "QA Test: 60 frames simulated successfully." unconditionally.
## It had no assertions and no failing exit code, so it reported success while
## the project did not even compile. That false signal is what produced a
## "Stage 12, ready to export" status for a broken game.
##
## This harness instead runs the REAL main loop (so the physics server actually
## steps and move_and_collide resolves), drives the paddle with an autopilot to
## sustain a rally, asserts observable invariants from docs/INVARIANTS.md, and
## exits non-zero on any failure.

const GameScene = preload("res://scenes/game.tscn")

var game: Node
var failures: Array[String] = []
var checks: int = 0

# Continuously-sampled invariant violations
var seen_nan := false
var seen_out_of_bounds := ""
var seen_speed_violation := ""
var seen_horizontal_stall := ""
var max_observed_speed := 0.0

func _ready():
	game = GameScene.instantiate()
	add_child(game)
	await get_tree().process_frame
	await get_tree().physics_frame

	print("\n=== DX-BALL GAMEPLAY VERIFICATION ===\n")

	_test_scene_structure()
	_test_visuals_render()
	_test_board_populated()
	await _test_serve_from_paddle()
	await _test_rally_destroys_bricks()
	_test_continuous_invariants()
	await _test_life_loss_is_single()
	_test_paddle_resize_affects_collision()
	await _test_powerup_is_collectable()
	await _test_multiball_spawns_real_balls()
	await _test_explosive_chain()
	await _test_board_clear_advances_level()

	_report()

func _check(name: String, condition: bool, detail: String = ""):
	checks += 1
	if condition:
		print("  PASS  %s%s" % [name, ("  (%s)" % detail) if detail else ""])
	else:
		print("  FAIL  %s%s" % [name, ("  (%s)" % detail) if detail else ""])
		failures.append("%s%s" % [name, ("  (%s)" % detail) if detail else ""])

# ------------------------------------------------------------------ structure

func _test_scene_structure():
	print("[structure]")
	var playfield = game.get_node_or_null("Playfield")
	_check("playfield exists", playfield != null)

	var walls := 0
	var walls_node = playfield.get_node_or_null("Walls") if playfield else null
	if walls_node:
		for c in walls_node.get_children():
			if c is StaticBody2D:
				walls += 1
	_check("wall bodies present", walls >= 3,
		"found %d (ball bounces must resolve via move_and_collide, not clamping)" % walls)

	# Regression: a second static HUD used to overlay the live one.
	var stray_hud := 0
	for c in game.get_children():
		if c is CanvasLayer:
			stray_hud += 1
	_check("no duplicate HUD layers", stray_hud == 2,
		"found %d CanvasLayers; expected exactly HUD + GameOverScreen" % stray_hud)

func _has_drawable_child(n: Node) -> bool:
	# Recursive: a drawable nested under a wrapper node still renders, so a
	# direct-children-only check produced a false failure when the ball's disc
	# was moved under a spin pivot.
	for c in n.get_children():
		if c is ColorRect or c is Sprite2D or c is Polygon2D or c is Label:
			return true
		if _has_drawable_child(c):
			return true
	return false

func _test_visuals_render():
	print("[visuals]  (a CollisionShape2D does not render; every entity needs a drawable)")
	_check("ball has a drawable", _has_drawable_child(game.ball))
	var ball_disc: Polygon2D = null
	for c in game.ball.find_children("*", "Polygon2D", true, false):
		if ball_disc == null or c.polygon.size() > ball_disc.polygon.size():
			ball_disc = c
	_check("ball renders as a disc, not a square",
		ball_disc != null and ball_disc.polygon.size() >= 12,
		"%d polygon points" % (ball_disc.polygon.size() if ball_disc else 0))
	_check("paddle has a drawable", _has_drawable_child(game.paddle))

	var bricks := _live_bricks()
	var invisible := 0
	for b in bricks:
		if not _has_drawable_child(b):
			invisible += 1
	_check("every brick has a drawable", invisible == 0,
		"%d of %d bricks would be invisible" % [invisible, bricks.size()])

func _live_bricks() -> Array:
	var out := []
	for c in game.bricks_container.get_children():
		if c is Brick and not c.is_destroyed:
			out.append(c)
	return out

func _test_board_populated():
	print("[board]")
	var bricks := _live_bricks()
	_check("board spawned bricks", bricks.size() > 0, "%d bricks" % bricks.size())
	_check("bricks_remaining matches destructible count",
		game.bricks_remaining > 0 and game.bricks_remaining <= bricks.size(),
		"remaining=%d spawned=%d" % [game.bricks_remaining, bricks.size()])

	var in_bounds := true
	for b in bricks:
		if b.position.x < 0 or b.position.x > 640 or b.position.y < 0 or b.position.y > 480:
			in_bounds = false
	_check("all bricks inside the 640x480 playfield", in_bounds)

# ---------------------------------------------------------------------- serve

func _click_left(at_x: float):
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(at_x, 400.0)
	Input.parse_input_event(click)

func _test_serve_from_paddle():
	print("[serve]")
	game.reset_ball()
	await get_tree().physics_frame
	_check("ball starts parked", game.ball.is_parked)

	# A parked ball must ride the paddle, so it always serves from wherever the
	# player has positioned it.
	game.paddle.target_x = 180.0
	await _run_frames(5)
	_check("parked ball tracks the paddle",
		absf(game.ball.position.x - game.paddle.position.x) < 2.0,
		"ball.x=%.1f paddle.x=%.1f" % [game.ball.position.x, game.paddle.position.x])
	_check("parked ball sits on the paddle surface",
		game.ball.position.y < game.paddle.position.y \
			and absf(game.ball.position.y - game.paddle.position.y) < 20.0,
		"ball.y=%.1f paddle.y=%.1f" % [game.ball.position.y, game.paddle.position.y])

	# An intentional click launches, exactly like SPACE.
	_click_left(game.paddle.position.x)
	await _run_frames(3)
	_check("left click launches the ball",
		game.ball.is_active and not game.ball.is_parked,
		"is_active=%s is_parked=%s" % [game.ball.is_active, game.ball.is_parked])

	# NOTE ON COVERAGE: the OS mouse -> viewport mapping is NOT asserted here.
	# Synthesised events do not move a real cursor, so get_global_mouse_position()
	# reads (0,0) headlessly and any assertion would measure the harness. That
	# mapping is verified live in the windowed build: an on-screen readout showed
	# mouse=528 / paddle=529 at 1280x960 over a 640x480 viewport.
	game.paddle.target_x = 420.0
	for i in range(4):
		await get_tree().physics_frame
	_check("target_x drives the paddle",
		absf(game.paddle.position.x - 420.0) < 2.0,
		"paddle.x=%.1f expected 420" % game.paddle.position.x)

	game.paddle.target_x = 9999.0
	for i in range(3):
		await get_tree().physics_frame
	_check("paddle clamps to the right edge",
		absf(game.paddle.position.x - game.paddle.max_x()) < 0.5,
		"paddle.x=%.1f max_x=%.1f" % [game.paddle.position.x, game.paddle.max_x()])

	game.paddle.target_x = -9999.0
	for i in range(3):
		await get_tree().physics_frame
	_check("paddle clamps to the left edge",
		absf(game.paddle.position.x - game.paddle.min_x()) < 0.5,
		"paddle.x=%.1f min_x=%.1f" % [game.paddle.position.x, game.paddle.min_x()])

# ----------------------------------------------------------------- live rally

func _sample_invariants():
	var b = game.ball
	if not b.is_active:
		return
	if is_nan(b.position.x) or is_nan(b.position.y) or is_nan(b.velocity.x) or is_nan(b.velocity.y):
		seen_nan = true
		return
	if b.position.x < -2.0 or b.position.x > 642.0 or b.position.y < -2.0:
		if seen_out_of_bounds == "":
			seen_out_of_bounds = "pos=(%.1f, %.1f)" % [b.position.x, b.position.y]
	var s: float = b.velocity.length()
	max_observed_speed = maxf(max_observed_speed, s)
	# Allow generous slack; we are catching order-of-magnitude errors
	# (the deleted ExtraBall moved at 200 px/FRAME = 12000 px/s).
	if s > b.max_speed * 1.6 and seen_speed_violation == "":
		seen_speed_violation = "%.0f px/s vs max %.0f" % [s, b.max_speed]
	if s > 1.0:
		var vertical_ratio: float = absf(b.velocity.y) / s
		if vertical_ratio < b.min_vertical_component * 0.85 and seen_horizontal_stall == "":
			seen_horizontal_stall = "vertical ratio %.3f < %.3f" % [vertical_ratio, b.min_vertical_component]

var _frame := 0

func _autopilot():
	# Track the ball, but deliberately imperfectly. Perfect tracking hits the
	# paddle dead-centre every time, producing a purely vertical rally that
	# drills a single column -- which made this test far weaker than it looked.
	_frame += 1
	if game.ball.is_active:
		game.paddle.target_x = game.ball.position.x + 16.0 * sin(_frame * 0.07)

func _run_frames(n: int):
	for i in range(n):
		_autopilot()
		_sample_invariants()
		await get_tree().physics_frame

func _test_rally_destroys_bricks():
	print("[rally]  (this is the check that catches non-colliding bricks)")
	var before: int = game.bricks_remaining
	game.launch_ball()
	_check("ball became active on launch", game.ball.is_active)
	_check("ball has non-zero velocity", game.ball.velocity.length() > 1.0,
		"%.1f px/s" % game.ball.velocity.length())

	await _run_frames(1800)

	var after: int = game.bricks_remaining
	# Demand real progress, not a single lucky hit.
	_check("sustained rally clears a meaningful share of the board",
		before - after >= 12,
		"destroyed %d of %d over 1800 physics frames (30s)" % [before - after, before])
	_check("score increased", game.score > 0, "score=%d" % game.score)

func _test_continuous_invariants():
	print("[invariants]")
	_check("no NaN in ball state", not seen_nan)
	_check("ball never left the playfield", seen_out_of_bounds == "", seen_out_of_bounds)
	_check("ball speed stayed sane", seen_speed_violation == "",
		seen_speed_violation if seen_speed_violation else "peak %.0f px/s" % max_observed_speed)
	_check("ball never stalled near-horizontal", seen_horizontal_stall == "", seen_horizontal_stall)

# ------------------------------------------------------------------ life loss

func _test_life_loss_is_single():
	print("[lives]")
	game.powerup_manager.clear_all()
	var lives_before: int = game.lives
	# Force the primary ball out of play.
	game.ball.is_active = true
	game.ball.position = Vector2(320, game.ball.loss_threshold + 5.0)
	game.ball.velocity = Vector2(0, 200)
	await _run_frames(6)
	_check("exactly one life lost per loss event", game.lives == lives_before - 1,
		"%d -> %d" % [lives_before, game.lives])
	# Let the respawn timer elapse.
	await _run_frames(60)
	_check("ball respawned after loss", not game.is_game_over and game.ball != null)

# --------------------------------------------------------------- powerup wiring

func _test_paddle_resize_affects_collision():
	print("[paddle]")
	var shape_node := game.paddle.get_node_or_null("CollisionShape2D") as CollisionShape2D
	_check("paddle has a collision shape", shape_node != null and shape_node.shape != null)
	if shape_node == null or shape_node.shape == null:
		return
	var original: float = (shape_node.shape as RectangleShape2D).size.x
	game.paddle.paddle_width = 100.0
	var widened: float = (shape_node.shape as RectangleShape2D).size.x
	_check("changing paddle_width resizes the collision shape", widened > original,
		"%.0f -> %.0f" % [original, widened])
	_check("paddle travel bounds follow width", game.paddle.max_x() < 640.0 - 1.0)
	game.paddle.paddle_width = game.paddle.DEFAULT_WIDTH

func _test_powerup_is_collectable():
	print("[powerups]")
	var PowerUpScript = load("res://scripts/powerup.gd")
	var p = PowerUpScript.new()
	game.playfield.add_child(p)
	await get_tree().process_frame
	var has_shape := false
	for c in p.get_children():
		if c is CollisionShape2D and c.shape != null:
			has_shape = true
	_check("powerup has a collision shape (else uncatchable)", has_shape)
	_check("powerup has a drawable (else invisible)", _has_drawable_child(p))
	p.queue_free()

func _test_multiball_spawns_real_balls():
	print("[multiball]")
	game.ball.is_active = true
	game.ball.velocity = Vector2(0, -210)
	var before: int = game.powerup_manager.active_ball_count()
	game.powerup_manager.activate_powerup(load("res://scripts/powerup.gd").Type.MULTIBALL)
	await _run_frames(3)
	var after: int = game.powerup_manager.active_ball_count()
	_check("multiball adds balls in play", after > before, "%d -> %d" % [before, after])

	var all_real := true
	for b in game.powerup_manager.extra_balls:
		if not (b is Ball):
			all_real = false
	_check("extra balls are real Ball instances", all_real)

	var fast := ""
	for b in game.powerup_manager.extra_balls:
		if b.velocity.length() > b.max_speed * 1.6:
			fast = "%.0f px/s" % b.velocity.length()
	_check("extra balls move at sane speed", fast == "", fast)

# ------------------------------------------------------- explosions & levels

func _test_explosive_chain():
	print("[explosions]  (D-018)")
	# Build an isolated cluster: one explosive flanked by two standards, far
	# from the live board so the real ball cannot interfere.
	var BrickCls = load("res://scripts/brick.gd")
	var origin := Vector2(80, 420)
	var made := []
	for i in range(3):
		var b = BrickCls.new()
		b.position = origin + Vector2(i * 40.0, 0)
		game.bricks_container.add_child(b)
		b.setup("explosive" if i == 1 else "standard", 1, 10, Color.RED)
		b.destroyed.connect(game._on_brick_destroyed)
		made.append(b)
	game.bricks_remaining += 3
	await get_tree().physics_frame

	# Destroying the middle explosive should take its neighbours with it.
	made[1].take_damage(1)
	await _run_frames(4)

	var survivors := 0
	for b in made:
		if is_instance_valid(b) and not b.is_destroyed:
			survivors += 1
	_check("explosive brick damages its neighbours", survivors == 0,
		"%d of 3 cluster bricks survived the blast" % survivors)

func _test_board_clear_advances_level():
	print("[board clear]  (D-017)")
	var level_before: int = game.current_level
	var score_before: int = game.score

	# Clear whatever is left of the live board.
	var guard := 0
	while game.bricks_remaining > 0 and guard < 400:
		guard += 1
		var live := _live_bricks()
		if live.is_empty():
			break
		for b in live:
			if is_instance_valid(b) and not b.is_destroyed and not b.is_indestructible():
				b.take_damage(1)
		await get_tree().physics_frame

	_check("board reports itself complete", game.is_board_complete_flag,
		"bricks_remaining=%d" % game.bricks_remaining)
	_check("board-clear bonus awarded once",
		game.score >= score_before + game.BOARD_CLEAR_BONUS,
		"score %d -> %d (bonus %d)" % [score_before, game.score, game.BOARD_CLEAR_BONUS])

	# Wait out BOARD_TRANSITION_DELAY plus margin.
	await _run_frames(180)

	_check("level advanced", game.current_level == level_before + 1,
		"level %d -> %d" % [level_before, game.current_level])
	_check("next board was built", _live_bricks().size() > 0,
		"%d bricks on the new board" % _live_bricks().size())
	_check("board-complete flag cleared for the new board",
		not game.is_board_complete_flag)
	_check("ball re-parked ready to launch", not game.ball.is_active)

# -------------------------------------------------------------------- report

func _report():
	print("\n=== SUMMARY ===")
	print("checks: %d   failures: %d" % [checks, failures.size()])
	if failures.is_empty():
		print("RESULT: PASS\n")
		get_tree().quit(0)
	else:
		print("\nFailed checks:")
		for f in failures:
			print("  - %s" % f)
		print("\nRESULT: FAIL\n")
		get_tree().quit(1)

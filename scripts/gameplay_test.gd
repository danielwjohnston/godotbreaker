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
	await _test_rally_destroys_bricks()
	_test_continuous_invariants()
	await _test_life_loss_is_single()
	_test_paddle_resize_affects_collision()
	await _test_powerup_is_collectable()
	await _test_multiball_spawns_real_balls()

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
	for c in n.get_children():
		if c is ColorRect or c is Sprite2D or c is Polygon2D or c is Label:
			return true
	return false

func _test_visuals_render():
	print("[visuals]  (a CollisionShape2D does not render; every entity needs a drawable)")
	_check("ball has a drawable", _has_drawable_child(game.ball))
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

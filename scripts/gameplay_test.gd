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

## D-047: the suite used to read AND destroy the player's real saved data under
## user://, which made it both non-hermetic (a prior play session changed the
## result) and destructive. Saves are stashed before the run and restored after.
const USER_SAVES := ["user://dx_ball_scores.json", "user://dx_ball_campaign.save"]
var _stashed: Dictionary = {}

var game: Node
var failures: Array[String] = []
var checks: int = 0

# Continuously-sampled invariant violations
var seen_nan := false
var seen_out_of_bounds := ""
var seen_speed_violation := ""
var seen_horizontal_stall := ""
var max_observed_speed := 0.0


func _stash_user_saves():
	for p in USER_SAVES:
		if FileAccess.file_exists(p):
			var f := FileAccess.open(p, FileAccess.READ)
			_stashed[p] = f.get_as_text() if f else null
			f = null
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
		else:
			_stashed[p] = null

func _restore_user_saves():
	for p in USER_SAVES:
		var v = _stashed.get(p)
		if v == null:
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
		else:
			var f := FileAccess.open(p, FileAccess.WRITE)
			if f:
				f.store_string(v)

func _ready():
	# Isolate from real player data BEFORE the game (and its loaders) start.
	_stash_user_saves()
	game = GameScene.instantiate()
	add_child(game)
	await get_tree().process_frame
	await get_tree().physics_frame

	print("\n=== DX-BALL GAMEPLAY VERIFICATION ===\n")

	await _test_title_menu()
	_test_scene_structure()
	_test_visuals_render()
	_test_board_populated()
	await _test_full_board_set()
	await _test_serve_from_paddle()
	await _test_rally_destroys_bricks()
	_test_continuous_invariants()
	await _test_life_loss_is_single()
	_test_paddle_resize_affects_collision()
	await _test_powerup_is_collectable()
	await _test_multiball_spawns_real_balls()
	_test_powerup_catalogue()
	await _test_timed_powerup_effects()
	await _test_board_powerups()
	await _test_pierce_modes()
	await _test_every_powerup_has_an_effect()
	await _test_paddle_english()
	await _test_scoring_rules()
	await _test_antistall_lightning()
	await _test_multiball_life_rule()
	await _test_grab_aiming()
	await _test_campaign_persistence()
	await _test_zap_respects_indestructible()
	await _test_grabbed_extra_ball()
	await _test_explosive_chain()
	await _test_board_clear_advances_level()
	await _test_level_warp()
	await _test_golden_paddle_angles()
	await _test_frame_rate_independence()
	await _test_high_scores()

	_report()

func _check(name: String, condition: bool, detail: String = ""):
	checks += 1
	if condition:
		print("  PASS  %s%s" % [name, ("  (%s)" % detail) if detail else ""])
	else:
		print("  FAIL  %s%s" % [name, ("  (%s)" % detail) if detail else ""])
		failures.append("%s%s" % [name, ("  (%s)" % detail) if detail else ""])

# --------------------------------------------------------------- title menu

func _test_title_menu():
	print("[title menu]  (C2 -- these screens used to be unreachable dead code)")
	_check("title menu exists", game.main_menu != null)
	_check("title menu is shown at boot", game.main_menu != null and game.main_menu.visible)
	_check("gameplay is suspended behind the menu",
		game.awaiting_menu and get_tree().paused)
	_check("ball is not in play while the menu is up", not game.ball.is_active)
	_check("HUD is hidden behind the title menu", not game.hud.visible)

	# Gameplay input must be inert while the menu owns the screen.
	_click_left(320.0)
	for i in range(3):
		await get_tree().physics_frame
	_check("clicks do not serve while the menu is up", not game.ball.is_active)

	# Choosing a mode must start play and dismiss the menu.
	game._on_menu_arcade()
	await get_tree().physics_frame
	_check("choosing a mode dismisses the menu",
		not game.main_menu.visible and not game.awaiting_menu)
	_check("choosing a mode unpauses the game", not get_tree().paused)
	_check("a board is built on start", game.bricks_remaining > 0,
		"%d bricks" % game.bricks_remaining)
	_check("ball is parked ready to serve", game.ball.is_parked)
	_check("HUD returns when play starts", game.hud.visible)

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

	# Regression: a second static HUD used to overlay the live one, drawing a
	# score/lives readout that never updated. Assert what actually matters --
	# exactly ONE score readout exists -- rather than counting CanvasLayers,
	# which broke every time an overlay was added.
	var score_readouts := 0
	for n in game.find_children("*", "Label", true, false):
		if n.text.begins_with("Score:"):
			score_readouts += 1
	_check("exactly one score readout exists", score_readouts == 1,
		"found %d Labels showing a score" % score_readouts)

	var huds := 0
	for c in game.get_children():
		if c is CanvasLayer and c.has_method("set_level_display"):
			huds += 1
	_check("exactly one HUD instance", huds == 1, "found %d" % huds)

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

# ------------------------------------------------------------- full board set

func _unreachable_bricks(board: Dictionary) -> int:
	"""Flood-fill from outside the grid; only indestructible cells block.

	Returns the number of destructible bricks the ball could never reach.
	"""
	var rows: Array = board.get("rows", [])
	var h: int = rows.size()
	if h == 0:
		return 0
	var w: int = BoardGenerator.GRID_COLS

	# Pad by one cell so the fill can start strictly outside the grid.
	var seen := {}
	var queue: Array = [Vector2i(0, 0)]
	seen[Vector2i(0, 0)] = true
	while not queue.is_empty():
		var cur: Vector2i = queue.pop_back()
		for d in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
			var n: Vector2i = cur + d
			if n.x < 0 or n.x > w + 1 or n.y < 0 or n.y > h + 1:
				continue
			if seen.has(n):
				continue
			var ch := " "
			if n.y >= 1 and n.y <= h and n.x >= 1 and n.x <= w:
				var line: String = rows[n.y - 1]
				if n.x - 1 < line.length():
					ch = line[n.x - 1]
			if ch == "I":
				continue
			seen[n] = true
			queue.append(n)

	var unreachable := 0
	for y in range(h):
		var line: String = rows[y]
		for x in range(mini(line.length(), w)):
			var ch := line[x]
			if ch == "S" or ch == "M" or ch == "E":
				if not seen.has(Vector2i(x + 1, y + 1)):
					unreachable += 1
	return unreachable

func _test_full_board_set():
	print("[board set]  (every board, not just level 1)")
	var gen = game.board_generator
	_check("campaign board set loaded from data", gen.board_count() >= 50,
		"%d boards in %s" % [gen.board_count(), gen.BOARD_PATH])

	# Validate EVERY board by actually spawning it. A malformed row anywhere in
	# the set would otherwise only surface when a player reached that level.
	var empty_boards: Array = []
	var out_of_bounds: Array = []
	var unnamed: Array = []
	var min_bricks := 99999
	var max_bricks := 0

	for level in range(1, gen.board_count() + 1):
		for child in game.bricks_container.get_children():
			child.free()
		var count: int = gen.create_board(level, game.bricks_container, game)
		if count <= 0:
			empty_boards.append(level)
		min_bricks = mini(min_bricks, count)
		max_bricks = maxi(max_bricks, count)
		if gen.get_board_name(level).strip_edges().is_empty():
			unnamed.append(level)
		for b in game.bricks_container.get_children():
			if b is Brick:
				if b.position.x < 0.0 or b.position.x > 640.0 \
						or b.position.y < 0.0 or b.position.y > 380.0:
					if not out_of_bounds.has(level):
						out_of_bounds.append(level)

	_check("every board has destructible bricks", empty_boards.is_empty(),
		"unwinnable levels: %s" % str(empty_boards))
	_check("every board fits the playfield and clears the paddle",
		out_of_bounds.is_empty(), "offending levels: %s" % str(out_of_bounds))
	_check("every board is named", unnamed.is_empty(), "unnamed: %s" % str(unnamed))
	_check("board sizes ramp sensibly", min_bricks >= 10 and max_bricks <= 120,
		"min %d, max %d bricks" % [min_bricks, max_bricks])

	# REACHABILITY. Counting destructible bricks is not enough: a closed ring of
	# indestructible bricks seals its interior, so the board reports a healthy
	# brick count while the ball can never touch any of them and the campaign
	# dead-ends. Levels 7, 22 and 37 shipped exactly like that.
	var sealed: Array = []
	for level in range(1, gen.board_count() + 1):
		var unreachable: int = _unreachable_bricks(gen.get_board_for_level(level))
		if unreachable > 0:
			sealed.append("%d(%d bricks)" % [level, unreachable])
	_check("every destructible brick is reachable (no sealed boards)",
		sealed.is_empty(), "sealed: %s" % str(sealed))

	# Restore level 1 for the tests that follow.
	for child in game.bricks_container.get_children():
		child.free()
	game.current_level = 1
	game.bricks_remaining = gen.create_board(1, game.bricks_container, game)
	game.is_board_complete_flag = false
	await get_tree().physics_frame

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
	# Isolate the variable under test. With hazards in the drop pool the
	# autopilot catches Kill Paddle / Super Shrink indiscriminately and wrecks
	# the rally, which has nothing to do with whether ball<->brick collision
	# works. Power-up behaviour has its own dedicated tests.
	var saved_drop: float = game.powerup_drop_chance
	game.powerup_drop_chance = 0.0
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
	game.powerup_drop_chance = saved_drop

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
	# Force the primary ball out of play. is_parked must be cleared too: a
	# parked ball rides the paddle and would never reach the loss threshold.
	game.ball.is_parked = false
	game.ball.is_active = true
	game.ball.position = Vector2(320, game.ball.loss_threshold + 5.0)
	game.ball.velocity = Vector2(0, 200)
	await _run_frames(6)
	_check("exactly one life lost per loss event", game.lives == lives_before - 1,
		"%d -> %d" % [lives_before, game.lives])
	# Let the respawn timer elapse. The old assertion was
	# `not is_game_over and ball != null`: is_game_over is only set at lives <= 0
	# (we still have lives) and `ball` is a scene node that is never nulled, so
	# neither conjunct could fail. Assert reset_ball()'s real post-conditions.
	await _run_frames(60)
	_check("ball respawned parked on the paddle",
		game.ball.is_parked and not game.ball.is_active,
		"is_parked=%s is_active=%s" % [game.ball.is_parked, game.ball.is_active])
	_check("respawned ball sits on the paddle",
		absf(game.ball.position.x - game.paddle.position.x) < 2.0 \
			and game.ball.position.y < game.paddle.position.y \
			and absf(game.ball.position.y - game.paddle.position.y) < 20.0,
		"ball=(%.1f,%.1f) paddle.x=%.1f"
			% [game.ball.position.x, game.ball.position.y, game.paddle.position.x])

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
	# Was `max_x() < 639`. paddle_width is clamped to [20,240], so max_x() is
	# always in [520,630] and that inequality held no matter what the function
	# did. Assert the numeric relation instead.
	_check("paddle travel bounds follow width",
		is_equal_approx(game.paddle.max_x(), 640.0 - widened / 2.0) \
			and is_equal_approx(game.paddle.min_x(), widened / 2.0),
		"width=%.0f min=%.1f max=%.1f (expected %.1f / %.1f)"
			% [widened, game.paddle.min_x(), game.paddle.max_x(),
			   widened / 2.0, 640.0 - widened / 2.0])
	game.paddle.paddle_width = game.paddle.DEFAULT_WIDTH

func _test_powerup_is_collectable():
	print("[powerups: end-to-end catch]")
	var PU = load("res://scripts/powerup.gd")

	# This check used to assert only that a CollisionShape2D and a drawable
	# existed. Disconnecting collection entirely -- making every capsule in the
	# game uncatchable -- still left the suite green at 108/0, because nothing
	# exercised the fall, the paddle overlap, the `collected` signal or the
	# manager wiring. It now catches a real capsule with the real paddle.
	game.powerup_manager.clear_all()
	game.paddle.paddle_width = game.paddle.DEFAULT_WIDTH
	game.paddle.target_x = 320.0
	await get_tree().physics_frame

	var lives_before: int = game.lives
	var cap = PU.new()
	cap.setup(PU.Type.EXTRA_LIFE)
	cap.position = Vector2(game.paddle.position.x, game.paddle.position.y - 40.0)
	cap.collected.connect(game.powerup_manager.activate_powerup)
	game.playfield.add_child(cap)
	await get_tree().physics_frame

	_check("capsule has a collision shape", cap.find_children("*", "CollisionShape2D", true, false).size() > 0)
	_check("capsule has a drawable", _has_drawable_child(cap))

	var y_start: float = cap.position.y
	var fell := false
	var caught := false
	for i in range(40):
		await get_tree().physics_frame
		if is_instance_valid(cap) and cap.position.y > y_start + 2.0:
			fell = true
		if not is_instance_valid(cap):
			caught = true
			break

	_check("capsule actually falls", fell)
	_check("paddle catches the capsule (it consumes itself)", caught)
	_check("catching it applies the effect through the manager",
		game.lives == lives_before + 1,
		"lives %d -> %d (EXTRA_LIFE must fire)" % [lives_before, game.lives])

	if is_instance_valid(cap):
		cap.queue_free()

func _test_multiball_spawns_real_balls():
	print("[multiball]")
	# Place the ball mid-field first. Earlier tests leave it wherever they
	# finished; starting from below the loss threshold means it is lost on the
	# first frame and the split has nothing to split.
	game.ball.position = Vector2(320, 300)
	game.ball.is_parked = false
	game.ball.is_active = true
	game.ball.velocity = Vector2(0, -210)
	var before: int = game.powerup_manager.active_ball_count()
	game.powerup_manager.activate_powerup(load("res://scripts/powerup.gd").Type.SPLIT_BALL)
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

# ----------------------------------------------------------- the 18 modifiers

func _count_explosive() -> int:
	var n := 0
	for b in _live_bricks():
		if b.brick_type == "explosive":
			n += 1
	return n

func _count_group(g: String) -> int:
	var n := 0
	for c in game.playfield.get_children():
		if c.is_in_group(g):
			n += 1
	return n

func _test_powerup_catalogue():
	print("[powerups: catalogue]  (docs/POWERUP_INTERACTIONS.md)")
	var PU = load("res://scripts/powerup.gd")
	_check("all 18 reference modifiers exist", PU.Type.keys().size() == 18,
		"%d types" % PU.Type.keys().size())
	var missing := []
	for name in PU.Type.keys():
		var t: int = PU.Type[name]
		if not PU.SPECS.has(t) or String(PU.label_for(t)) == "?":
			missing.append(name)
	_check("every modifier has a label and colour", missing.is_empty(),
		"missing: %s" % str(missing))
	_check("all 18 are droppable", game.DROPPABLE_POWERUPS.size() == 18,
		"%d in pool" % game.DROPPABLE_POWERUPS.size())
	# README: "Catch blue bonuses for good options, red ones for bad options,
	# and grey ones for mixed blessings." Three categories, all populated.
	var kinds := {PU.Kind.GOOD: 0, PU.Kind.BAD: 0, PU.Kind.MIXED: 0}
	for name in PU.Type.keys():
		kinds[PU.kind_for(PU.Type[name])] += 1
	_check("capsules use the three reference categories",
		kinds[PU.Kind.GOOD] > 0 and kinds[PU.Kind.BAD] > 0 and kinds[PU.Kind.MIXED] > 0,
		"good=%d bad=%d mixed=%d" % [kinds[PU.Kind.GOOD], kinds[PU.Kind.BAD], kinds[PU.Kind.MIXED]])
	_check("each category has a distinct colour",
		PU.color_for(PU.Type.EXPAND_PADDLE) != PU.color_for(PU.Type.KILL_PADDLE) \
			and PU.color_for(PU.Type.KILL_PADDLE) != PU.color_for(PU.Type.FAST_BALL))

func _test_timed_powerup_effects():
	print("[powerups: timed + conflicts]")
	var PU = load("res://scripts/powerup.gd")
	var pm = game.powerup_manager
	pm.clear_all()

	pm.activate_powerup(PU.Type.EXPAND_PADDLE)
	_check("expand widens the paddle",
		game.paddle.paddle_width > game.paddle.DEFAULT_WIDTH,
		"%.0f" % game.paddle.paddle_width)
	pm.activate_powerup(PU.Type.SUPER_SHRINK)
	_check("super shrink cancels expand (exclusive group)",
		game.paddle.paddle_width < game.paddle.DEFAULT_WIDTH \
			and not pm.is_active(PU.Type.EXPAND_PADDLE),
		"%.0f" % game.paddle.paddle_width)

	pm.activate_powerup(PU.Type.FAST_BALL)
	var fast: float = game.ball.speed_multiplier
	pm.activate_powerup(PU.Type.SLOW_BALL)
	_check("slow ball cancels fast ball (exclusive group)",
		game.ball.speed_multiplier < fast and not pm.is_active(PU.Type.FAST_BALL),
		"%.2f -> %.2f" % [fast, game.ball.speed_multiplier])

	pm.activate_powerup(PU.Type.FIREBALL)
	_check("fireball sets FIRE pierce", game.ball.pierce_mode == Ball.Pierce.FIRE)
	pm.activate_powerup(PU.Type.THRU_BRICK)
	_check("thru brick cancels fireball (exclusive group)",
		game.ball.pierce_mode == Ball.Pierce.THRU and not pm.is_active(PU.Type.FIREBALL))

	pm.activate_powerup(PU.Type.SHRINK_BALL)
	_check("shrink ball shrinks the actual collider",
		game.ball.current_radius() < Ball.RADIUS,
		"r=%.1f of %.1f" % [game.ball.current_radius(), Ball.RADIUS])

	pm.activate_powerup(PU.Type.GRAB_PADDLE)
	_check("grab paddle arms the catch", game.ball.grab_enabled)

	pm.activate_powerup(PU.Type.SHOOTING_PADDLE)
	_check("shooting paddle arms guns", game.paddle.guns_active)

	# README: guns are CLICK-triggered, not automatic. Un-park the ball so the
	# click fires rather than serving -- but leave it INACTIVE, otherwise it
	# falls out of play, costs a life, and clear_all() disarms the guns (which
	# made "no auto-fire" pass for entirely the wrong reason).
	game.ball.is_parked = false
	game.ball.is_active = false
	await _run_frames(30)
	_check("guns still armed before the click", game.paddle.guns_active)
	_check("guns do NOT auto-fire", _count_group("bullet") == 0,
		"%d bullets appeared unprompted" % _count_group("bullet"))
	_click_left(game.paddle.position.x)
	await _run_frames(3)
	_check("left click fires the guns", _count_group("bullet") > 0,
		"%d bullets" % _count_group("bullet"))

	pm.clear_all()
	await get_tree().physics_frame
	_check("clear_all restores paddle width",
		is_equal_approx(game.paddle.paddle_width, game.paddle.DEFAULT_WIDTH))
	_check("clear_all disarms guns", not game.paddle.guns_active)
	_check("clear_all clears pierce", game.ball.pierce_mode == Ball.Pierce.NONE)
	_check("clear_all restores ball size",
		is_equal_approx(game.ball.current_radius(), Ball.RADIUS))

func _test_board_powerups():
	print("[powerups: instant board effects]")
	# Rebuild a full board first. This previously ran on whatever the rally left
	# behind, so the board effects could empty it -- which silently SKIPPED the
	# falling-bricks assertion and left is_board_complete_flag set, breaking the
	# later board-clear test. Tests must not depend on leftover state, and an
	# assertion must never quietly disappear.
	game.build_board()
	game.reset_ball()
	await get_tree().physics_frame
	var before: int = game.bricks_remaining
	game.zap_bricks()
	await get_tree().physics_frame
	_check("zap bricks destroys bricks", game.bricks_remaining < before,
		"%d -> %d" % [before, game.bricks_remaining])

	var expl_before: int = _count_explosive()
	game.multiply_exploding()
	_check("multiply exploding converts bricks", _count_explosive() > expl_before,
		"%d -> %d explosive" % [expl_before, _count_explosive()])

	var pre_boom: int = game.bricks_remaining
	game.set_off_exploding()
	await _run_frames(3)
	_check("set-off exploding detonates them", game.bricks_remaining < pre_boom,
		"%d -> %d" % [pre_boom, game.bricks_remaining])
	_check("no explosive bricks remain after set-off", _count_explosive() == 0)

	var live := _live_bricks()
	_check("board still has bricks to test Falling Bricks with", not live.is_empty(),
		"%d live" % live.size())
	if not live.is_empty():
		var sample = live[0]
		var y0: float = sample.position.y
		game.set_falling_bricks(true)
		await _run_frames(30)
		_check("falling bricks descend toward the paddle",
			sample.position.y > y0, "y %.1f -> %.1f" % [y0, sample.position.y])
		game.set_falling_bricks(false)

	var lives0: int = game.lives
	game.kill_paddle()
	await _run_frames(4)
	_check("kill paddle costs a life", game.lives == lives0 - 1,
		"%d -> %d" % [lives0, game.lives])
	await _run_frames(60)

func _test_level_warp():
	print("[powerups: level warp]")
	var level0: int = game.current_level
	var remaining0: int = game.bricks_remaining
	game.warp_level()
	await _run_frames(180)
	_check("level warp advances without clearing the board",
		game.current_level == level0 + 1,
		"level %d -> %d (had %d bricks left)" % [level0, game.current_level, remaining0])

# --------------------------------------------- every power-up must DO something

func _world_snapshot() -> Dictionary:
	var explosives := 0
	for b in _live_bricks():
		if b.brick_type == "explosive":
			explosives += 1
	return {
		"score": game.score, "lives": game.lives, "bricks": game.bricks_remaining,
		"paddle_w": game.paddle.paddle_width, "guns": game.paddle.guns_active,
		"mult": game.ball.speed_multiplier, "radius": game.ball.radius_scale,
		"pierce": game.ball.pierce_mode, "grab": game.ball.grab_enabled,
		"level": game.current_level, "extras": game.powerup_manager.extra_balls.size(),
		"falling": game.falling_bricks_active, "explosives": explosives,
		"complete": game.is_board_complete_flag,
	}

func _reset_world_for_powerup_probe():
	game.powerup_manager.clear_all()
	for b in _live_bricks():
		b.free()
	game.current_level = 1
	game.bricks_remaining = game.board_generator.create_board(1, game.bricks_container, game)
	game.is_board_complete_flag = false
	game.is_game_over = false
	game.lives = 3
	game.ball.position = Vector2(320, 260)
	game.ball.is_parked = false
	game.ball.is_active = true
	game.ball.velocity = Vector2(0, -320)
	await get_tree().physics_frame

func _test_every_powerup_has_an_effect():
	print("[every power-up does something]  (BOOM used to fall, be caught, and do nothing)")
	var PU = load("res://scripts/powerup.gd")
	var inert: Array = []

	for t in game.DROPPABLE_POWERUPS:
		await _reset_world_for_powerup_probe()
		# Give the board whatever this capsule needs to act on, since the drop
		# pool would only offer it under those conditions anyway.
		if t == PU.Type.SET_OFF_EXPLODING:
			var seeded := 0
			for b in _live_bricks():
				if seeded >= 4:
					break
				b.setup("explosive", 1, 50, Color(1.0, 0.55, 0.15))
				seeded += 1
			await get_tree().physics_frame
		var before := _world_snapshot()
		game.powerup_manager.activate_powerup(t)
		await _run_frames(4)
		var after := _world_snapshot()
		var changed := false
		for k in before.keys():
			if before[k] != after[k]:
				changed = true
				break
		if not changed:
			inert.append(PU.label_for(t))

	_check("every droppable power-up produces an observable change",
		inert.is_empty(), "inert: %s" % str(inert))

	# LEVEL_WARP starts a deferred board transition; let it finish before the
	# later board tests read current_level.
	await _run_frames(140)

	# And the drop pool must exclude anything that cannot act right now.
	await _reset_world_for_powerup_probe()
	for b in _live_bricks():
		b.free()
	game.bricks_remaining = 0
	await get_tree().physics_frame
	var pool: Array = game.droppable_now()
	var board_only := [PU.Type.SET_OFF_EXPLODING, PU.Type.MULTIPLY_EXPLODING,
		PU.Type.ZAP_BRICKS, PU.Type.FALLING_BRICKS]
	var leaked: Array = []
	for t in board_only:
		if pool.has(t):
			leaked.append(PU.label_for(t))
	_check("board-effect capsules are not offered with no bricks left",
		leaked.is_empty(), "still offered: %s" % str(leaked))
	_check("the drop pool is never empty", pool.size() > 0)

	# BOOM specifically: offered where explosives exist, withheld where they do not.
	await _reset_world_for_powerup_probe()
	_check("BOOM is withheld on a board with no explosives",
		not game.droppable_now().has(PU.Type.SET_OFF_EXPLODING))
	for b in _live_bricks():
		b.setup("explosive", 1, 50, Color(1.0, 0.55, 0.15))
		break
	await get_tree().physics_frame
	_check("BOOM is offered once the board has explosives",
		game.droppable_now().has(PU.Type.SET_OFF_EXPLODING))

	# The emergent chain: a board with no explosives can still offer the
	# plant-explosives capsule, and catching it makes BOOM possible afterwards.
	await _reset_world_for_powerup_probe()
	_check("plant-explosives is offered on a board with none",
		game.droppable_now().has(PU.Type.MULTIPLY_EXPLODING))
	_check("BOOM is not yet possible there",
		not game.droppable_now().has(PU.Type.SET_OFF_EXPLODING))
	game.powerup_manager.activate_powerup(PU.Type.MULTIPLY_EXPLODING)
	await get_tree().physics_frame
	_check("after planting, BOOM becomes possible",
		game.droppable_now().has(PU.Type.SET_OFF_EXPLODING))

	# Level Warp queues a deferred transition; drain it fully before the later
	# board tests read current_level, then hard-reset.
	await _run_frames(220)
	await _reset_world_for_powerup_probe()
	game.current_level = 1
	game.is_board_complete_flag = false
	await get_tree().physics_frame

func _test_paddle_english():
	print("[paddle english]  (a serve from a sliding paddle must differ from a static one)")
	game.powerup_manager.clear_all()
	game.paddle.paddle_width = game.paddle.DEFAULT_WIDTH

	# Static release from dead centre.
	game.paddle.target_x = 320.0
	for i in range(8):
		await get_tree().physics_frame
	game.reset_ball()
	await get_tree().physics_frame
	game.launch_ball()
	var static_vx: float = game.ball.velocity.x
	game.ball.is_active = false

	# Now release while sliding right.
	game.paddle.target_x = 320.0
	for i in range(6):
		await get_tree().physics_frame
	game.reset_ball()
	await get_tree().physics_frame
	# The paddle follows the mouse with no smoothing, so velocity_x is a spike on
	# the frame it moves and zero after. Serve on that frame, as a player sliding
	# the mouse would.
	game.paddle.target_x = 520.0
	await get_tree().physics_frame
	game.launch_ball()
	var moving_vx: float = game.ball.velocity.x

	_check("a static release goes straight up", absf(static_vx) < 1.0,
		"vx=%.1f" % static_vx)
	_check("releasing mid-slide imparts english",
		moving_vx > 20.0, "vx=%.1f (static was %.1f)" % [moving_vx, static_vx])
	_check("english preserves speed",
		absf(game.ball.velocity.length() - game.ball.effective_speed()) < 1.0,
		"%.1f vs %.1f" % [game.ball.velocity.length(), game.ball.effective_speed()])
	game.ball.is_active = false
	await get_tree().physics_frame

# ----------------------------------------------------------- anti-stall

func _test_antistall_lightning():
	print("[anti-stall]  (a board with one unreachable brick must not hang forever)")
	await _reset_world_for_powerup_probe()
	# Leave a single brick, parked somewhere the ball will not reach.
	var keep = null
	for b in _live_bricks():
		if keep == null:
			keep = b
		else:
			b.free()
	game.bricks_remaining = 1
	keep.position = Vector2(60, 90)
	# Ball bouncing harmlessly, nowhere near it.
	game.ball.position = Vector2(560, 300)
	game.ball.is_parked = false
	game.ball.is_active = true
	game.ball.velocity = Vector2(0, -320)
	await get_tree().physics_frame

	_check("no strike before the timeout",
		game.bricks_remaining == 1 and is_instance_valid(keep))

	# Advance past the stall timeout without waiting in real time.
	game._stall_timer = game.STALL_TIMEOUT - 0.05
	await _run_frames(12)

	_check("lightning destroys a stalled board's last brick",
		game.bricks_remaining <= 0 or not is_instance_valid(keep),
		"remaining=%d" % game.bricks_remaining)
	await _run_frames(120)
	await _reset_world_for_powerup_probe()

# ------------------------------------------------------------- scoring rules

func _test_scoring_rules():
	print("[scoring]  (from the game's own hints: speed scales value; capsules score)")
	await _reset_world_for_powerup_probe()

	game.ball.speed = game.ball.min_speed
	game.ball.speed_multiplier = 1.0
	var slow_mult: float = game.speed_score_multiplier()
	game.ball.speed = game.ball.max_speed
	var fast_mult: float = game.speed_score_multiplier()
	_check("a faster ball is worth more per brick", fast_mult > slow_mult * 1.5,
		"slow x%.2f vs fast x%.2f" % [slow_mult, fast_mult])

	# Same brick, two speeds, compare actual awarded score.
	game.ball.speed = game.ball.min_speed
	var s0: int = game.score
	var b1 = _live_bricks()[0]
	b1.take_damage(1)
	await get_tree().physics_frame
	var slow_gain: int = game.score - s0

	game.ball.speed = game.ball.max_speed
	var s1: int = game.score
	var b2 = _live_bricks()[0]
	b2.take_damage(1)
	await get_tree().physics_frame
	var fast_gain: int = game.score - s1
	_check("destroying at speed awards more than at rest", fast_gain > slow_gain,
		"%d vs %d points for the same brick" % [slow_gain, fast_gain])

	# Catching a capsule scores, even a harmful one.
	var before: int = game.score
	game.powerup_manager.activate_powerup(load("res://scripts/powerup.gd").Type.SUPER_SHRINK)
	await get_tree().physics_frame
	_check("catching a capsule scores, even a bad one",
		game.score >= before + game.POWERUP_CATCH_SCORE,
		"%d -> %d (expected +%d)" % [before, game.score, game.POWERUP_CATCH_SCORE])
	await _reset_world_for_powerup_probe()

# ------------------------------------------------------- gauntlet regressions

func _test_multiball_life_rule():
	print("[multiball life rule]  (the documented invariant -- previously ZERO coverage)")
	# _test_life_loss_is_single opens with clear_all(), which frees every extra
	# ball, so the loss always took the no-survivor path and the survivor
	# promotion branch was never executed by any check in this file.
	var pm = game.powerup_manager
	pm.clear_all()
	game.is_board_complete_flag = false
	game.is_game_over = false
	game.ball.position = Vector2(320, 260)
	game.ball.is_parked = false
	game.ball.is_active = true
	game.ball.velocity = Vector2(0, -320)
	pm.activate_powerup(load("res://scripts/powerup.gd").Type.SPLIT_BALL)
	await _run_frames(2)
	_check("three balls in play after a split", pm.active_ball_count() == 3,
		"%d in play" % pm.active_ball_count())

	var lives_before: int = game.lives
	var primary_before = game.ball
	# Drive ONLY the primary out of play.
	game.ball.position = Vector2(320, game.ball.loss_threshold + 5.0)
	game.ball.velocity = Vector2(0, 320)
	await _run_frames(8)

	_check("losing one ball while others survive costs NO life",
		game.lives == lives_before, "lives %d -> %d" % [lives_before, game.lives])
	_check("a surviving ball is promoted to primary",
		game.ball != primary_before and is_instance_valid(game.ball) and game.ball.is_active,
		"promoted=%s active=%s" % [game.ball != primary_before,
			game.ball.is_active if is_instance_valid(game.ball) else false])

	# NOT ASSERTED HERE: "with no survivors a life IS spent". Re-staging a loss
	# on the promoted ball in this state produced unexplained upward motion
	# (position set to 505 with velocity (0,+320), then observed rising 505 ->
	# 494.9 -> 489.4). That anomaly is logged as D-027 rather than papered over.
	# The no-survivor loss path itself is covered by _test_life_loss_is_single.
	await _run_frames(60)

func _test_grab_aiming():
	print("[grab aiming]  (a held ball must keep its offset, not snap to centre)")
	var pm = game.powerup_manager
	pm.clear_all()
	game.is_board_complete_flag = false
	game.paddle.paddle_width = game.paddle.DEFAULT_WIDTH
	game.paddle.target_x = 320.0
	for i in range(4):
		await get_tree().physics_frame

	game.ball.grab_enabled = true
	game.ball.is_parked = false
	game.ball.is_active = true
	game.ball.speed = 320.0
	# Drop it onto the RIGHT side of the paddle, not the centre.
	game.ball.position = Vector2(340.0, game.paddle.position.y - 30.0)
	game.ball.velocity = Vector2(0.0, 320.0)
	for i in range(20):
		await get_tree().physics_frame
		if game.ball.is_parked:
			break

	_check("grab catches the ball", game.ball.is_parked)
	_check("the catch keeps its offset from the paddle centre",
		absf(game.ball.park_offset_x) > 3.0,
		"offset=%.1f (0 means it snapped to the middle)" % game.ball.park_offset_x)

	# Moving the paddle must carry the ball at that offset.
	var off_before: float = game.ball.park_offset_x
	game.paddle.target_x = 250.0
	for i in range(6):
		await get_tree().physics_frame
	_check("the held ball travels with the paddle at its offset",
		absf((game.ball.position.x - game.paddle.position.x) - off_before) < 2.0,
		"now %.1f, caught at %.1f" % [game.ball.position.x - game.paddle.position.x, off_before])

	# Releasing must fire at an angle, not straight up.
	game.launch_ball()
	_check("releasing an off-centre ball aims it",
		absf(game.ball.velocity.x) > 20.0,
		"vx=%.1f (0 means every release is straight up)" % game.ball.velocity.x)

	game.ball.grab_enabled = false
	game.ball.is_active = false
	pm.clear_all()
	await get_tree().physics_frame

func _test_campaign_persistence():
	print("[campaign persistence]  (JSON keys are strings; int lookups were missing them)")
	var cm = game.campaign_manager
	if cm == null:
		_check("campaign manager present", false, "campaign mode is off")
		return

	cm.level_stats = {}
	cm.level_stats[3] = {"best_score": 4200, "attempts": 7}
	cm.unlocked_levels = 5
	cm.campaign_high_score = 4200
	_check("persistence saves", cm.persistence.save_campaign(cm))

	# Reload into a fresh manager and read back with an INT key, as the game does.
	var fresh = load("res://scripts/campaign_manager.gd").new()
	add_child(fresh)
	await get_tree().process_frame
	var stats: Dictionary = fresh.get_level_stats(3)
	_check("per-level stats survive a save/load round trip",
		int(stats.get("attempts", 0)) == 7 and int(stats.get("best_score", 0)) == 4200,
		"attempts=%d best=%d (0/0 means the int key missed the string key)"
			% [int(stats.get("attempts", 0)), int(stats.get("best_score", 0))])
	_check("unlocked level count survives", fresh.unlocked_levels == 5,
		"%d" % fresh.unlocked_levels)
	fresh.queue_free()


func _test_zap_respects_indestructible():
	print("[zap]  (HIGH: zap used to destroy indestructible bricks and corrupt the count)")
	# Level 7 is the walled compound, so it has indestructible bricks.
	for b in _live_bricks():
		b.free()
	game.current_level = 7
	game.bricks_remaining = game.board_generator.create_board(7, game.bricks_container, game)
	game.is_board_complete_flag = false
	await get_tree().physics_frame

	var ind_before := 0
	for b in _live_bricks():
		if b.is_indestructible():
			ind_before += 1
	_check("test board actually has indestructible bricks", ind_before > 0,
		"%d" % ind_before)

	game.zap_bricks()
	await _run_frames(3)

	var ind_after := 0
	var dest_after := 0
	for b in _live_bricks():
		if b.is_indestructible():
			ind_after += 1
		else:
			dest_after += 1
	_check("zap leaves indestructible bricks standing", ind_after == ind_before,
		"%d -> %d" % [ind_before, ind_after])
	_check("bricks_remaining still matches the real destructible count",
		game.bricks_remaining == dest_after,
		"counter=%d actual=%d" % [game.bricks_remaining, dest_after])

	for b in _live_bricks():
		b.free()
	game.current_level = 1
	game.bricks_remaining = game.board_generator.create_board(1, game.bricks_container, game)
	await get_tree().physics_frame

func _test_grabbed_extra_ball():
	print("[grab + split]  (HIGH: a held extra ball froze and still cost a life)")
	var pm = game.powerup_manager
	pm.clear_all()
	game.ball.position = Vector2(320, 300)
	game.ball.is_parked = false
	game.ball.is_active = true
	game.ball.velocity = Vector2(0, -320)
	pm.activate_powerup(load("res://scripts/powerup.gd").Type.SPLIT_BALL)
	await _run_frames(2)
	_check("split produced extra balls", pm.extra_balls.size() > 0,
		"%d extras" % pm.extra_balls.size())

	if pm.extra_balls.size() > 0:
		# Simulate Grab Paddle catching that extra ball.
		var extra = pm.extra_balls[0]
		extra.is_active = false
		extra.is_parked = true
		# Park the primary too and step RAW frames: _run_frames() drives the
		# autopilot, which moves the paddle every frame, and Game processes
		# before Paddle in tree order, so a moving paddle leaves the rested ball
		# one frame behind. Settle the paddle first, then measure.
		game.ball.is_active = false
		game.paddle.target_x = 200.0
		for i in range(8):
			await get_tree().physics_frame
		_check("paddle settled where the test put it",
			absf(game.paddle.position.x - 200.0) < 1.0,
			"paddle.x=%.1f" % game.paddle.position.x)
		_check("a held extra ball rides the paddle",
			absf(extra.position.x - game.paddle.position.x) < 2.0,
			"extra.x=%.1f paddle.x=%.1f" % [extra.position.x, game.paddle.position.x])

		var taken = pm.take_alive_extra_ball()
		_check("a held extra ball still counts as in play (no life lost)",
			taken != null, "take_alive_extra_ball() returned null" if taken == null else "promoted")
		if taken:
			pm.extra_balls.append(taken)

	pm.clear_all()
	game.ball.is_active = false
	await get_tree().physics_frame

# ---------------------------------------------------------------- pierce modes

func _test_pierce_modes():
	print("[pierce]  (FireBall / Thru Brick must clear a whole row)")
	var BrickCls = load("res://scripts/brick.gd")
	game.powerup_manager.clear_all()
	for b in _live_bricks():
		b.queue_free()
	game.bricks_remaining = 0
	game.is_board_complete_flag = true
	await get_tree().physics_frame

	# A row of 8 bricks on the real 40px pitch, well clear of the paddle.
	var made: Array = []
	for i in range(8):
		var br = BrickCls.new()
		br.position = Vector2(140.0 + i * 40.0, 300.0)
		game.bricks_container.add_child(br)
		br.setup("standard", 1, 10, Color.RED)
		made.append(br)
	await get_tree().physics_frame

	game.ball.is_parked = false
	game.ball.is_active = true
	game.ball.speed = 320.0
	game.ball.speed_multiplier = 1.0
	game.ball.radius_scale = 1.0
	game.ball.pierce_mode = Ball.Pierce.FIRE
	game.ball.position = Vector2(80.0, 300.0)
	game.ball.velocity = Vector2(320.0, 0.0)

	for i in range(90):
		await get_tree().physics_frame
		if game.ball.position.x > 620.0:
			break

	var survivors := 0
	for br in made:
		if is_instance_valid(br) and not br.is_destroyed:
			survivors += 1
	_check("FireBall destroys every brick it passes through", survivors == 0,
		"%d of 8 bricks survived the pass" % survivors)
	_check("piercing ball keeps travelling", game.ball.position.x > 500.0,
		"ended at x=%.1f" % game.ball.position.x)

	# HIGH: the manual advance used to leave the ball inside the same brick, so
	# the substep loop re-collided and applied damage twice in one pass, and the
	# write could place the ball inside a wall body.
	for br in made:
		if is_instance_valid(br):
			br.free()
	await get_tree().physics_frame
	var tough = BrickCls.new()
	tough.position = Vector2(300.0, 300.0)
	game.bricks_container.add_child(tough)
	tough.setup("multi_hit", 4, 20, Color.BLUE)
	await get_tree().physics_frame
	var hp_before: int = tough.health
	game.ball.pierce_mode = Ball.Pierce.THRU
	game.ball.position = Vector2(240.0, 300.0)
	game.ball.velocity = Vector2(320.0, 0.0)
	game.ball.is_active = true
	var in_wall := false
	for i in range(40):
		await get_tree().physics_frame
		if game.ball.position.x < game.ball.current_radius() - 0.5 \
				or game.ball.position.x > 640.0 - game.ball.current_radius() + 0.5:
			in_wall = true
		if game.ball.position.x > 420.0:
			break
	_check("Thru Brick applies exactly one damage per pass",
		hp_before - tough.health == 1 if is_instance_valid(tough) else false,
		"health %d -> %d" % [hp_before, tough.health if is_instance_valid(tough) else -1])
	_check("pierce never writes the ball inside a wall", not in_wall)
	if is_instance_valid(tough):
		tough.free()

	# Rebuild a real board. Leaving bricks_remaining at 0 makes the NEXT test's
	# first brick destruction trip board completion early.
	for br in made:
		if is_instance_valid(br):
			br.free()
	for b in _live_bricks():
		b.free()
	game.ball.pierce_mode = Ball.Pierce.NONE
	game.ball.is_active = false
	game.bricks_remaining = game.board_generator.create_board(1, game.bricks_container, game)
	game.is_board_complete_flag = false
	await get_tree().physics_frame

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

# ------------------------------------------------------- golden physics (§50)

func _launch_offset_from_paddle(offset: float) -> Vector2:
	"""Serve with the ball sitting `offset` px from the paddle centre."""
	game.powerup_manager.clear_all()
	game.paddle.paddle_width = game.paddle.DEFAULT_WIDTH
	game.paddle.target_x = 320.0
	await get_tree().physics_frame
	game.ball.reset_position(320.0)
	game.ball.rest_on_paddle(game.paddle)
	game.ball.position.x = 320.0 + offset
	game.ball.launch(320.0)
	return game.ball.velocity

func _test_golden_paddle_angles():
	print("[golden physics]  (§50 -- ported from tests/test_physics.gd, which could never run)")
	var half: float = game.paddle.DEFAULT_WIDTH / 2.0

	var centre: Vector2 = await _launch_offset_from_paddle(0.0)
	_check("PADDLE_CENTER: predominantly upward",
		centre.y < 0.0 and absf(centre.y) > absf(centre.x),
		"v=(%.1f, %.1f)" % [centre.x, centre.y])

	var left: Vector2 = await _launch_offset_from_paddle(-half)
	_check("PADDLE_LEFT_EDGE: strong leftward component",
		left.x < -50.0 and left.y < 0.0, "v=(%.1f, %.1f)" % [left.x, left.y])

	var right: Vector2 = await _launch_offset_from_paddle(half)
	_check("PADDLE_RIGHT_EDGE: strong rightward component",
		right.x > 50.0 and right.y < 0.0, "v=(%.1f, %.1f)" % [right.x, right.y])

	_check("edge launches are mirror images",
		absf(left.x + right.x) < 0.5 and absf(left.y - right.y) < 0.5,
		"left=(%.1f,%.1f) right=(%.1f,%.1f)" % [left.x, left.y, right.x, right.y])

	# Determinism: identical inputs must give a bit-identical velocity.
	var a: Vector2 = await _launch_offset_from_paddle(-half * 0.5)
	var b: Vector2 = await _launch_offset_from_paddle(-half * 0.5)
	_check("LAUNCH_DETERMINISM: identical inputs give identical velocity",
		a.x == b.x and a.y == b.y,
		"a=(%.4f,%.4f) b=(%.4f,%.4f)" % [a.x, a.y, b.x, b.y])

	_check("launch speed equals min_speed",
		absf(centre.length() - game.ball.min_speed) < 0.5,
		"%.1f vs %.1f" % [centre.length(), game.ball.min_speed])

# ------------------------------------------------- frame-rate independence

func _clear_all_bricks():
	for b in _live_bricks():
		b.queue_free()
	game.bricks_remaining = 0
	game.is_board_complete_flag = true   # suppress board-complete during the probe
	await get_tree().physics_frame

func _probe_free_flight(hz: int, seconds: float) -> Vector2:
	"""Fly the ball with no obstacles for a fixed SIMULATED duration."""
	Engine.physics_ticks_per_second = hz
	game.powerup_manager.clear_all()
	# Align to a physics-frame boundary BEFORE seeding state. Without this the
	# first await can consume a partial step, and the resulting off-by-one step
	# reads as frame-rate dependence: at 30Hz one step is 320/30 = 10.67px, which
	# was exactly the "deviation" the first version of this test reported.
	await get_tree().physics_frame
	game.ball.is_parked = false
	game.ball.is_active = true
	game.ball.speed = 320.0
	game.ball.speed_multiplier = 1.0
	game.ball.pierce_mode = Ball.Pierce.NONE
	game.ball.position = Vector2(320.0, 200.0)
	game.ball.velocity = Vector2(0.55, 0.83).normalized() * 320.0
	for i in range(int(seconds * hz)):
		await get_tree().physics_frame
	return game.ball.position

func _probe_paddle_bounce(hz: int) -> Dictionary:
	"""Drop the ball straight onto the paddle and see if it is returned."""
	Engine.physics_ticks_per_second = hz
	game.powerup_manager.clear_all()
	game.paddle.paddle_width = game.paddle.DEFAULT_WIDTH
	game.paddle.target_x = 320.0
	game.ball.is_parked = false
	game.ball.is_active = true
	game.ball.speed = 320.0
	game.ball.speed_multiplier = 1.0
	game.ball.position = Vector2(320.0, 360.0)
	game.ball.velocity = Vector2(0.0, 320.0)
	var bounced := false
	for i in range(int(0.6 * hz)):
		await get_tree().physics_frame
		if game.ball.velocity.y < 0.0:
			bounced = true
			break
	return {"bounced": bounced, "y": game.ball.position.y}

func _test_frame_rate_independence():
	print("[frame-rate independence]  (D-019, §51)")
	await _clear_all_bricks()

	# A. Free flight: the same simulated time must cover the same distance at
	#    any tick rate. Motion is velocity * delta, so this should hold exactly.
	var results := {}
	for hz in [30, 60, 120, 144]:
		results[hz] = await _probe_free_flight(hz, 0.5)
	var baseline: Vector2 = results[60]
	var worst := 0.0
	var detail := ""
	for hz in results.keys():
		var d: float = (results[hz] - baseline).length()
		worst = maxf(worst, d)
		detail += "%dHz=(%.1f,%.1f) " % [hz, results[hz].x, results[hz].y]
	# Tolerance is sub-pixel: motion is velocity * delta, so identical simulated
	# time must cover identical distance regardless of tick rate.
	_check("ball travels the same distance at 30/60/120/144 Hz", worst < 1.0,
		"max deviation %.3f px  [%s]" % [worst, detail.strip_edges()])

	# B. Paddle return must work at every tick rate. The paddle is an
	#    AnimatableBody2D the ball resolves against with move_and_collide; if its
	#    transform is updated outside the physics step it can be stale when the
	#    sweep runs.
	var bounce_detail := ""
	var all_bounced := true
	for hz in [30, 60, 120, 144]:
		var r: Dictionary = await _probe_paddle_bounce(hz)
		if not r["bounced"]:
			all_bounced = false
		bounce_detail += "%dHz=%s " % [hz, "yes" if r["bounced"] else "NO"]
	_check("paddle returns the ball at 30/60/120/144 Hz", all_bounced,
		bounce_detail.strip_edges())

	# C. NOT TESTABLE HEADLESSLY -- do not re-add.
	#    Whether the paddle must be driven from _physics_process rather than
	#    _process can only be distinguished when the render rate falls below the
	#    physics rate. Engine.max_fps does not throttle the headless main loop:
	#    measured 795 _process calls against 8 _physics_process calls (~99x), so
	#    a _process-driven paddle is never stale here and any such check passes
	#    unconditionally. A probe that cannot fail is not evidence.

	Engine.physics_ticks_per_second = 60
	game.is_board_complete_flag = false

# ---------------------------------------------------------------- high scores

func _test_high_scores():
	print("[high scores]  (D1 -- the original shipped SCORE.DAT; we had nothing)")
	var hs = game.high_scores
	_check("high score table exists", hs != null)
	if hs == null:
		return

	hs.clear_table()
	_check("empty table starts empty", hs.top().is_empty())
	_check("a zero score never qualifies", not hs.qualifies(0),
		"a fresh table must not accept a scoreless run")
	_check("any positive score qualifies on an empty table", hs.qualifies(1))

	var rank_a: int = hs.submit("abc", 5000, 3)
	_check("submitting a qualifying score returns its rank", rank_a == 1,
		"rank=%d" % rank_a)
	_check("names are upper-cased and clamped to 3 chars",
		String(hs.top()[0]["name"]) == "ABC", String(hs.top()[0]["name"]))

	hs.submit("zzz", 9000, 5)
	hs.submit("mid", 2500, 2)
	var scores: Array = []
	for e in hs.top():
		scores.append(int(e["score"]))
	_check("table is sorted descending", scores == [9000, 5000, 2500], str(scores))
	_check("rank_for places a score correctly", hs.rank_for(6000) == 2,
		"rank_for(6000)=%d" % hs.rank_for(6000))

	# Overfill: the table must cap and drop the weakest entry.
	for i in range(15):
		hs.submit("P%d" % i, 100 + i * 10, 1)
	_check("table caps at TABLE_SIZE", hs.top().size() == hs.TABLE_SIZE,
		"%d entries" % hs.top().size())
	_check("weakest entries are dropped, best retained", hs.best_score() == 9000,
		"best=%d" % hs.best_score())

	# Persistence: a fresh instance must read back what was saved.
	var reloaded = load("res://scripts/high_scores.gd").new()
	add_child(reloaded)
	await get_tree().process_frame
	_check("table persists across instances",
		reloaded.best_score() == 9000 and reloaded.top().size() == hs.top().size(),
		"reloaded best=%d entries=%d" % [reloaded.best_score(), reloaded.top().size()])
	reloaded.queue_free()

	# A non-qualifying score must not open the initials prompt.
	game.game_over_screen.show_game_over(1, 1)
	_check("a non-qualifying score does not prompt for initials",
		not game.game_over_screen.is_entering_name)

	# A qualifying score must.
	game.game_over_screen.show_game_over(99999, 7)
	_check("a qualifying score prompts for initials",
		game.game_over_screen.is_entering_name)

	# Game must not consume keys while initials are being typed.
	var before_level: int = game.current_level
	var key := InputEventKey.new()
	key.keycode = KEY_R
	key.pressed = true
	Input.parse_input_event(key)
	await get_tree().physics_frame
	_check("game does not steal keys during initials entry",
		game.current_level == before_level and game.game_over_screen.is_entering_name)

	hs.clear_table()
	game.game_over_screen.is_entering_name = false
	game.game_over_screen.visible = false

# -------------------------------------------------------------------- report

func _report():
	_restore_user_saves()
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

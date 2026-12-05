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
const Rules = preload("res://scripts/rules.gd")
const BoardGen = preload("res://scripts/board_generator.gd")
const PU = preload("res://scripts/powerup.gd")

## D-047: the suite used to read AND destroy the player's real saved data under
## user://, which made it both non-hermetic (a prior play session changed the
## result) and destructive. Saves are stashed before the run and restored after.
const USER_SAVES := ["user://dx_ball_scores.json", "user://dx_ball_campaign.save",
	"user://dx_ball_settings.cfg", "user://dx_ball_boards.txt"]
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

	# With no settings file the game must play the original's rules.
	_check("no saved settings means Classic rules",
		Rules.preset == Rules.Preset.CLASSIC, Rules.preset_name())

	# The sections below were written against this project's own rules, which
	# are now the ALL NEW preset. Classic rules have their own sections after.
	print("[rules: ALL NEW for the remixed-rules sections]")
	Rules.apply_preset(Rules.Preset.ALL_NEW)

	await _test_title_menu()
	_test_scene_structure()
	_test_visuals_render()
	_test_board_populated()
	await _test_full_board_set()
	await _test_serve_from_paddle()
	await _test_rally_destroys_bricks()
	_test_continuous_invariants()
	await _test_life_loss_is_single()
	await _test_waits_count_play_time()
	_test_paddle_resize_affects_collision()
	await _test_powerup_is_collectable()
	await _test_multiball_spawns_real_balls()
	await _test_split_ball_caught_on_contact()
	await _test_balls_pass_through_each_other()
	await _test_ball_beside_paddle_end()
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

	# ---- Classic rules: the original DX-Ball 1.07, from the reconstruction.
	await _test_rules_presets()
	await _test_rules_screen()
	await _test_music()
	await _test_board_editor()
	await _test_classic_ball()
	await _test_classic_powerups()
	await _test_classic_board_powerups()
	await _test_classic_drops()
	await _test_classic_scoring()
	await _test_original_brick_types()
	await _test_classic_finish_details()
	await _test_classic_antistall()
	await _test_falling_bricks_floor()
	await _test_classic_rally()
	await _test_combo_rally()
	await _test_campaign_ends()
	await _test_window_shapes()
	await _test_web_build()
	_test_self_test_switch()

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
	# Two suite runs must draw the same numbers, or their results cannot be
	# compared. The seed was never applied: the check for a headless run asked
	# for a feature tag Godot 4 does not have (D-064).
	_check("the suite runs on the fixed seed", game.run_seed == hash("DXBALL"),
		"seed %d" % game.run_seed)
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

func _unreachable_bricks(board: Dictionary, walls: String = "I", counted: String = "SMEVR") -> int:
	"""Flood-fill from outside the grid; only `walls` cells block.

	Returns the number of `counted` bricks the ball could never reach.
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
			if walls.contains(ch):
				continue
			seen[n] = true
			queue.append(n)

	var unreachable := 0
	for y in range(h):
		var line: String = rows[y]
		for x in range(mini(line.length(), w)):
			var ch := line[x]
			if counted.contains(ch):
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

	# A hardening brick is steel after its first hit, so it can wall bricks in
	# mid-game. Assume the worst -- every one of them hardened -- and demand the
	# rest stay reachable. (A hardened brick itself already counts as cleared.)
	var walled: Array = []
	var with_invisible := 0
	var with_hardening := 0
	for level in range(1, gen.board_count() + 1):
		var board: Dictionary = gen.get_board_for_level(level)
		var trapped: int = _unreachable_bricks(board, "IR", "SMEV")
		if trapped > 0:
			walled.append("%d(%d bricks)" % [level, trapped])
		var text := "".join(board.get("rows", []))
		if text.contains("V"):
			with_invisible += 1
		if text.contains("R"):
			with_hardening += 1
	_check("no brick is walled in even once every hardening brick is steel",
		walled.is_empty(), "walled in: %s" % str(walled))
	_check("the campaign uses the original's invisible and hardening bricks",
		with_invisible >= 10 and with_hardening >= 10,
		"%d boards with invisible, %d with hardening" % [with_invisible, with_hardening])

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
	# Synthetic input is delivered at once, here and everywhere in this suite.
	# Queued, it waits for the next main-loop iteration, and a machine running
	# behind does several physics steps per iteration: the macOS CI runner
	# checked the serve before the click had arrived.
	Input.parse_input_event(click)
	Input.flush_buffered_events()

func _clicks_accepted():
	"""Wait out the click-swallow window the game opens when a menu closes. It
	counts render frames, and a machine running behind renders once per several
	physics steps."""
	while game._swallow_click_frames > 0:
		await get_tree().process_frame

func _after_process():
	"""Wait until the game's _process has run. process_frame is emitted BEFORE
	the frame's _process calls, so one await is not enough."""
	await get_tree().process_frame
	await get_tree().process_frame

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
	await _clicks_accepted()
	_click_left(game.paddle.position.x)
	await _run_frames(3)
	_check("left click launches the ball",
		game.ball.is_active and not game.ball.is_parked,
		"is_active=%s is_parked=%s swallow=%d" % [game.ball.is_active, game.ball.is_parked,
			game._swallow_click_frames])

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

func _test_waits_count_play_time():
	print("[waits count play time]  (D-052: the same game every run)")
	# After a lost life the next ball is served 0.6 s of play later. That wait
	# ran on frame time, so it ended between two physics steps, wherever the
	# frames happened to fall: one step early in one run, one late in the
	# next, and from there the whole game differed. Counted in physics steps
	# it ends on the same step every time.
	game.lives = 3
	game.ball.is_active = false
	game.ball.is_parked = false
	game.ball.velocity = Vector2.ZERO
	await get_tree().physics_frame
	game.lose_life()   # returns at its wait
	var steps := 0
	while not game.ball.is_parked and steps < 200:
		await get_tree().physics_frame
		steps += 1
	var expected: int = roundi(0.6 * Engine.physics_ticks_per_second)
	_check("the serve after a lost life comes 0.6 s of play later, to the step",
		steps == expected, "%d physics steps, expected %d" % [steps, expected])
	game.lives = 3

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

class EngineErrors extends Logger:
	## Collects the errors the engine logs while it is installed.
	var lines: Array[String] = []
	var _lock := Mutex.new()
	func _log_error(function: String, _file: String, _line: int, code: String,
			rationale: String, _editor_notify: bool, _error_type: int,
			_script_backtraces: Array[ScriptBacktrace]) -> void:
		_lock.lock()
		lines.append("%s: %s" % [function, rationale if rationale != "" else code])
		_lock.unlock()
	func _log_message(_message: String, _error: bool) -> void:
		pass

func _test_split_ball_caught_on_contact():
	print("[split ball caught on contact]  (Combo and All New catch a capsule mid physics step)")
	# The straight-falling capsule is collected from the paddle contact
	# callback, inside the physics step. Split Ball then added its balls there,
	# and the physics server refused to set their shapes up, logging an error
	# for each (D-063). It only showed in a run whose timing let the capsule
	# reach the paddle.
	var PU = load("res://scripts/powerup.gd")
	game.powerup_manager.clear_all()
	game.ball.position = Vector2(320, 300)
	game.ball.is_parked = false
	game.ball.is_active = true
	game.ball.velocity = Vector2(0, -320)
	game.paddle.target_x = 320.0
	await get_tree().physics_frame
	var errors := EngineErrors.new()
	OS.add_logger(errors)
	var cap = PU.new()
	cap.setup(PU.Type.SPLIT_BALL)
	cap.position = Vector2(game.paddle.position.x, game.paddle.position.y - 40.0)
	cap.collected.connect(game.powerup_manager.activate_powerup)
	game.playfield.add_child(cap)
	for i in range(40):
		await get_tree().physics_frame
		if not is_instance_valid(cap):
			break
	await get_tree().physics_frame
	OS.remove_logger(errors)
	var extra: int = game.powerup_manager.extra_balls.size()
	_check("catching Split Ball adds its balls", extra >= 1, "%d extra balls" % extra)
	_check("and the engine logs no errors doing it", errors.lines.is_empty(),
		"%d: %s" % [errors.lines.size(), errors.lines.slice(0, 2)])
	game.powerup_manager.clear_all()
	await get_tree().physics_frame

	# The catch now completes after the step. A capsule cleared in that same
	# step (the ball lost, the board done) must stay cleared.
	var lives_before: int = game.lives
	var late = PU.new()
	late.setup(PU.Type.EXTRA_LIFE)
	late.position = Vector2(game.paddle.position.x, game.paddle.position.y - 200.0)
	late.collected.connect(game.powerup_manager.activate_powerup)
	game.playfield.add_child(late)
	await get_tree().physics_frame
	late._on_body_entered(game.paddle)
	game._clear_falling_powerups()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check("a capsule cleared as it is caught does not pay out",
		game.lives == lives_before and not is_instance_valid(late),
		"lives %d -> %d" % [lives_before, game.lives])

func _test_balls_pass_through_each_other():
	print("[balls pass through each other]  (two balls jammed against the top wall, found by tools/soak.gd)")
	# The original moves every ball on its own and never tests one ball
	# against another; a Split Ball twin starts exactly where its parent is.
	# Here every body shared one physics layer, so balls bounced off each
	# other, and a pair could jam against a wall for good (D-065).
	game.powerup_manager.clear_all()
	game.ball.position = Vector2(320, 300)
	game.ball.is_parked = false
	game.ball.is_active = true
	game.ball.velocity = Vector2(0, -320)
	game.powerup_manager.activate_powerup(load("res://scripts/powerup.gd").Type.SPLIT_BALL)
	await get_tree().physics_frame
	var a: Ball = game.ball
	var b: Ball = game.powerup_manager.extra_balls[0] if not game.powerup_manager.extra_balls.is_empty() else null
	_check("Split Ball made a second ball to test with", b != null)
	if b == null:
		return
	for x in game.powerup_manager.extra_balls.slice(1):
		x.is_active = false
		x.position = Vector2(600, 400)
	# Head on, in the open strip between the bricks and the paddle.
	var y: float = game.paddle.position.y - 60.0
	_fly(a, Vector2(200, y), Vector2(240, 0))
	_fly(b, Vector2(280, y), Vector2(-240, 0))
	for i in range(20):
		await get_tree().physics_frame
	_check("two balls on a collision course pass through each other",
		a.velocity.x > 0.0 and b.velocity.x < 0.0 and a.position.x > b.position.x + 40.0,
		"a %s %s, b %s %s" % [a.position, a.velocity, b.position, b.velocity])

	game.powerup_manager.clear_all()
	await get_tree().physics_frame

func _test_ball_beside_paddle_end():
	print("[ball beside the paddle's end]  (a ball frozen between the paddle and a wall, found by tools/soak.gd)")
	# The original returns a falling ball that touches the paddle anywhere,
	# its ends included. Here the sweep met the paddle's end but named the
	# wall the ball rested on, so a ball with no room to pass between the
	# paddle and a wall hung there frozen (D-066).
	game.powerup_manager.clear_all()
	var b: Ball = game.ball
	var saved_width: float = game.paddle.paddle_width
	var saved_lives: int = game.lives
	var frozen: Array = []
	var caught: Array = []
	for preset in [Rules.Preset.CLASSIC, Rules.Preset.COMBO, Rules.Preset.ALL_NEW]:
		Rules.apply_preset(preset)
		for side in [-1.0, 1.0]:
			# [gap from the wall, speed toward the paddle]: no room to pass, so
			# it touches; then 1 px of room, dropping straight down past it.
			for probe in [[Ball.RADIUS * 2.0, 300.0], [Ball.RADIUS * 2.0 + 1.0, 0.0]]:
				var gap: float = probe[0]
				# Park the paddle with its end `gap` px from the wall, and give
				# the physics server a few steps to put it there.
				game.paddle.paddle_width = 36.0
				var centre: float = gap + 18.0
				if side > 0.0:
					centre = Playfield.SIZE.x - centre
				b.is_active = false
				b.is_parked = false
				b.grab_enabled = false
				b.position = Vector2(320, 300)
				game.paddle.target_x = centre
				for i in range(4):
					await get_tree().physics_frame
				# The ball against the wall at paddle height, heading for the paddle.
				var wall_x: float = Ball.RADIUS if side < 0.0 else Playfield.SIZE.x - Ball.RADIUS
				_fly(b, Vector2(wall_x, game.paddle.position.y - 1.0), Vector2(-probe[1] * side, 120.0))
				for i in range(12):
					await get_tree().physics_frame
				var where := "%s gap %.0f %s: %s %s" % [Rules.Preset.keys()[preset], gap,
					"left" if side < 0.0 else "right", b.position, b.velocity]
				if probe[1] > 0.0:
					if not (b.is_active and b.position.y < game.paddle.position.y - 20.0):
						frozen.append(where)
				elif not (b.position.y > game.paddle.position.y + 10.0 and b.velocity.y > 0.0):
					caught.append(where)
				b.is_active = false
	Rules.apply_preset(Rules.Preset.ALL_NEW)
	game.paddle.paddle_width = saved_width
	game.lives = saved_lives
	_check("a falling ball touching the paddle's end is returned, even with a wall behind it",
		frozen.is_empty(), str(frozen))
	_check("a ball with room to pass the paddle's end still falls past it",
		caught.is_empty(), str(caught))
	b.position = Vector2(320, 300)
	_fly(b, Vector2(320, 300), Vector2(0, -320))
	await get_tree().physics_frame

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
	await _clicks_accepted()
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
	# As the game does for a new board: a capsule still falling, or caught in
	# this step and not yet collected, must not pay out on the fresh board.
	game._clear_falling_powerups()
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
	# Isolate from capsules. A capsule dropped by the FireBall pass could land
	# on the paddle during the Thru pass; a Split catch then put extra,
	# non-piercing balls into the test brick and the one-damage check failed
	# (4 -> 1) depending only on the RNG.
	var saved_drop: float = game.powerup_drop_chance
	var saved_classic_drop: float = game.classic_drop_chance
	game.powerup_drop_chance = 0.0
	game.classic_drop_chance = 0.0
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
	game.powerup_drop_chance = saved_drop
	game.classic_drop_chance = saved_classic_drop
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
	# The step length is fixed per main-loop iteration: finish this one, or a
	# machine running behind spends its remaining steps at the old rate.
	await get_tree().process_frame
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
	await get_tree().process_frame   # see _probe_free_flight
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
	Input.flush_buffered_events()
	await get_tree().physics_frame
	_check("game does not steal keys during initials entry",
		game.current_level == before_level and game.game_over_screen.is_entering_name)

	hs.clear_table()
	game.game_over_screen.is_entering_name = false
	game.game_over_screen.visible = false


# ============================================================ CLASSIC RULES
# Every expectation below is a number from the decompiled original
# (docs/DXBALL_REFERENCE.md, Addendum 3; docs/RULESETS.md).

func _classic_reset(cells: Dictionary = {}) -> void:
	"""Classic rules on a hand-built board: {Vector2i(col,row): board letter}."""
	Rules.apply_preset(Rules.Preset.CLASSIC)
	game.powerup_manager.clear_all()
	game._clear_falling_powerups()
	for b in _live_bricks():
		b.free()
	game.bricks_remaining = 0
	for cell in cells:
		BoardGen.spawn_brick(cell, cells[cell], game.bricks_container, game)
		if cells[cell] != "I":
			game.bricks_remaining += 1
	game.is_board_complete_flag = false
	game.is_game_over = false
	game.lives = 9
	game.score = 0
	game.classic_drop_chance = 0.0
	game._last_brick_timer = -1.0
	game.paddle.paddle_width = game.paddle.base_width()
	game.paddle.target_x = 320.0
	game.reset_ball()
	await get_tree().physics_frame
	await get_tree().physics_frame

func _brick_at(cell: Vector2i):
	for b in _live_bricks():
		if BoardGen.cell_of(b.position) == cell:
			return b
	return null

func _fly(b, pos: Vector2, vel: Vector2) -> void:
	b.is_parked = false
	b.is_active = true
	b.position = pos
	b.velocity = vel

func _test_rules_presets():
	print("[rules: presets]  (Classic, Combo, All New, Custom)")
	Rules.apply_preset(Rules.Preset.CLASSIC)
	var any_on := false
	for k in Rules.addon_keys():
		any_on = any_on or Rules.on(k)
	_check("Classic switches every addon off", not any_on)
	Rules.apply_preset(Rules.Preset.ALL_NEW)
	var all_on := true
	for k in Rules.addon_keys():
		all_on = all_on and Rules.on(k)
	_check("All New switches every addon on", all_on)
	Rules.apply_preset(Rules.Preset.COMBO)
	var combo_on: Array = []
	for k in Rules.addon_keys():
		if Rules.on(k):
			combo_on.append(k)
	combo_on.sort()
	var expected: Array = Rules.COMBO_ADDONS.duplicate()
	expected.sort()
	_check("Combo is the original plus english, smart drops, quick anti-stall",
		combo_on == expected, str(combo_on))
	Rules.set_addon("modern_scoring", true)
	_check("flipping one addon makes the mix Custom", Rules.preset == Rules.Preset.CUSTOM,
		Rules.preset_name())
	Rules.set_addon("modern_scoring", false)
	_check("flipping it back is recognised as Combo again", Rules.preset == Rules.Preset.COMBO,
		Rules.preset_name())

	# Persistence round trip, through the real settings path (stashed by the harness).
	Rules.set_addon("straight_capsules", true)
	var saved := Rules.snapshot()
	_check("settings save", Rules.save_settings())
	Rules.apply_preset(Rules.Preset.CLASSIC)
	Rules.load_settings()
	_check("settings load back exactly", Rules.snapshot() == saved and Rules.preset == Rules.Preset.CUSTOM,
		str(Rules.snapshot()))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Rules.SETTINGS_PATH))
	Rules.load_settings()
	_check("with the file gone the game plays Classic", Rules.preset == Rules.Preset.CLASSIC)

func _test_rules_screen():
	print("[rules: options screen]")
	var menu = game.main_menu
	_check("title menu has a rules screen", menu.options_panel != null)
	menu.open_options()
	_check("rules screen opens", menu.options_panel.visible)
	_check("every addon has a toggle", menu.addon_boxes.size() == Rules.ADDONS.size(),
		"%d toggles for %d addons" % [menu.addon_boxes.size(), Rules.ADDONS.size()])
	menu._on_preset_pressed(Rules.Preset.COMBO)
	_check("choosing Combo applies it", Rules.preset == Rules.Preset.COMBO)
	_check("toggles follow the preset",
		menu.addon_boxes["english_spin"].button_pressed \
			and not menu.addon_boxes["smooth_angles"].button_pressed)
	_check("the choice is saved", FileAccess.file_exists(Rules.SETTINGS_PATH))
	# A real toggle, through the CheckBox's own signal.
	menu.addon_boxes["modern_scoring"].button_pressed = true
	_check("ticking an addon applies it", Rules.on("modern_scoring"))
	_check("the screen then reports Custom", menu._rules_label.text.ends_with("Custom"),
		menu._rules_label.text)
	_check("no preset button stays lit for a Custom mix",
		not menu.preset_buttons[Rules.Preset.COMBO].button_pressed)
	menu.close_options()
	_check("rules screen closes", not menu.options_panel.visible)
	menu.visible = false

	# A new game must re-read the rules: the paddle is built before settings load.
	Rules.apply_preset(Rules.Preset.CLASSIC)
	game._on_menu_arcade()
	var classic_w: float = game.paddle.paddle_width
	Rules.apply_preset(Rules.Preset.ALL_NEW)
	game._on_menu_arcade()
	var modern_w: float = game.paddle.paddle_width
	_check("a new game starts at the rule set's paddle width (Classic 73, All New 60)",
		is_equal_approx(classic_w, 73.0) and is_equal_approx(modern_w, 60.0),
		"classic %.0f, all new %.0f" % [classic_w, modern_w])
	Rules.apply_preset(Rules.Preset.CLASSIC)

func _press(keycode: int):
	var key := InputEventKey.new()
	key.keycode = keycode
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()

func _test_music():
	print("[music]  (our own tunes; F5 next tune, F6 music off/on, as in the original)")
	var am = game.audio_manager
	_check("three tunes are loaded, each looping", am._music_streams.size() == 3 \
		and am._music_streams.all(func(t): return t.loop),
		"%d tunes" % am._music_streams.size())
	game._open_menu()
	await get_tree().process_frame
	_check("no music behind the title menu", not am.music_player.playing)
	game._close_menu()
	await get_tree().process_frame
	_check("music plays once a game is under way",
		am.music_player.playing and am.music_player.stream == am._music_streams[am.music_track])

	var before: int = am.music_track
	_press(KEY_F5)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("F5 moves to the next tune",
		am.music_track == (before + 1) % 3 and am.music_player.playing \
			and am.music_player.stream == am._music_streams[am.music_track],
		"tune %d -> %d" % [before, am.music_track])

	_press(KEY_F6)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("F6 switches the music off", not am.music_player.playing and not am.music_enabled)
	var cfg := ConfigFile.new()
	cfg.load(am.SETTINGS_PATH)
	_check("and the choice is saved", cfg.get_value("audio", "music", true) == false)
	Rules.save_settings()
	cfg = ConfigFile.new()
	cfg.load(am.SETTINGS_PATH)
	_check("saving the rules keeps it", cfg.get_value("audio", "music", true) == false \
		and cfg.has_section_key("addons", "english_spin"))

	_press(KEY_F6)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("F6 again brings it back", am.music_player.playing and am.music_enabled)
	_press(KEY_F7)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("F7 silences the sound effects, but not the music",
		not am.effects_enabled and am.paddle_hit_player.volume_db <= -60.0 \
			and am.music_player.playing)
	_press(KEY_F7)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("F7 again brings them back", am.effects_enabled and am.paddle_hit_player.volume_db == 0.0)

	get_tree().paused = true
	await get_tree().process_frame
	_check("pausing holds the music", am.music_player.stream_paused)
	get_tree().paused = false
	await get_tree().process_frame
	_check("unpausing lets it go on", not am.music_player.stream_paused)
	# The browser build restarts a sound on a new Web Audio source each time it
	# is told "not paused", so saying it every frame piled sources up until iOS
	# Safari killed the page (D-062). The engine now says it once per pause.
	_check("nothing re-sends the pause to the music every frame",
		not am.is_processing() and am.music_player.process_mode == Node.PROCESS_MODE_PAUSABLE)

	get_tree().paused = true
	await get_tree().process_frame
	before = am.music_track
	_press(KEY_F5)
	await get_tree().process_frame
	await get_tree().process_frame
	_check("a tune picked at the pause screen waits for play to resume",
		am.music_track == (before + 1) % 3 and am.music_player.stream_paused)
	get_tree().paused = false
	await get_tree().process_frame
	_check("and plays once it does",
		am.music_player.playing and not am.music_player.stream_paused)

func _test_board_editor():
	print("[board editor]  (the original shipped one; Ctrl-F1 at the title)")
	var menu = game.main_menu
	var gen = game.board_generator
	game._open_menu()
	await get_tree().process_frame
	var ctrl_f1 := InputEventKey.new()
	ctrl_f1.keycode = KEY_F1
	ctrl_f1.ctrl_pressed = true
	ctrl_f1.pressed = true
	Input.parse_input_event(ctrl_f1)
	Input.flush_buffered_events()
	await get_tree().process_frame
	await get_tree().process_frame
	var ed = menu.editor
	_check("Ctrl-F1 at the title opens the board editor", menu.editor_open())
	_check("it edits every board in the campaign", ed.boards.size() == gen.board_count(),
		"%d of %d" % [ed.boards.size(), gen.board_count()])
	# A zero-size Control draws nothing behind it and receives no clicks.
	_check("the editor covers the whole screen, so it can be clicked",
		ed.size == Vector2(640, 480) and menu.get_child(1).size == Vector2(640, 480),
		"editor %s, title effects %s" % [ed.size, menu.get_child(1).size])

	_press(KEY_3)
	await get_tree().process_frame
	_check("number keys pick the brick (3 = explosive)", ed.PALETTE[ed.brush][0] == "E")
	ed.select_board(0)
	var target := Vector2i(0, 12)
	_check("the editor paints on the real grid",
		ed.cell_at(BoardGen.cell_center(target)) == target)
	ed.paint(target, "E")
	_check("painting changes the board and marks it unsaved",
		ed.letter_at(target) == "E" and ed.dirty)

	# Steel all round a brick: the editor must warn that it cannot be reached.
	var walled := Vector2i(10, 11)
	ed.paint(walled, "S")
	for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
		ed.paint(walled + d, "I")
	_check("it warns when a brick is walled in", ed.walled_in() >= 1 \
		and ed._status.text.contains("never be reached"), ed._status.text)
	for d in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
		ed.paint(walled + d, ".")
	ed.paint(walled, ".")

	var saved: bool = ed.save()
	_check("saving writes the player's board set and plays from it",
		saved and FileAccess.file_exists(gen.USER_BOARD_PATH) and gen.using_custom)
	var reloaded = load("res://scripts/board_generator.gd").new()
	add_child(reloaded)
	await get_tree().process_frame
	var row: String = reloaded.get_board_for_level(1)["rows"][12]
	_check("the edit survives a reload", reloaded.using_custom and row.length() > 0 \
		and row[0] == "E", "row 13 = '%s'" % row)
	reloaded.queue_free()

	ed.play_current()
	await get_tree().process_frame
	await get_tree().physics_frame
	_check("Play starts that board", not game.awaiting_menu and game.current_level == 1 \
		and _brick_at(target) != null and _brick_at(target).brick_type == "explosive")

	game._open_menu()
	menu.open_editor()
	ed.reset_to_originals()
	_check("Originals asks twice before discarding edits", gen.using_custom)
	ed.reset_to_originals()
	_check("and then restores the shipped boards",
		not gen.using_custom and not FileAccess.file_exists(gen.USER_BOARD_PATH) \
			and ed.letter_at(target) != "E")
	ed.close()
	game._on_menu_arcade()
	await get_tree().physics_frame

func _test_classic_ball():
	print("[classic: ball]  (8 fixed angles, integer speed levels, 60 fps whole pixels)")
	# Golden vectors: these three are the original's own recorded velocities.
	_check("75 deg at level 5 is (1,-4) px/frame", Ball.classic_velocity(75.0, 5) == Vector2(60, -240),
		str(Ball.classic_velocity(75.0, 5)))
	_check("105 deg at level 5 is (-1,-4) px/frame", Ball.classic_velocity(105.0, 5) == Vector2(-60, -240),
		str(Ball.classic_velocity(105.0, 5)))
	_check("135 deg at level 5 is (-4,-3) px/frame", Ball.classic_velocity(135.0, 5) == Vector2(-240, -180),
		str(Ball.classic_velocity(135.0, 5)))
	_check("45 deg at level 9 is (7,-6) px/frame", Ball.classic_velocity(45.0, 9) == Vector2(420, -360),
		str(Ball.classic_velocity(45.0, 9)))

	await _classic_reset()
	var b = game.ball
	_check("a fresh ball rests just right of centre", is_equal_approx(b.park_offset_x, Ball.RADIUS),
		"offset %.1f" % b.park_offset_x)
	game.launch_ball()
	# Assert the angle as well as the vector: at level 5 several angles
	# truncate to the same (1,-4), so the vector alone let a wrong zone pass.
	_check("every classic serve leaves at 75 degrees, up and right",
		b.classic_angle == 75.0 and b.velocity == Vector2(60, -240),
		"%.0f deg %s" % [b.classic_angle, b.velocity])

	# Each of the 8 zones, mid-zone, on a 60 px paddle centred at 320.
	var zones := [[0.03, 150.0], [0.12, 135.0], [0.3, 120.0], [0.45, 105.0],
		[0.55, 75.0], [0.7, 60.0], [0.86, 45.0], [0.97, 30.0]]
	var wrong: Array = []
	for z in zones:
		b.reset_position(320.0)
		b.position.x = 290.0 + z[0] * 60.0
		b.launch(320.0, 900.0, 0.0, 60.0)   # a fast-moving paddle: no english in Classic
		if b.classic_angle != z[1] or b.velocity != Ball.classic_velocity(z[1], 5):
			wrong.append("%.2f->%.0f %s" % [z[0], b.classic_angle, b.velocity])
	_check("the paddle has 8 fixed return angles, unaffected by paddle motion",
		wrong.is_empty(), str(wrong))

	# Ramp: a paddle touch raises the level once the ball has struck walls or
	# bricks more than 40 times since the last raise.
	b.classic_level = 5
	b.bounce_count = 40
	_fly(b, Vector2(game.paddle.position.x + 3.0, game.paddle.position.y - 30.0), Vector2(0, 240))
	for i in range(30):
		await get_tree().physics_frame
		if b.velocity.y < 0.0:
			break
	_check("40 strikes is not yet enough to speed up", b.classic_level == 5,
		"level %d" % b.classic_level)
	b.bounce_count = 41
	_fly(b, Vector2(game.paddle.position.x + 3.0, game.paddle.position.y - 30.0), Vector2(0, 240))
	for i in range(30):
		await get_tree().physics_frame
		if b.velocity.y < 0.0:
			break
	_check("the 41st strike speeds the ball up one level at the paddle",
		b.classic_level == 6 and b.bounce_count == 0 \
			and b.velocity == Ball.classic_velocity(b.classic_angle, 6),
		"level %d, count %d, v=%s" % [b.classic_level, b.bounce_count, b.velocity])
	b.classic_level = 9
	b.bounce_count = 99
	_fly(b, Vector2(game.paddle.position.x + 3.0, game.paddle.position.y - 30.0), Vector2(0, 240))
	for i in range(30):
		await get_tree().physics_frame
		if b.velocity.y < 0.0:
			break
	_check("level 9 is the top speed", b.classic_level == 9, "level %d" % b.classic_level)

	# Bounces only flip signs: the whole-pixel components survive exactly.
	b.classic_level = 5
	_fly(b, Vector2(600.0, 200.0), Vector2(240, -180))
	for i in range(30):
		await get_tree().physics_frame
		if b.velocity.x < 0.0:
			break
	_check("a wall bounce keeps the exact speed", b.velocity == Vector2(-240, -180), str(b.velocity))

	await _classic_reset({Vector2i(6, 6): "I", Vector2i(0, 0): "S"})
	b = game.ball
	var brick_pos: Vector2 = BoardGen.cell_center(Vector2i(6, 6))
	_fly(b, Vector2(brick_pos.x, brick_pos.y + 60.0), Vector2(60, -240))
	for i in range(30):
		await get_tree().physics_frame
		if b.velocity.y > 0.0:
			break
	_check("a brick bounce keeps the exact speed", b.velocity == Vector2(60, 240), str(b.velocity))

	# Grab keeps the speed level through the release.
	await _classic_reset()
	b = game.ball
	game.powerup_manager.activate_powerup(PU.Type.GRAB_PADDLE)
	b.classic_level = 8
	_fly(b, Vector2(game.paddle.position.x + 10.0, game.paddle.position.y - 30.0), Vector2(0, 240))
	for i in range(30):
		await get_tree().physics_frame
		if b.is_parked:
			break
	_check("classic grab catches the ball", b.is_parked)
	game.launch_ball()
	_check("a grabbed ball keeps its speed level when released",
		b.classic_level == 8 and b.velocity == Ball.classic_velocity(b.classic_angle, 8),
		"level %d, v=%s" % [b.classic_level, b.velocity])

func _test_classic_powerups():
	print("[classic: power-ups]  (no timers, stepwise paddle, Split doubles every ball)")
	await _classic_reset({Vector2i(0, 0): "S"})
	var pm = game.powerup_manager
	var T = PU.Type

	pm.activate_powerup(T.GRAB_PADDLE)
	_check("classic effects have no timer", is_inf(pm.effect_timers.get(T.GRAB_PADDLE, 0.0)))
	pm._physics_process(10000.0)
	_check("a classic effect is still on after any amount of time",
		pm.is_active(T.GRAB_PADDLE) and game.ball.grab_enabled)
	pm.clear_all()

	var widths: Array = []
	for t in [T.EXPAND_PADDLE, T.EXPAND_PADDLE, T.EXPAND_PADDLE, T.EXPAND_PADDLE,
			T.SHRINK_PADDLE, T.SHRINK_PADDLE, T.SHRINK_PADDLE, T.SHRINK_PADDLE,
			T.EXPAND_PADDLE, T.SUPER_SHRINK]:
		pm.activate_powerup(t)
		widths.append(int(game.paddle.paddle_width))
	_check("paddle steps by one 73 px base width, max four, shrink halves at base",
		widths == [146, 219, 292, 292, 219, 146, 73, 36, 73, 36], str(widths))
	pm.clear_all()
	_check("clearing effects restores the classic base width",
		is_equal_approx(game.paddle.paddle_width, 73.0), "%.0f" % game.paddle.paddle_width)

	await _classic_reset({Vector2i(0, 0): "S"})
	var b = game.ball
	_fly(b, Vector2(320, 300), Ball.classic_velocity(75.0, 5))
	b.classic_angle = 75.0
	pm.activate_powerup(T.SLOW_BALL)
	_check("Slow sets level 4 and keeps the heading", b.classic_level == 4 \
		and b.velocity == Ball.classic_velocity(75.0, 4), "level %d v=%s" % [b.classic_level, b.velocity])
	pm.activate_powerup(T.FAST_BALL)
	_check("Fast adds two levels", b.classic_level == 6 and b.velocity == Ball.classic_velocity(75.0, 6),
		"level %d v=%s" % [b.classic_level, b.velocity])
	pm.activate_powerup(T.FAST_BALL)
	pm.activate_powerup(T.FAST_BALL)
	_check("Fast stops at level 9", b.classic_level == 9, "level %d" % b.classic_level)

	pm.activate_powerup(T.SPLIT_BALL)
	var balls: Array = pm.all_balls()
	_check("Split gives every ball a twin", balls.size() == 2, "%d balls" % balls.size())
	if balls.size() == 2:
		_check("the twin flies the mirror direction",
			balls[1].velocity == Vector2(-balls[0].velocity.x, balls[0].velocity.y),
			"%s vs %s" % [balls[0].velocity, balls[1].velocity])
	pm.activate_powerup(T.SPLIT_BALL)
	_check("Split again doubles again", pm.all_balls().size() == 4, "%d balls" % pm.all_balls().size())
	pm.clear_all()
	await get_tree().physics_frame

	pm.activate_powerup(T.SHOOTING_PADDLE)
	pm.activate_powerup(T.GRAB_PADDLE)
	pm.activate_powerup(T.THRU_BRICK)
	var lives0: int = game.lives
	pm.activate_powerup(T.EXTRA_LIFE)
	_check("Extra Life adds a life", game.lives == lives0 + 1)
	_check("Extra Life also disarms Guns, Grab and Thru (original quirk)",
		not game.paddle.guns_active and not game.ball.grab_enabled \
			and not game.ball.classic_thru and not game.paddle.bullets_pierce)
	game.lives = game.MAX_LIVES
	pm.activate_powerup(T.EXTRA_LIFE)
	_check("lives stop at 20", game.lives == 20, "%d" % game.lives)

	# Guns: one volley per click, never more than 6 bullets up.
	pm.activate_powerup(T.SHOOTING_PADDLE)
	for i in range(5):
		game.paddle.try_fire()
	_check("no more than 6 bullets in the air", game.paddle.bullets_in_air() == 6,
		"%d bullets" % game.paddle.bullets_in_air())
	game._clear_falling_powerups()
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check("clearing removes bullets fired the same frame (deferred adds)",
		_count_group("bullet") == 0 and game.paddle.bullets_in_air() == 0,
		"%d bullets survived" % _count_group("bullet"))
	game.reset_ball()
	await get_tree().physics_frame
	await _clicks_accepted()
	_click_left(game.paddle.position.x)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check("a classic click serves AND fires", game.ball.is_active and _count_group("bullet") == 2,
		"active=%s bullets=%d" % [game.ball.is_active, _count_group("bullet")])
	pm.clear_all()
	game._clear_falling_powerups()

func _test_classic_board_powerups():
	print("[classic: board power-ups]  (Zap softens, Multiply spreads, blasts take everything)")
	var T = PU.Type
	var pm = game.powerup_manager
	await _classic_reset({Vector2i(1, 1): "I", Vector2i(2, 1): "M", Vector2i(3, 1): "S"})
	pm.activate_powerup(T.ZAP_BRICKS)
	var solid = _brick_at(Vector2i(1, 1))
	var multi = _brick_at(Vector2i(2, 1))
	_check("Zap turns indestructible bricks breakable", solid != null and solid.brick_type == "standard")
	_check("Zap takes multi-hit bricks to their last hit", multi != null and multi.health == 1)
	_check("softened bricks now count toward the clear", game.bricks_remaining == 3,
		"%d remaining" % game.bricks_remaining)

	await _classic_reset({Vector2i(5, 5): "E", Vector2i(0, 0): "S"})
	pm.activate_powerup(T.MULTIPLY_EXPLODING)
	var grown := 0
	for c in [Vector2i(4, 5), Vector2i(6, 5), Vector2i(5, 4), Vector2i(5, 6)]:
		var n = _brick_at(c)
		if n != null and n.brick_type == "explosive":
			grown += 1
	_check("Multiply turns all four neighbours explosive, empty cells included", grown == 4,
		"%d of 4" % grown)
	_check("new charges count toward the clear", game.bricks_remaining == 6,
		"%d remaining" % game.bricks_remaining)

	var ring := {Vector2i(5, 5): "E", Vector2i(5, 4): "I", Vector2i(0, 0): "S"}
	for c in [Vector2i(4, 4), Vector2i(6, 4), Vector2i(4, 5), Vector2i(6, 5),
			Vector2i(4, 6), Vector2i(5, 6), Vector2i(6, 6)]:
		ring[c] = "S"
	await _classic_reset(ring)
	game.set_off_exploding()   # directly: catching it would add the +100 catch bonus
	for i in range(12):        # classic blasts land a few frames apart
		await get_tree().physics_frame
	_check("a blast takes all eight neighbours, indestructible included",
		_live_bricks().size() == 1 and _brick_at(Vector2i(0, 0)) != null,
		"%d bricks left" % _live_bricks().size())
	_check("set-off scores 4 for the hit, 4 per blast", game.score == 40, "score %d" % game.score)

	await _classic_reset({Vector2i(6, 6): "I", Vector2i(0, 0): "S"})
	pm.activate_powerup(T.FIREBALL)
	var b = game.ball
	var at: Vector2 = BoardGen.cell_center(Vector2i(6, 6))
	_fly(b, Vector2(at.x, at.y + 60.0), Vector2(60, -240))
	for i in range(30):
		await get_tree().physics_frame
		if b.velocity.y > 0.0:
			break
	_check("Fireball blows up even an indestructible brick", _brick_at(Vector2i(6, 6)) == null)
	_check("Fireball still bounces", b.velocity.y > 0.0, str(b.velocity))
	_check("the count survives the ignite-then-blast", game.bricks_remaining == 1,
		"%d remaining" % game.bricks_remaining)

	await _classic_reset({Vector2i(6, 6): "I", Vector2i(0, 0): "S"})
	pm.activate_powerup(T.THRU_BRICK)
	b = game.ball
	_fly(b, Vector2(at.x, at.y + 60.0), Vector2(60, -240))
	for i in range(30):
		await get_tree().physics_frame
		if b.position.y < at.y - 20.0:
			break
	_check("Thru goes through an indestructible brick and destroys it",
		_brick_at(Vector2i(6, 6)) == null and b.velocity == Vector2(60, -240), str(b.velocity))

	await _classic_reset({Vector2i(0, 0): "S", Vector2i(0, 1): "S", Vector2i(3, 5): "S"})
	pm.activate_powerup(T.FALLING_BRICKS)
	var y0: float = _brick_at(Vector2i(3, 5)).position.y
	game._on_paddle_hit(320.0)
	var moved = _brick_at(Vector2i(3, 6))
	_check("Falling Bricks drops the field one row per paddle touch",
		moved != null and is_equal_approx(moved.position.y, y0 + BoardGen.BRICK_H))
	for i in range(30):
		game._on_paddle_hit(320.0)
	var deepest := 0
	var lowest_y := 0.0
	for br in _live_bricks():
		deepest = maxi(deepest, BoardGen.cell_of(br.position).y)
		lowest_y = maxf(lowest_y, br.position.y)
	_check("the grid floor stops Falling Bricks (D-041)",
		deepest == BoardGen.GRID_ROWS - 1 and lowest_y < game.paddle.position.y - 60.0,
		"deepest row %d at y=%.0f, paddle at %.0f" % [deepest, lowest_y, game.paddle.position.y])
	_check("a stack lands as a stack", _brick_at(Vector2i(0, BoardGen.GRID_ROWS - 2)) != null)
	pm.activate_powerup(T.ZAP_BRICKS)
	_check("Zap also stops Falling Bricks", not game.falling_bricks_active)
	pm.clear_all()

func _test_classic_drops():
	print("[classic: capsules]  (1 in 5, one at a time, the original's odds and flight)")
	var T = PU.Type
	await _classic_reset({Vector2i(0, 0): "S"})
	var counts := {}
	var n := 19000
	for i in range(n):
		var k: int = game.classic_drop_kind()
		counts[k] = counts.get(k, 0) + 1
	_check("every one of the 18 capsules can drop", counts.size() == 18, "%d kinds" % counts.size())
	var expand: int = counts.get(T.EXPAND_PADDLE, 0)
	var kill: int = counts.get(T.KILL_PADDLE, 0)
	var life: int = counts.get(T.EXTRA_LIFE, 0)
	var warp: int = counts.get(T.LEVEL_WARP, 0)
	var slow: int = counts.get(T.SLOW_BALL, 0)
	_check("Expand has two slots of 19", absf(expand - 2000.0) < 300.0, "%d of %d" % [expand, n])
	_check("Kill Paddle is the commonest (2.6 in 19)", absf(kill - 2600.0) < 330.0 and kill > expand,
		"%d of %d" % [kill, n])
	_check("Extra Life and Level Warp are about 1 in 95", life > 120 and life < 300 and warp > 120 and warp < 300,
		"life %d warp %d of %d" % [life, warp, n])
	_check("an ordinary capsule is 1 in 19", absf(slow - 1000.0) < 200.0, "%d of %d" % [slow, n])

	var row := {}
	for c in range(8):
		row[Vector2i(c, 3)] = "S"
	await _classic_reset(row)
	game.classic_drop_chance = 1.0
	for c in range(4):
		var br = _brick_at(Vector2i(c, 3))
		br.last_hit_by = br.Hit.BALL
		br.hit_level = 5
		br.hit_velocity = Vector2(60, -240)
		br.take_damage(1)
	await get_tree().physics_frame
	_check("only one capsule falls at a time", game.capsules_in_play() == 1,
		"%d in play" % game.capsules_in_play())

	var probe = _brick_at(Vector2i(6, 3))
	probe.last_hit_by = probe.Hit.BALL
	probe.hit_velocity = Vector2(60, -240)
	_check("a capsule leaves a ball hit with the ball's dx and half its dy",
		game.classic_capsule_velocity(probe) == Vector2(60, -120),
		str(game.classic_capsule_velocity(probe)))
	probe.last_hit_by = probe.Hit.EXPLOSION
	var blast: Vector2 = game.classic_capsule_velocity(probe)
	_check("a blast pops its capsule upward", blast.y == -120.0 and absf(blast.x) <= 120.0, str(blast))

	var cap = PU.new()
	cap.setup(T.SLOW_BALL)
	cap.position = Vector2(200, 200)
	cap.launch(Vector2(60, -120))
	game.playfield.add_child(cap)
	var top := 200.0
	var x0 := 200.0
	for i in range(80):
		await get_tree().physics_frame
		if not is_instance_valid(cap):
			break
		top = minf(top, cap.position.y)
	_check("a classic capsule rises, then gravity brings it down",
		top < 190.0 and is_instance_valid(cap) and cap.position.y > top + 20.0 and cap.position.x > x0 + 40.0,
		"top %.0f" % top)
	if is_instance_valid(cap):
		cap.queue_free()

	game._drop_powerup(Vector2(320, 150), T.SLOW_BALL, null)
	var before: int = game.capsules_in_play()
	game.lose_life()
	_check("losing a life clears falling capsules", before >= 1 and game.capsules_in_play() == 0,
		"%d -> %d" % [before, game.capsules_in_play()])
	await _run_frames(50)

func _test_classic_scoring():
	print("[classic: scoring]  (2 x speed level per hit, 4 per bullet or blast, no clear bonus)")
	await _classic_reset({Vector2i(1, 1): "S", Vector2i(2, 1): "S", Vector2i(3, 1): "M",
		Vector2i(5, 5): "E", Vector2i(4, 5): "S", Vector2i(6, 5): "S", Vector2i(0, 9): "S"})
	var H = load("res://scripts/brick.gd").Hit
	var hit := func(cell: Vector2i, by: int, level: int):
		var br = _brick_at(cell)
		br.last_hit_by = by
		br.hit_level = level
		br.take_damage(1)

	hit.call(Vector2i(1, 1), H.BALL, 5)
	_check("a level-5 ball scores 10 a brick", game.score == 10, "score %d" % game.score)
	hit.call(Vector2i(2, 1), H.BALL, 9)
	_check("a level-9 ball scores 18", game.score == 28, "score %d" % game.score)
	game.score = 0
	hit.call(Vector2i(3, 1), H.BALL, 5)
	hit.call(Vector2i(3, 1), H.BALL, 5)
	hit.call(Vector2i(3, 1), H.BULLET, 5)
	_check("every hit on a multi-hit brick scores (10 + 10 + bullet 4)", game.score == 24,
		"score %d" % game.score)
	game.score = 0
	hit.call(Vector2i(5, 5), H.BALL, 5)
	for i in range(12):        # let the blast reach its neighbours
		await get_tree().physics_frame
	_check("an explosive scores the hit, its blast, and 4 per neighbour (10+4+4+4)",
		game.score == 22, "score %d" % game.score)

	game.score = 0
	hit.call(Vector2i(0, 9), H.BALL, 5)
	_check("clearing a board adds no bonus in Classic", game.score == 10, "score %d" % game.score)
	_check("the board did clear", game.is_board_complete_flag)
	game.is_board_complete_flag = false   # cancels the pending transition

func _test_original_brick_types():
	print("[original brick types]  (invisible bricks; bricks that harden when hit)")
	await _classic_reset({Vector2i(2, 2): "V", Vector2i(4, 2): "R", Vector2i(0, 9): "S"})
	var H = load("res://scripts/brick.gd").Hit
	var hidden = _brick_at(Vector2i(2, 2))
	var hard = _brick_at(Vector2i(4, 2))
	_check("all three count toward the clear", game.bricks_remaining == 3,
		"%d remaining" % game.bricks_remaining)
	_check("an invisible brick is not drawn", hidden != null and not hidden.visible)

	# The ball must still bounce off a brick it cannot see.
	var b = game.ball
	var at: Vector2 = BoardGen.cell_center(Vector2i(2, 2))
	_fly(b, Vector2(at.x, at.y + 60.0), Vector2(60, -240))
	for i in range(30):
		await get_tree().physics_frame
		if b.velocity.y > 0.0:
			break
	_check("the ball bounces off an invisible brick", b.velocity.y > 0.0, str(b.velocity))
	_check("its first hit reveals it as an ordinary brick, without destroying it",
		is_instance_valid(hidden) and not hidden.is_destroyed and hidden.visible \
			and hidden.brick_type == "standard")
	_check("the reveal scores like any hit (2 x level 5)", game.score == 10, "score %d" % game.score)
	_check("revealing does not clear it", game.bricks_remaining == 3,
		"%d remaining" % game.bricks_remaining)
	b.is_active = false

	game.score = 0
	hard.last_hit_by = H.BALL
	hard.hit_level = 5
	hard.take_damage(1)
	_check("a hardening brick's first hit turns it to steel",
		not hard.is_destroyed and hard.is_indestructible())
	_check("hardening counts as clearing it, and scores the hit",
		game.bricks_remaining == 2 and game.score == 10,
		"%d remaining, score %d" % [game.bricks_remaining, game.score])
	hard.take_damage(1)
	_check("once steel it shrugs off further hits", not hard.is_destroyed)

	await _classic_reset({Vector2i(2, 2): "V", Vector2i(4, 2): "R", Vector2i(0, 9): "S"})
	game.soften_bricks()
	var shown = _brick_at(Vector2i(2, 2))
	var softened = _brick_at(Vector2i(4, 2))
	_check("Zap reveals invisible bricks", shown != null and shown.visible \
		and shown.brick_type == "standard")
	_check("Zap turns hardening bricks ordinary", softened != null \
		and softened.brick_type == "standard")

	await _classic_reset({Vector2i(4, 2): "R", Vector2i(0, 9): "S"})
	game.powerup_manager.activate_powerup(PU.Type.THRU_BRICK)
	at = BoardGen.cell_center(Vector2i(4, 2))
	_fly(game.ball, Vector2(at.x, at.y + 60.0), Vector2(60, -240))
	for i in range(30):
		await get_tree().physics_frame
		if game.ball.position.y < at.y - 20.0:
			break
	_check("Thru destroys a hardening brick before it can harden",
		_brick_at(Vector2i(4, 2)) == null and game.bricks_remaining == 1,
		"%d remaining" % game.bricks_remaining)
	game.powerup_manager.clear_all()

	# Thru rolls no capsule for a brick it smashes early, as in the original.
	await _classic_reset({Vector2i(3, 2): "M", Vector2i(8, 2): "S", Vector2i(0, 9): "S"})
	game.classic_drop_chance = 1.0
	game.powerup_manager.activate_powerup(PU.Type.THRU_BRICK)
	var tough = _brick_at(Vector2i(3, 2))
	tough.last_hit_by = H.BALL
	tough.smash()
	await get_tree().physics_frame
	var after_tough: int = game.capsules_in_play()
	var plain = _brick_at(Vector2i(8, 2))
	plain.last_hit_by = H.BALL
	plain.smash()
	await get_tree().physics_frame
	_check("Thru rolls no capsule for a multi-hit brick it smashes early; an ordinary one can",
		after_tough == 0 and game.capsules_in_play() == 1,
		"after multi-hit %d, after ordinary %d" % [after_tough, game.capsules_in_play()])
	game.powerup_manager.clear_all()
	game._clear_falling_powerups()

	# The board completes when its last brick hardens.
	await _classic_reset({Vector2i(4, 2): "R"})
	var last = _brick_at(Vector2i(4, 2))
	last.last_hit_by = H.BALL
	last.take_damage(1)
	_check("hardening the last brick clears the board", game.is_board_complete_flag)
	game.is_board_complete_flag = false   # cancels the pending transition

func _test_classic_finish_details():
	print("[classic: details]  (blast steps, catch box, fireball look, fuse hum)")
	var H = load("res://scripts/brick.gd").Hit
	await _classic_reset({Vector2i(5, 5): "E", Vector2i(6, 5): "E", Vector2i(7, 5): "S",
		Vector2i(0, 0): "S"})
	var first = _brick_at(Vector2i(5, 5))
	first.last_hit_by = H.BALL
	first.take_damage(1)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var after_2 := _brick_at(Vector2i(6, 5)) != null
	for i in range(4):
		await get_tree().physics_frame
	var after_6 := [_brick_at(Vector2i(6, 5)) != null, _brick_at(Vector2i(7, 5)) != null]
	for i in range(8):
		await get_tree().physics_frame
	var after_14 := _brick_at(Vector2i(7, 5)) != null
	_check("a blast chain spreads a step every few frames, not all at once",
		after_2 and not after_6[0] and after_6[1] and not after_14,
		"neighbour alive at 2 frames=%s; at 6 frames neighbour=%s next=%s; next at 14=%s"
			% [after_2, after_6[0], after_6[1], after_14])

	# Catch box: the paddle minus 5 px at each end.
	await _classic_reset({Vector2i(0, 0): "S"})
	game.ball.is_parked = false
	game.ball.is_active = false
	var p = game.paddle
	await get_tree().physics_frame
	var half: float = p.paddle_width / 2.0
	var results := []
	for offset in [half + 12.0, half - 2.0]:   # grazing the end / inside the box
		var lives0: int = game.lives
		var cap = PU.new()
		cap.setup(PU.Type.EXTRA_LIFE)
		cap.position = Vector2(p.position.x + offset, p.position.y - 40.0)
		cap.launch(Vector2(0, 120))
		cap.collected.connect(game.powerup_manager.activate_powerup)
		game.playfield.add_child(cap)
		for i in range(60):
			await get_tree().physics_frame
			if not is_instance_valid(cap):
				break
		results.append(game.lives > lives0)
		if is_instance_valid(cap):
			cap.queue_free()
	_check("a capsule grazing the paddle's last 5 px is not caught; one inside is",
		results == [false, true], "graze caught=%s, inside caught=%s" % results)

	game.powerup_manager.activate_powerup(PU.Type.FIREBALL)
	var b = game.ball
	_check("a fireball looks like fire and trails flame",
		b._disc.color == Ball.FIRE_LIGHT and b._flames.emitting)
	game.powerup_manager.clear_all()
	_check("and looks normal again once the effect ends",
		b._disc.color == Ball.BALL_LIGHT and not b._flames.emitting)

	# The fuse hum fades in as the last brick's fuse burns down.
	await _classic_reset({Vector2i(1, 1): "S"})
	for i in range(4):
		await get_tree().physics_frame
	await _after_process()   # the hum is updated in _process
	var am = game.audio_manager
	var quiet: float = am.voltage_player.volume_db
	_check("one brick left: the fuse hums", am.is_voltage_playing(), "%.1f dB" % quiet)
	var hum = am.voltage_player.get_stream_playback()
	get_tree().paused = true
	await _after_process()
	_check("pausing holds the hum", am.voltage_player.stream_paused)
	get_tree().paused = false
	await _after_process()
	_check("and it hums on where it was when play resumes",
		am.is_voltage_playing() and not am.voltage_player.stream_paused \
			and am.voltage_player.get_stream_playback() == hum)
	get_tree().paused = true
	await _after_process()
	am.stop_voltage()
	_check("a held hum can still be silenced",
		not am.voltage_player.stream_paused and not am.is_voltage_playing())
	get_tree().paused = false
	await _after_process()   # the fuse still burns: the hum starts afresh
	game._last_brick_timer = game._last_brick_fuse * 0.1
	for i in range(2):
		await get_tree().physics_frame
	await _after_process()
	var loud: float = am.voltage_player.volume_db
	_check("the hum grows louder as the fuse burns down", loud > quiet + 20.0,
		"%.1f dB -> %.1f dB" % [quiet, loud])
	game._last_brick_timer = 0.001
	for i in range(3):
		await get_tree().physics_frame
	await _after_process()
	_check("the strike silences it", not am.is_voltage_playing(),
		"bricks %d, fuse %.2f s, board complete %s" % [game.bricks_remaining,
			game._last_brick_timer, game.is_board_complete_flag])
	game.is_board_complete_flag = false

func _test_classic_antistall():
	print("[classic: anti-stall]  (last brick: lightning after 40-60 s; 300 strikes: zap)")
	await _classic_reset({Vector2i(1, 1): "S", Vector2i(2, 1): "S"})
	await get_tree().physics_frame
	_check("no fuse while two bricks remain", game._last_brick_timer < 0.0)
	var br = _brick_at(Vector2i(2, 1))
	br.last_hit_by = br.Hit.BALL
	br.take_damage(1)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check("one brick left lights a 40-60 s fuse",
		game._last_brick_timer >= 40.0 and game._last_brick_timer <= 60.0,
		"%.1f s" % game._last_brick_timer)
	game.score = 0
	game._last_brick_timer = 0.001
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check("when it burns down, lightning takes the last brick", _brick_at(Vector2i(1, 1)) == null)
	_check("lightning scores like a blast (4)", game.score == 4, "score %d" % game.score)
	game.is_board_complete_flag = false

	await _classic_reset({Vector2i(1, 1): "I", Vector2i(2, 1): "S"})
	var b = game.ball
	b.stall_bounces = 300
	_fly(b, Vector2(600.0, 300.0), Vector2(240, 180))
	for i in range(20):
		await get_tree().physics_frame
		if b.velocity.x < 0.0:
			break
	var solid = _brick_at(Vector2i(1, 1))
	_check("300 strikes without the paddle zaps the board",
		solid != null and solid.brick_type == "standard" and game.bricks_remaining == 2,
		"type %s, %d remaining" % [solid.brick_type if solid else "-", game.bricks_remaining])

func _test_falling_bricks_floor():
	print("[falling bricks: remixed rules also stop at the floor]  (D-041)")
	await _classic_reset({Vector2i(4, 0): "S", Vector2i(4, 1): "S", Vector2i(4, 3): "S"})
	Rules.apply_preset(Rules.Preset.ALL_NEW)
	for i in range(400):
		game._slide_bricks_down(0.5)
	var ys: Array = []
	for br in _live_bricks():
		ys.append(br.position.y)
	ys.sort()
	var floor_y: float = BoardGen.cell_center(Vector2i(0, BoardGen.GRID_ROWS - 1)).y
	_check("sliding bricks settle on the floor, stacked, not overlapping",
		ys.size() == 3 and is_equal_approx(ys[2], floor_y) \
			and ys[2] - ys[1] >= BoardGen.BRICK_H - 0.01 and ys[1] - ys[0] >= BoardGen.BRICK_H - 0.01,
		str(ys))
	Rules.apply_preset(Rules.Preset.CLASSIC)

var _classic_bad := ""

func _sample_classic():
	var b = game.ball
	if not b.is_active or _classic_bad != "":
		return
	var v: Vector2 = b.velocity
	var px := v / 60.0
	if is_nan(v.x) or is_nan(v.y):
		_classic_bad = "NaN"
	elif px.x != roundf(px.x) or px.y != roundf(px.y):
		_classic_bad = "not whole pixels per frame: %s" % v
	elif absf(px.x) < 1.0 or absf(px.y) < 1.0:
		_classic_bad = "flat or vertical: %s" % v
	elif v.length() > 600.0:
		_classic_bad = "faster than level 9: %s" % v
	elif b.position.x < -2.0 or b.position.x > 642.0 or b.position.y < -2.0:
		_classic_bad = "left the field at %s" % b.position

func _test_classic_rally():
	print("[classic: rally]  (the original's rules, live, for 30 s)")
	await _classic_reset()
	game.bricks_remaining = game.board_generator.create_board(1, game.bricks_container, game)
	await get_tree().physics_frame
	var before: int = game.bricks_remaining
	game.launch_ball()
	_classic_bad = ""
	for i in range(1800):
		# Aim off-centre in proportion to the paddle, so the rally sweeps the
		# same spread of the 8 zones (about 45-135 degrees) whatever the base
		# width. A fixed 16 px reached only the steepest four on the 73 px
		# classic paddle, and steep returns clear far fewer bricks.
		_frame += 1
		if game.ball.is_active:
			game.paddle.target_x = game.ball.position.x \
				+ game.paddle.paddle_width * 0.27 * sin(_frame * 0.07)
		_sample_classic()
		await get_tree().physics_frame
	_check("a classic rally clears a meaningful share of the board",
		before - game.bricks_remaining >= 12,
		"destroyed %d of %d" % [before - game.bricks_remaining, before])
	_check("classic scoring paid out", game.score > 0, "score %d" % game.score)
	_check("the ball always moved in whole pixels, never flat or vertical, never over level 9",
		_classic_bad == "", _classic_bad)

func _test_combo_rally():
	print("[combo: rally]  (original rules + english/spin, smart drops, quick anti-stall)")
	await _classic_reset()
	Rules.apply_preset(Rules.Preset.COMBO)
	game.powerup_drop_chance = 0.0
	game.bricks_remaining = game.board_generator.create_board(1, game.bricks_container, game)
	await get_tree().physics_frame
	var before: int = game.bricks_remaining
	game.reset_ball()
	await get_tree().physics_frame
	game.launch_ball()
	var bad := ""
	var top := 0.0
	for i in range(1200):
		_autopilot()
		var b = game.ball
		if b.is_active and bad == "":
			if is_nan(b.velocity.x) or is_nan(b.position.x):
				bad = "NaN"
			elif b.position.x < -2.0 or b.position.x > 642.0 or b.position.y < -2.0:
				bad = "left the field at %s" % b.position
			top = maxf(top, b.velocity.length())
		await get_tree().physics_frame
	_check("Combo plays: bricks fall, the ball stays sane", before - game.bricks_remaining >= 3 \
		and bad == "" and top <= 600.0,
		"destroyed %d, peak %.0f px/s %s" % [before - game.bricks_remaining, top, bad])
	game.powerup_drop_chance = 0.15
	Rules.apply_preset(Rules.Preset.CLASSIC)

func _test_campaign_ends():
	print("[campaign end]  (D-040: clearing the last board ends the run)")
	await _classic_reset({Vector2i(0, 0): "S"})
	var last: int = game.board_generator.board_count()
	game.current_level = last
	var br = _brick_at(Vector2i(0, 0))
	br.last_hit_by = br.Hit.BALL
	br.take_damage(1)
	for i in range(240):
		await get_tree().physics_frame
		if game.is_game_over:
			break
	_check("clearing board %d ends the game" % last, game.is_game_over)
	_check("it does not wrap back to a board", game.current_level == last,
		"level %d" % game.current_level)
	_check("the end screen says the campaign is complete",
		game.game_over_screen._title.text == "CAMPAIGN COMPLETE", game.game_over_screen._title.text)
	game.game_over_screen.is_entering_name = false
	game.game_over_screen.visible = false
	game.high_scores.clear_table()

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

func _covers(c: Control, area: Vector2) -> bool:
	"""True if `c` spans exactly the visible window (in logical units)."""
	return Rect2(c.get_global_transform_with_canvas().origin, c.size) == Rect2(Vector2.ZERO, area)

func _test_window_shapes():
	print("[layout]  (screens centre themselves in a window of any shape)")
	var window := get_window()
	var was := window.size
	var menu = game.main_menu
	var over = game.game_over_screen
	var arcade: Button = null
	for c in menu.get_children():
		if c is Button and c.text == "Arcade Mode":
			arcade = c

	# Wider than 4:3: what macOS leaves when it shrinks a window that does not
	# fit a small screen, or what a player gets by resizing (D-061).
	window.size = Vector2i(1600, 960)
	await get_tree().process_frame
	var vp := get_viewport().get_visible_rect().size
	var mid: Vector2 = arcade.get_global_transform_with_canvas() * (arcade.size / 2.0)
	_check("layout: a wide window centres the title menu",
		vp.x > Playfield.SIZE.x and is_equal_approx(mid.x, vp.x / 2.0),
		"window %s, Arcade Mode centre %s" % [vp, mid])
	_check("layout: the menu's backgrounds cover a wide window",
		menu._backdrops.size() == 3 and menu._backdrops.all(func(b): return _covers(b, vp)))
	_check("layout: a wide window centres the game-over screen and its backdrop covers it",
		over.offset == Playfield.origin_in(vp) and _covers(over._bg, vp), str(over.offset))

	window.size = Vector2i(1280, 1280)
	await get_tree().process_frame
	vp = get_viewport().get_visible_rect().size
	mid = arcade.get_global_transform_with_canvas() * (arcade.size / 2.0)
	_check("layout: a tall window centres the title menu",
		vp.y > Playfield.SIZE.y and menu.offset == Playfield.origin_in(vp) \
			and is_equal_approx(mid.x, vp.x / 2.0) and _covers(menu._backdrops[0], vp),
		"window %s, offset %s" % [vp, menu.offset])

	window.size = Vector2i(1280, 960)
	await get_tree().process_frame
	vp = get_viewport().get_visible_rect().size
	_check("layout: a 4:3 window puts the screens at the origin",
		menu.offset == Vector2.ZERO and over.offset == Vector2.ZERO and _covers(menu._backdrops[0], vp),
		"window %s, menu %s, game over %s" % [vp, menu.offset, over.offset])

	window.size = was
	await get_tree().process_frame

func _test_web_build():
	print("[web build]  (a browser tab cannot confine the pointer or quit)")
	var was_web: bool = Playfield.web
	Playfield.web = false
	_check("desktop: the cursor is confined and hidden in play",
		game.cursor_mode(true) == Input.MOUSE_MODE_CONFINED_HIDDEN)
	Playfield.web = true
	_check("web: the cursor is only hidden in play (confining is refused there)",
		game.cursor_mode(true) == Input.MOUSE_MODE_HIDDEN)
	_check("web: menus get the cursor back", game.cursor_mode(false) == Input.MOUSE_MODE_VISIBLE)

	var menu = load("res://scripts/main_menu.gd").new()
	add_child(menu)
	var texts: Array = []
	for c in menu.get_children():
		if c is Button:
			texts.append(c.text)
	_check("web: the title menu has no Quit button", "Board Editor" in texts and not ("Quit" in texts),
		str(texts))
	menu.queue_free()

	# Q in play must not stop the engine: in a tab that only freezes the canvas.
	# (Were it ignored, the suite would end here without a result.)
	game._on_menu_arcade()
	await get_tree().physics_frame
	_press(KEY_Q)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check("web: Q in play does not quit (a quit would end the suite before this line)", true)
	Playfield.web = was_web

func _test_self_test_switch():
	print("[self-test]  (CI runs this suite inside the exported programs)")
	_check("`-- --self-test` asks a shipped build to run the suite",
		game.self_test_requested(PackedStringArray(["--self-test"])))
	_check("a normal launch plays the game",
		not game.self_test_requested(PackedStringArray()))
	_check("`-- --screenshot <path>` names where to save the drawn frame",
		game.screenshot_path(PackedStringArray(["--screenshot", "/tmp/a.png"])) == "/tmp/a.png" \
			and game.screenshot_path(PackedStringArray(["--screenshot"])) == "" \
			and game.screenshot_path(PackedStringArray()) == "")


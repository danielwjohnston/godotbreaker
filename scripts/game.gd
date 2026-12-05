extends Node
class_name Game

## Top-level game orchestration: board lifecycle, scoring, lives, transitions.
##
## Simulation state (score/lives/bricks) is kept independent of presentation
## (particles, shake, sound) so headless tests can assert behaviour without a
## renderer — see scripts/gameplay_test.gd.

const BrickScript = preload("res://scripts/brick.gd")
const PowerUpScript = preload("res://scripts/powerup.gd")
const PowerUpManagerScript = preload("res://scripts/powerup_manager.gd")
const AudioManagerScript = preload("res://scripts/audio_manager.gd")
const HUDScript = preload("res://scripts/hud.gd")
const GameOverScreenScript = preload("res://scripts/game_over_screen.gd")
const HighScoresScript = preload("res://scripts/high_scores.gd")
const MainMenuScript = preload("res://scripts/main_menu.gd")
const DevConsoleScript = preload("res://scripts/dev_console.gd")
const LightningScript = preload("res://scripts/lightning.gd")
const SurroundScript = preload("res://scripts/surround.gd")
const PlayfieldCfg = preload("res://scripts/playfield.gd")
const BrickExplosionScript = preload("res://scripts/brick_explosion.gd")
const BoardGeneratorScript = preload("res://scripts/board_generator.gd")
const CampaignManagerScript = preload("res://scripts/campaign_manager.gd")
const Rules = preload("res://scripts/rules.gd")

const STARTING_LIVES := 3
## The original never shows more than 20 lives and caps the count there.
const MAX_LIVES := 20
## Modern scoring only. The original gives nothing for clearing a board.
const BOARD_CLEAR_BONUS := 1000
## "The faster the ball goes, the more points you get for bricks" -- the game's
## own in-game hint. Brick value scales with how fast the ball was travelling.
const SPEED_SCORE_MIN := 0.7
const SPEED_SCORE_MAX := 2.2
## "Grab all the extra power-up you can, they're worth points."
const POWERUP_CATCH_SCORE := 100
## Anti-stall. If no brick has been destroyed for this long, lightning takes one.
## A board with one unreachable brick would otherwise never end.
const STALL_TIMEOUT := 18.0
const STALL_REPEAT := 5.0
## Tunable rather than const: difficulty tuning wants to move this, and tests
## need to isolate ball/brick collision from power-up chaos.
var powerup_drop_chance: float = 0.15
## Classic drops: one in five destroyed bricks, but only while no capsule is
## already falling.
var classic_drop_chance: float = 0.2
## Classic scoring: a ball scores 2 x its speed level per hit; bullets and
## explosions score a flat 4.
const CLASSIC_FLAT_POINTS := 4
## Classic anti-stall: with exactly one brick left, lightning takes it after a
## random 40-60 s.
const LAST_BRICK_MIN := 40.0
const LAST_BRICK_MAX := 60.0
## Classic blasts spread a step at a time: an exploding brick sets off its
## neighbours this many frames later (the original's explosion animation reaches
## that point after 3 frames, and requests are serviced on the next one).
const CLASSIC_BLAST_FRAMES := 4
## The original's drop table: one roll in 19. Slots 0 and 1 are Extra Life and
## Level Warp one time in five; the other four times they are Kill Paddle.
## Expand has two slots (10 and 14). See docs/RULESETS.md.
const CLASSIC_DROP_TABLE := [
	-1, -2,
	PowerUpScript.Type.ZAP_BRICKS, PowerUpScript.Type.SLOW_BALL,
	PowerUpScript.Type.MULTIPLY_EXPLODING, PowerUpScript.Type.THRU_BRICK,
	PowerUpScript.Type.SET_OFF_EXPLODING, PowerUpScript.Type.FIREBALL,
	PowerUpScript.Type.SHOOTING_PADDLE, PowerUpScript.Type.GRAB_PADDLE,
	PowerUpScript.Type.EXPAND_PADDLE, PowerUpScript.Type.SHRINK_PADDLE,
	PowerUpScript.Type.SPLIT_BALL, PowerUpScript.Type.KILL_PADDLE,
	PowerUpScript.Type.EXPAND_PADDLE, PowerUpScript.Type.FAST_BALL,
	PowerUpScript.Type.SUPER_SHRINK, PowerUpScript.Type.FALLING_BRICKS,
	PowerUpScript.Type.SHRINK_BALL,
]
const EXPLOSION_RADIUS := 46.0
const BOARD_TRANSITION_DELAY := 1.6

## All 18 reference modifiers drop from one pool, hazards included: deciding
## whether to catch a falling capsule is core to the original's feel.
## See docs/POWERUP_INTERACTIONS.md
const DROPPABLE_POWERUPS := [
	PowerUpScript.Type.EXPAND_PADDLE, PowerUpScript.Type.SHRINK_PADDLE,
	PowerUpScript.Type.SUPER_SHRINK, PowerUpScript.Type.GRAB_PADDLE,
	PowerUpScript.Type.SHOOTING_PADDLE, PowerUpScript.Type.KILL_PADDLE,
	PowerUpScript.Type.SPLIT_BALL, PowerUpScript.Type.SHRINK_BALL,
	PowerUpScript.Type.FAST_BALL, PowerUpScript.Type.SLOW_BALL,
	PowerUpScript.Type.FIREBALL, PowerUpScript.Type.THRU_BRICK,
	PowerUpScript.Type.SET_OFF_EXPLODING, PowerUpScript.Type.LEVEL_WARP,
	PowerUpScript.Type.ZAP_BRICKS, PowerUpScript.Type.MULTIPLY_EXPLODING,
	PowerUpScript.Type.FALLING_BRICKS, PowerUpScript.Type.EXTRA_LIFE,
]
const ZAP_BRICK_COUNT := 8
const MULTIPLY_CONVERT_COUNT := 6
const FALLING_BRICKS_SPEED := 9.0

var score: int = 0
var lives: int = STARTING_LIVES
var bricks_remaining: int = 0
var is_game_over: bool = false
var is_board_complete_flag: bool = false
var current_level: int = 1
var use_campaign_mode: bool = true

var rng := RandomNumberGenerator.new()
## Presentation randomness (screen shake, lightning shape). Kept off `rng`: shake runs in
## _process, whose call count per physics step depends on wall-clock time, so
## drawing it from the simulation RNG made seeded runs differ from each other.
var fx_rng := RandomNumberGenerator.new()
## The seed this run used. Worth surfacing later so a good run can be replayed.
var run_seed: int = 0
var board_generator
var campaign_manager
var audio_manager
var powerup_manager

@onready var playfield: Node2D = $Playfield
@onready var paddle = %Paddle
@onready var ball = %Ball
@onready var bricks_container: Node2D = %Bricks

var camera: Camera2D
var shake_intensity: float = 0.0
var shake_decay: float = 5.0
var hud
var game_over_screen
var high_scores
var main_menu
var dev_console
## Dev cheat: ball losses cost no life.
var dev_invincible: bool = false
## True while the title menu is up: gameplay input is suspended.
var awaiting_menu: bool = false
## Frames left during which mouse buttons are ignored after the menu closes.
## The click that dismissed the menu could otherwise arrive a frame later and
## serve the ball -- which made the verification suite non-deterministic.
var _swallow_click_frames: int = 0

var falling_bricks_active: bool = false
var _stall_timer: float = 0.0
## Seconds until lightning takes the last brick; negative while unarmed.
var _last_brick_timer: float = -1.0
## The fuse's full length, so the hum can rise across it.
var _last_brick_fuse: float = 0.0
## Classic blasts waiting to go off: [{position, frames}].
var _pending_blasts: Array = []
## Capsules in flight, including ones whose deferred add has not landed yet --
## the classic one-at-a-time rule must count those too.
var _capsules: Array = []
var _explosion_queue: Array = []
var _resolving_explosions: bool = false

signal score_changed(new_score: int)
signal lives_changed(new_lives: int)
signal level_changed(level: int)
signal game_over

## `-- --self-test` runs the gameplay suite inside a shipped build. Release
## builds refuse a scene path on the command line, and CI must exercise the
## Windows and macOS programs themselves, on their own systems.
const SELF_TEST_ARG := "--self-test"
static var _self_test_started := false

static func self_test_requested(user_args: PackedStringArray) -> bool:
	return SELF_TEST_ARG in user_args

## `-- --screenshot <path>` saves what the game itself drew, once the title is
## up: CI's proof that the renderer works on each system, where capturing the
## screen is not always permitted (macOS).
static func screenshot_path(user_args: PackedStringArray) -> String:
	var i := user_args.find("--screenshot")
	return user_args[i + 1] if i >= 0 and i + 1 < user_args.size() else ""

func _save_screenshot_when_drawn(path: String):
	var started := Time.get_ticks_msec()
	# Frames AND time: an uncapped software renderer can draw 300 frames before
	# the title's fade-in has finished.
	while Engine.get_process_frames() < 300 or Time.get_ticks_msec() - started < 3000:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var err := image.save_png(path)
	print("Screenshot saved to %s: %s" % [path, error_string(err)])
	# The frame must fill the OS window exactly. When the viewport misses a
	# resize it draws at its old size, cropped, and clicks land off target (D-060).
	var window := DisplayServer.window_get_size()
	if image.get_size() != window:
		printerr("FRAME MISMATCH: drew %s in a %s window" % [image.get_size(), window])
	else:
		print("Frame fills the %s window" % [window])

func _ready():
	# Once only: the suite builds games of its own, which see the same arguments.
	if self_test_requested(OS.get_cmdline_user_args()) and not _self_test_started:
		# Before anything reads the player's saves: the suite stashes them first.
		_self_test_started = true
		set_process(false)
		set_physics_process(false)
		set_process_input(false)
		get_tree().change_scene_to_file.call_deferred("res://scenes/test_runner.tscn")
		return

	# Rules first: everything built below reads them.
	Rules.load_settings()

	# Runs must differ. A fixed seed meant every playthrough dropped the same
	# capsules in the same order on the same boards -- the game contributed no
	# variability at all, only the player did.
	#
	# Determinism is still required for the test suite (Stage 5), so headless
	# runs stay seeded. Headless is exactly and only the harness. Ask the
	# display server: Godot 4 has no "headless" feature tag, so the check this
	# replaced, OS.has_feature("headless"), was always false and every suite
	# run drew a fresh seed (D-064).
	if DisplayServer.get_name() == "headless":
		rng.seed = hash("DXBALL")
	else:
		rng.randomize()
	run_seed = rng.seed

	process_mode = Node.PROCESS_MODE_ALWAYS
	playfield.process_mode = Node.PROCESS_MODE_PAUSABLE

	_fit_window_to_screen()

	# Centre the logical playfield in whatever viewport we actually got, and
	# frame the leftover space rather than leaving it bare.
	_centre_playfield()
	get_viewport().size_changed.connect(_centre_playfield)
	var surround = SurroundScript.new()
	add_child(surround)
	move_child(surround, 0)

	camera = Camera2D.new()
	camera.anchor_mode = Camera2D.ANCHOR_MODE_FIXED_TOP_LEFT
	add_child(camera)

	audio_manager = AudioManagerScript.new()
	add_child(audio_manager)

	hud = HUDScript.new()
	add_child(hud)
	hud.connect_to_game(self)

	high_scores = HighScoresScript.new()
	add_child(high_scores)

	game_over_screen = GameOverScreenScript.new()
	add_child(game_over_screen)
	game_over_screen.high_scores = high_scores
	game_over_screen.visible = false

	powerup_manager = PowerUpManagerScript.new()
	add_child(powerup_manager)
	powerup_manager.setup(paddle, ball, self)
	paddle.fired.connect(func(): audio_manager.play_gunfire())
	powerup_manager.powerup_activated.connect(_on_powerup_activated)
	powerup_manager.powerup_expired.connect(_on_powerup_expired)

	if use_campaign_mode:
		campaign_manager = CampaignManagerScript.new()
		add_child(campaign_manager)
		campaign_manager.start_level(current_level)
		board_generator = campaign_manager.board_generator
	else:
		board_generator = BoardGeneratorScript.new()
		add_child(board_generator)

	# Title menu. These screens existed but were unreachable -- the game booted
	# straight into play, so they read as delivered features while being dead
	# code (parity gap C2).
	dev_console = DevConsoleScript.new()
	add_child(dev_console)
	dev_console.setup(self)

	main_menu = MainMenuScript.new()
	add_child(main_menu)
	main_menu.start_new_campaign.connect(_on_menu_new_campaign)
	main_menu.continue_campaign.connect(_on_menu_continue_campaign)
	main_menu.play_arcade.connect(_on_menu_arcade)
	main_menu.play_board.connect(_on_menu_play_board)
	main_menu.set_board_generator(board_generator)

	_connect_primary_ball(ball)

	score_changed.emit(score)
	lives_changed.emit(lives)

	_apply_rules()
	build_board()
	reset_ball()
	_open_menu()

	var shot := screenshot_path(OS.get_cmdline_user_args())
	if not shot.is_empty() and DisplayServer.get_name() != "headless":
		_save_screenshot_when_drawn(shot)

func _open_menu():
	awaiting_menu = true
	if audio_manager:
		audio_manager.stop_music()
	get_tree().paused = true
	if hud:
		hud.visible = false   # the score/lives readout must not sit over the title
	if main_menu:
		main_menu.show_menu()

func _close_menu():
	awaiting_menu = false
	if main_menu:
		main_menu.visible = false
	if hud:
		hud.visible = true
	_swallow_click_frames = 3
	get_tree().paused = false
	if audio_manager:
		audio_manager.start_music()

func _apply_rules():
	"""Rules can change on the title menu, so every new game re-reads them.
	The paddle is also built before the saved settings load."""
	paddle.paddle_width = paddle.base_width()

func _on_menu_new_campaign():
	_apply_rules()
	use_campaign_mode = true
	current_level = 1
	score = 0
	lives = STARTING_LIVES
	is_game_over = false
	score_changed.emit(score)
	lives_changed.emit(lives)
	if campaign_manager:
		campaign_manager.start_level(1)
	build_board()
	reset_ball()
	_close_menu()

func _on_menu_continue_campaign():
	_apply_rules()
	use_campaign_mode = true
	if campaign_manager:
		current_level = maxi(campaign_manager.current_level, 1)
		campaign_manager.start_level(current_level)
	build_board()
	reset_ball()
	_close_menu()

func _on_menu_play_board(level: int):
	"""Play one board from the editor, from a fresh start."""
	_apply_rules()
	use_campaign_mode = true
	current_level = clampi(level, 1, board_generator.board_count())
	score = 0
	lives = STARTING_LIVES
	is_game_over = false
	score_changed.emit(score)
	lives_changed.emit(lives)
	powerup_manager.clear_all()
	build_board()
	reset_ball()
	_close_menu()

func _on_menu_arcade():
	_apply_rules()
	use_campaign_mode = true   # the board set is the content in both modes
	current_level = 1
	score = 0
	lives = STARTING_LIVES
	is_game_over = false
	score_changed.emit(score)
	lives_changed.emit(lives)
	build_board()
	reset_ball()
	_close_menu()

func _fit_window_to_screen():
	"""Open at the largest quarter-step multiple of 640x480 that fits the
	screen. A fixed 1280x960 window ran off a laptop screen 900 px tall; a
	1440x900 display now gets 960x720, a 1080p one 1280x960."""
	if DisplayServer.get_name() == "headless" or PlayfieldCfg.web:
		return   # a browser sizes the canvas to the page
	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
		return
	var screen := DisplayServer.window_get_current_screen()
	var usable := DisplayServer.screen_get_usable_rect(screen)
	var base: Vector2 = PlayfieldCfg.SIZE
	# Leave room for the title bar and the window frame.
	var room := Vector2(usable.size) - Vector2(24.0, 72.0)
	var fit := minf(room.x / base.x, room.y / base.y)
	var scale := maxf(1.0, floorf(fit * 4.0) / 4.0)
	var size := Vector2i(base * scale)
	# Resize through the Window node, not the DisplayServer (D-060). On X11
	# the DisplayServer records the new rect at once, so when the window
	# manager's ConfigureNotify then reports exactly that rect it is dropped
	# as "no change" and the Window never hears of it: the GL surface shrank
	# but the viewport kept laying out 1280x960, cropping the frame and
	# misplacing every click. The Window node updates its viewport itself.
	var window := get_window()
	if size == window.size:
		return
	window.size = size
	window.position = usable.position + (usable.size - size) / 2

func is_playing() -> bool:
	"""True while the player is actually controlling the paddle."""
	return not awaiting_menu and not get_tree().paused and not is_game_over \
		and not (game_over_screen and game_over_screen.is_entering_name)

func _update_mouse_mode():
	"""Hide the cursor and keep it inside the window while playing: the paddle
	follows the mouse, so a cursor that strays past the window edge loses the
	paddle mid-rally. Menus, pause and game over get the cursor back."""
	var wanted := cursor_mode(is_playing())
	if Input.mouse_mode != wanted:
		Input.mouse_mode = wanted

static func cursor_mode(playing: bool) -> Input.MouseMode:
	if not playing:
		return Input.MOUSE_MODE_VISIBLE
	# A browser cannot confine the pointer: Godot refuses, and as the mode then
	# never matches, it was retried -- and logged -- every frame.
	return Input.MOUSE_MODE_HIDDEN if PlayfieldCfg.web else Input.MOUSE_MODE_CONFINED_HIDDEN

func _notification(what: int):
	# Switching away mid-rally must not cost a life: pause instead.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_playing():
		_toggle_pause()

func _centre_playfield():
	var vp: Vector2 = get_viewport().get_visible_rect().size
	playfield.position = PlayfieldCfg.origin_in(vp)

func _connect_primary_ball(b):
	b.is_primary = true
	if not b.ball_lost.is_connected(_on_ball_lost):
		b.ball_lost.connect(_on_ball_lost)
	if not b.brick_hit.is_connected(_on_brick_hit):
		b.brick_hit.connect(_on_brick_hit)
	if not b.paddle_hit.is_connected(_on_paddle_hit):
		b.paddle_hit.connect(_on_paddle_hit)
	if not b.wall_hit.is_connected(_on_wall_hit):
		b.wall_hit.connect(_on_wall_hit)
	if not b.stalled.is_connected(_on_ball_stalled):
		b.stalled.connect(_on_ball_stalled)

func _input(event: InputEvent):
	# The dev console works everywhere, including on the title screen and while
	# paused -- that is the point of it.
	if event is InputEventKey and event.pressed and not event.echo:
		# The board editor owns the keyboard while it is open.
		if awaiting_menu and main_menu and main_menu.editor_open():
			return
		# The original's Ctrl-F1 at the title screen opens the board editor.
		if awaiting_menu and event.ctrl_pressed and event.keycode == KEY_F1 and main_menu:
			main_menu.open_editor()
			get_viewport().set_input_as_handled()
			return
		if dev_console and dev_console.handle_key(event):
			get_viewport().set_input_as_handled()
			return

	if awaiting_menu:
		return
	# Left click launches, same as SPACE. Mouse already drives the paddle, so
	# requiring a reach to the keyboard to start each ball broke the flow.
	if event is InputEventMouseButton and event.pressed \
			and event.button_index == MOUSE_BUTTON_LEFT:
		if get_tree().paused or _swallow_click_frames > 0:
			return
		if is_game_over:
			get_tree().reload_current_scene()
			return
		var served := false
		if ball.is_parked:
			# Also the Grab Paddle release: README says the left button releases
			# the ball from the paddle when in grab mode.
			launch_ball()
			served = true
		# The original's click serves AND fires; the remix does one or the other.
		if paddle.guns_active and (not served or not Rules.on("modern_powerups")):
			paddle.try_fire()
		return

	# While the player is typing initials on the game-over screen, that screen
	# owns the keyboard.
	if awaiting_menu:
		return
	if game_over_screen and game_over_screen.is_entering_name:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_P, KEY_ESCAPE:
				# P is the original's documented pause key; ESC also works.
				# ESC toggles pause only. It previously ALSO fell through to
				# get_tree().quit(), so pausing killed the game.
				_toggle_pause()
				return
			KEY_Q:
				if not PlayfieldCfg.web:   # a tab is closed, not quit
					get_tree().quit()
				return
			KEY_F5:
				# The original's keys: F5 next tune, F6 music off/on.
				var tune: int = audio_manager.next_track()
				hud.show_message("TUNE %d" % (tune + 1), 1.2, Color(0.6, 0.85, 1.0))
				return
			KEY_F6:
				var on: bool = audio_manager.toggle_music()
				hud.show_message("MUSIC ON" if on else "MUSIC OFF", 1.2, Color(0.6, 0.85, 1.0))
				return
			KEY_F7:
				var fx_on: bool = audio_manager.toggle_effects()
				hud.show_message("SOUND ON" if fx_on else "SOUND OFF", 1.2, Color(0.6, 0.85, 1.0))
				return
			KEY_R:
				get_tree().paused = false
				get_tree().reload_current_scene()
				return
			KEY_SPACE:
				if get_tree().paused:
					return
				if is_game_over:
					get_tree().reload_current_scene()
				elif ball.is_parked:
					launch_ball()
				return

func _toggle_pause():
	get_tree().paused = not get_tree().paused
	if get_tree().paused:
		hud.show_message("PAUSED", 9999.0, Color(1, 0.9, 0.3))
	else:
		hud.clear_message()

# ---------------------------------------------------------------- board setup

func build_board():
	is_board_complete_flag = false
	_clear_falling_powerups()
	_pending_blasts.clear()
	_last_brick_timer = -1.0
	for child in bricks_container.get_children():
		child.queue_free()
	bricks_remaining = board_generator.create_board(current_level, bricks_container, self)
	level_changed.emit(current_level)
	if hud:
		hud.set_level_display("Level %d" % current_level)

func launch_ball():
	"""Serve every parked ball, so a grabbed split ball can also be released."""
	if powerup_manager:
		for b in powerup_manager.all_balls():
			if is_instance_valid(b) and b.is_parked:
				# Sync to the paddle's CURRENT position first. Game._physics_process
				# rests parked balls before Paddle moves (tree order), so without
				# this the serve angle is computed from last frame's geometry --
				# sliding right launched the ball hard left.
				b.rest_on_paddle(paddle)
				b.launch(paddle.position.x, paddle.velocity_x, paddle.accel_x, paddle.paddle_width)
	else:
		ball.rest_on_paddle(paddle)
		ball.launch(paddle.position.x, paddle.velocity_x, paddle.accel_x, paddle.paddle_width)

func reset_ball():
	ball.reset_position(paddle.position.x)
	ball.rest_on_paddle(paddle)

func _physics_process(_delta: float):
	# While parked, the ball rides the paddle so it always launches from wherever
	# the player has positioned it.
	if is_game_over or is_board_complete_flag:
		return
	# Gate on is_parked, not `not is_active`: during the post-death pause the
	# ball is inactive but must NOT snap to the paddle yet.
	# parked and active are mutually exclusive by definition; require both so a
	# ball that is genuinely in flight can never be yanked back to the paddle.
	# Rest EVERY parked ball, not just the primary. A split ball caught by Grab
	# Paddle used to stick at the pixel where it landed and had no release path.
	if powerup_manager:
		for b in powerup_manager.all_balls():
			if is_instance_valid(b) and b.is_parked and not b.is_active:
				b.rest_on_paddle(paddle)
	elif is_instance_valid(ball) and ball.is_parked and not ball.is_active:
		ball.rest_on_paddle(paddle)

	# Game itself processes while paused (it owns the pause key), so anything
	# that advances the board must stop here.
	if get_tree().paused:
		return

	if falling_bricks_active and Rules.on("modern_powerups"):
		_slide_bricks_down(_delta)

	_tick_pending_blasts()

	if Rules.on("quick_lightning"):
		_tick_stall_timer(_delta)
	else:
		_tick_last_brick(_delta)

func _slide_bricks_down(delta: float):
	"""Remixed Falling Bricks: the field slides down, column by column, and
	settles on the grid floor instead of sinking past the paddle (D-041)."""
	var floor_y: float = BoardGeneratorScript.cell_center(
		Vector2i(0, BoardGeneratorScript.GRID_ROWS - 1)).y
	var columns := {}
	for brick in _live_bricks():
		var key := int(round(brick.position.x))
		if not columns.has(key):
			columns[key] = []
		columns[key].append(brick)
	for key in columns:
		var col: Array = columns[key]
		col.sort_custom(func(a, b): return a.position.y > b.position.y)
		var limit := floor_y
		for brick in col:
			brick.position.y = minf(brick.position.y + FALLING_BRICKS_SPEED * delta, limit)
			limit = brick.position.y - BoardGeneratorScript.BRICK_H

func _tick_pending_blasts():
	"""Set off classic blasts whose delay has run out. Each one may queue the
	next step of its chain, so a chain ripples outward instead of going off at
	once."""
	if _pending_blasts.is_empty():
		return
	var due: Array = []
	for blast in _pending_blasts:
		blast["frames"] -= 1
		if blast["frames"] <= 0:
			due.append(blast)
	for blast in due:
		_pending_blasts.erase(blast)
		_explosion_queue.append(blast["position"])
	if not due.is_empty():
		_resolve_explosions()
		if bricks_remaining <= 0 and not _resolving_explosions:
			_board_complete()

func _update_fuse_hum():
	"""The classic last-brick fuse hums, fading in as it burns down. Anything
	that ends the fuse -- a strike, another brick count, a lost life, the board
	or the game ending -- silences it."""
	if audio_manager == null:
		return
	var burning := _last_brick_timer >= 0.0 and _last_brick_fuse > 0.0 \
		and not Rules.on("quick_lightning") and bricks_remaining == 1 \
		and not is_board_complete_flag and not is_game_over and not awaiting_menu
	if burning:
		audio_manager.set_voltage(1.0 - _last_brick_timer / _last_brick_fuse)
	else:
		audio_manager.stop_voltage()

func _drop_bricks_one_row():
	"""Classic Falling Bricks: on every paddle touch, each brick with an empty
	cell beneath it drops one row. Bottom-up per column, as the original does,
	so a whole stack moves together; the grid floor stops it."""
	var by_cell := _bricks_by_cell()
	var moved := false
	for col in range(BoardGeneratorScript.GRID_COLS):
		for row in range(BoardGeneratorScript.GRID_ROWS - 2, -1, -1):
			var cell := Vector2i(col, row)
			var below := Vector2i(col, row + 1)
			if by_cell.has(cell) and not by_cell.has(below):
				var brick = by_cell[cell]
				by_cell.erase(cell)
				by_cell[below] = brick
				brick.position = BoardGeneratorScript.cell_center(below)
				moved = true
	if moved:
		audio_manager.play_brick_damaged()

func _bricks_by_cell() -> Dictionary:
	var out := {}
	for b in _live_bricks():
		out[BoardGeneratorScript.cell_of(b.position)] = b
	return out

func _tick_last_brick(delta: float):
	"""Classic anti-stall: with exactly one brick left, a 40-60 s fuse runs and
	then lightning takes it. Any other count disarms the fuse."""
	if awaiting_menu or is_game_over or is_board_complete_flag:
		return
	if bricks_remaining != 1:
		_last_brick_timer = -1.0
		return
	if _last_brick_timer < 0.0:
		_last_brick_timer = rng.randf_range(LAST_BRICK_MIN, LAST_BRICK_MAX)
		_last_brick_fuse = _last_brick_timer
		return
	_last_brick_timer -= delta
	if _last_brick_timer > 0.0:
		return
	_last_brick_timer = -1.0
	for b in _live_bricks():
		if not b.is_indestructible():
			_strike_with_lightning(b)
			return

func _strike_with_lightning(victim):
	var bolt = LightningScript.new()
	playfield.add_child(bolt)
	# The bolt's shape is presentation: draw it from fx_rng, like the shake,
	# so how a bolt looks never moves the game's own random numbers.
	bolt.strike(victim.position, fx_rng)
	audio_manager.play_zap()
	shake_screen(4.0)
	victim.last_hit_by = BrickScript.Hit.LIGHTNING
	victim.destroy()

func _on_ball_stalled(_b):
	"""Classic anti-stall: 300 strikes without the paddle zaps the board."""
	if Rules.on("quick_lightning") or is_board_complete_flag or is_game_over:
		return
	audio_manager.play_zap()
	soften_bricks()

func dev_next_level():
	"""Skip to the next board without clearing it."""
	powerup_manager.clear_all()
	current_level += 1
	if use_campaign_mode and campaign_manager:
		campaign_manager.start_level(current_level)
	build_board()
	reset_ball()

func dev_clear_board():
	"""Destroy every destructible brick on the board."""
	for b in _live_bricks():
		if not b.is_indestructible():
			b.destroy()

func _tick_stall_timer(delta: float):
	"""Strike a brick with lightning if the board has gone too long untouched."""
	if awaiting_menu or is_game_over or is_board_complete_flag:
		return
	if not is_instance_valid(ball) or not ball.is_active:
		_stall_timer = 0.0
		return
	if bricks_remaining <= 0:
		return

	_stall_timer += delta
	if _stall_timer < STALL_TIMEOUT:
		return
	_stall_timer = STALL_TIMEOUT - STALL_REPEAT   # strike again if it keeps dragging

	# Take the lowest brick: it is the one the ball is least likely to reach.
	var victim = null
	for b in _live_bricks():
		if b.is_indestructible():
			continue
		if victim == null or b.position.y > victim.position.y:
			victim = b
	if victim == null:
		return
	_strike_with_lightning(victim)

func grant_extra_life():
	lives = mini(lives + 1, MAX_LIVES)
	lives_changed.emit(lives)

# ------------------------------------------------------------------- ball I/O

func _on_paddle_hit(_paddle_x: float):
	audio_manager.play_paddle_hit()
	if falling_bricks_active and not Rules.on("modern_powerups"):
		_drop_bricks_one_row()

func _on_wall_hit():
	audio_manager.play_wall_hit()

func _on_brick_hit(_brick):
	pass  # damage/destroy signals carry the outcome

func _on_ball_lost(_lost_ball):
	"""Primary ball left play.

	INVARIANT (docs/INVARIANTS.md): a life is lost only when NO ball remains.
	With multiball active, losing one ball must promote a survivor instead of
	costing a life.
	"""
	if is_board_complete_flag or is_game_over:
		return

	var survivor = powerup_manager.take_alive_extra_ball()
	if survivor != null:
		ball = survivor
		powerup_manager.ball = survivor
		_connect_primary_ball(survivor)
		return

	await lose_life()

func _wait(seconds: float) -> void:
	"""Wait out a pause in play, counted in physics steps like everything else
	in play, not in rendered frames. A timer on frame time ended after however
	many physics steps the frame rate happened to fit in, so the ball and
	score drifted from run to run (D-052). Like before, it runs on through a
	pause (process_always)."""
	await get_tree().create_timer(seconds, true, true).timeout

func lose_life():
	"""Spend one life and serve the next ball. Shared by ball loss and Kill Paddle."""
	if dev_invincible:
		await _wait(0.3)
		if not is_game_over and not is_board_complete_flag:
			reset_ball()
		return
	lives -= 1
	lives_changed.emit(lives)
	audio_manager.play_life_lost()
	powerup_manager.clear_all()
	# The original clears every capsule, bullet and pending blast with the
	# paddle, and the last-brick fuse starts again from scratch.
	_clear_falling_powerups()
	_pending_blasts.clear()
	_last_brick_timer = -1.0

	if lives <= 0:
		_game_over()
		return

	await _wait(0.6)
	if not is_game_over and not is_board_complete_flag:
		reset_ball()

# ------------------------------------------------------- power-up board effects

func kill_paddle():
	"""Kill Paddle (harmful, INSTANT): costs a life immediately."""
	if is_game_over or is_board_complete_flag:
		return
	ball.is_active = false
	ball.is_parked = false
	audio_manager.play_paddle_explode()
	shake_screen(8.0)
	await lose_life()

func warp_level():
	"""Level Warp (INSTANT): complete the board without clearing it."""
	if is_game_over or is_board_complete_flag:
		return
	_board_complete()

func zap_bricks():
	"""Zap Bricks (INSTANT): destroy a selection of bricks outright.

	Chosen bottom-up in a stable order so the same board always zaps the same
	bricks -- deterministic, and it opens the field from the side nearest the
	player rather than at random.
	"""
	var live := _live_bricks()
	live.sort_custom(func(a, b):
		if a.position.y == b.position.y:
			return a.position.x < b.position.x
		return a.position.y > b.position.y)
	var zapped := 0
	for brick in live:
		if zapped >= ZAP_BRICK_COUNT:
			break
		# Indestructible bricks are permanent AND are never counted in
		# bricks_remaining, so destroying one both removed a block that should
		# have stayed and decremented a counter that never included it -- the
		# board then "completed" with destructible bricks still on screen.
		if brick.is_indestructible():
			continue
		if is_instance_valid(brick) and not brick.is_destroyed:
			brick.destroy()
			zapped += 1
	if zapped > 0:
		audio_manager.play_zap()
		shake_screen(5.0)

func soften_bricks():
	"""Classic Zap Bricks: indestructible bricks turn breakable, multi-hit
	bricks drop to their last hit, and Falling Bricks stops."""
	for b in _live_bricks():
		b.soften()
	if powerup_manager and powerup_manager.effect_timers.has(PowerUpScript.Type.FALLING_BRICKS):
		powerup_manager.end_effect(PowerUpScript.Type.FALLING_BRICKS)
	set_falling_bricks(false)
	shake_screen(3.0)

func set_off_exploding():
	"""Set-Off Exploding (INSTANT): detonate every explosive brick, with chains.

	This capsule is only OFFERED on boards that already contain explosive bricks
	(see droppable_now) -- BOOM used to fall on level 1, which is all standard
	bricks, be caught, and produce nothing at all.
	"""
	var any := false
	var charges: Array = []
	for brick in _live_bricks():
		if brick.brick_type == "explosive":
			charges.append(brick)
	# Classic: the original strikes every charge (4 points each) before any of
	# them blows, so a charge taken by a neighbour's chain still earns its hit.
	if not Rules.on("modern_powerups") and not Rules.on("modern_scoring"):
		score += CLASSIC_FLAT_POINTS * charges.size()
		score_changed.emit(score)
	for brick in charges:
		any = true
		if Rules.on("modern_powerups"):
			if not brick.is_destroyed:
				brick.last_hit_by = BrickScript.Hit.DETONATE
			_explosion_queue.append(brick.position)
			brick.destroy()
		elif not brick.is_destroyed:
			brick.last_hit_by = BrickScript.Hit.DETONATE
			brick.destroy()   # _on_brick_destroyed queues the blast
	if any:
		audio_manager.play_explosion()
		shake_screen(6.0)
		_resolve_explosions()

func multiply_exploding():
	"""Multiply Exploding (INSTANT): convert bricks to explosive.

	Previously only converted "standard" bricks, so on an all-multi-hit board it
	was a silent no-op.
	"""
	var converted: int
	if Rules.on("modern_powerups"):
		converted = _seed_explosives(MULTIPLY_CONVERT_COUNT)
	else:
		converted = _spread_explosives()
	if converted > 0:
		shake_screen(3.0)

func _spread_explosives() -> int:
	"""Classic Multiply Exploding: every explosive brick turns its four grid
	neighbours explosive -- empty cells included, which grow new charges.
	Sources are gathered first, so new charges do not spread this time."""
	var by_cell := _bricks_by_cell()
	var sources: Array = []
	for cell in by_cell:
		if by_cell[cell].brick_type == "explosive":
			sources.append(cell)
	sources.sort()
	var converted := 0
	for cell in sources:
		for step in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			var n: Vector2i = cell + step
			if not BoardGeneratorScript.in_grid(n):
				continue
			if by_cell.has(n):
				if by_cell[n].brick_type != "explosive":
					by_cell[n].ignite()
					converted += 1
			else:
				by_cell[n] = BoardGeneratorScript.spawn_brick(n, "E", bricks_container, self)
				bricks_remaining += 1
				converted += 1
	return converted

func _seed_explosives(count: int) -> int:
	"""Convert up to `count` destructible bricks into explosive charges.

	Spread deterministically through the live list rather than clustered, so the
	resulting chain covers the board.
	"""
	var candidates: Array = []
	for brick in _live_bricks():
		if not brick.is_indestructible() and brick.brick_type != "explosive":
			candidates.append(brick)
	if candidates.is_empty():
		return 0
	var converted := 0
	var stride: int = maxi(1, candidates.size() / maxi(count, 1))
	var i := 0
	while i < candidates.size() and converted < count:
		candidates[i].setup("explosive", 1, 50, Color(1.0, 0.55, 0.15))
		converted += 1
		i += stride
	return converted

func set_falling_bricks(value: bool):
	"""Falling Bricks (harmful, TIMED): the brick field descends."""
	falling_bricks_active = value

func _clear_falling_powerups():
	"""Remove capsules still in flight.

	A capsule dropped on the previous board must not land on the next one --
	Level Warp arriving a frame after a board was built would immediately
	complete the fresh board.
	"""
	# Match by group rather than class_name: a newly added script's class_name
	# is not resolvable until Godot rescans, and groups do not have that
	# dependency.
	for c in playfield.get_children():
		if c.is_in_group("powerup") or c.is_in_group("bullet"):
			c.queue_free()
	# Capsules and bullets still waiting on their deferred add are not
	# children yet.
	for c in _capsules:
		if is_instance_valid(c):
			c.queue_free()
	_capsules.clear()
	if is_instance_valid(paddle):
		paddle.clear_bullets()

func _live_bricks() -> Array:
	var out := []
	for c in bricks_container.get_children():
		if c is Brick and not c.is_destroyed:
			out.append(c)
	return out

# ------------------------------------------------------------------ scoring

func _on_brick_damaged(brick):
	audio_manager.play_brick_damaged()
	# Classic scoring pays for every hit, not just the last one. take_damage
	# also emits `damaged` on the killing hit; _on_brick_destroyed pays that.
	if not Rules.on("modern_scoring") and brick.health > 0:
		score += classic_hit_points(brick, false)
		score_changed.emit(score)

func _on_brick_became_destructible(_brick):
	bricks_remaining += 1

func _on_brick_hardened(brick):
	"""A hardening brick's first hit turned it to steel: in the original that
	counts as clearing it, and the hit scores."""
	_stall_timer = 0.0
	audio_manager.play_brick_damaged()
	bricks_remaining -= 1
	if Rules.on("modern_scoring"):
		score += int(round(10 * speed_score_multiplier()))
	else:
		score += classic_hit_points(brick, false)
	score_changed.emit(score)
	if bricks_remaining <= 0 and not _resolving_explosions:
		_board_complete()

func classic_hit_points(brick, destroyed: bool) -> int:
	"""The original's points for one hit: 2 x the ball's speed level, or a flat
	4 for bullets and explosions. An explosive brick also scores 4 for its own
	blast when something other than a blast set it off."""
	var H = BrickScript.Hit
	var pts := 0
	match brick.last_hit_by:
		H.BALL:
			pts = 2 * brick.hit_level
		H.BULLET, H.DETONATE, H.EXPLOSION, H.LIGHTNING:
			pts = CLASSIC_FLAT_POINTS
	if destroyed and brick.brick_type == "explosive" \
			and brick.last_hit_by in [H.BALL, H.BULLET]:
		pts += CLASSIC_FLAT_POINTS
	return pts

func speed_score_multiplier() -> float:
	"""Brick value scales with current ball speed, per the game's own hint.

	This is what makes Grab Paddle and Fast Ball interesting: holding a fast ball
	is worth more, and Grab lets you keep one while still aiming.
	"""
	if not is_instance_valid(ball):
		return 1.0
	return lerpf(SPEED_SCORE_MIN, SPEED_SCORE_MAX, ball.speed_fraction())

func _on_brick_destroyed(brick):
	_stall_timer = 0.0
	if Rules.on("modern_scoring"):
		score += int(round(brick.points * speed_score_multiplier()))
	else:
		score += classic_hit_points(brick, true)
	score_changed.emit(score)
	# Only destructible bricks were ever counted (board_generator excludes
	# indestructible ones), so only they may decrement the counter.
	if not brick.is_indestructible():
		bricks_remaining -= 1

	audio_manager.play_brick_destroyed()
	_spawn_explosion_effect(brick.position, brick.color)
	shake_screen(minf(brick.points / 10.0, 6.0))

	if brick.brick_type == "explosive":
		if Rules.on("modern_powerups"):
			_explosion_queue.append(brick.position)
		else:
			_pending_blasts.append({"position": brick.position, "frames": CLASSIC_BLAST_FRAMES})
		audio_manager.play_explosion()

	_maybe_drop_capsule(brick)

	_resolve_explosions()

	if bricks_remaining <= 0 and not _resolving_explosions:
		_board_complete()

func _resolve_explosions():
	"""Deterministic chain propagation (docs: explosion semantics).

	Bricks are damaged in a stable order (top-to-bottom, left-to-right) so the
	same board always produces the same chain, and re-entrant destroyed signals
	enqueue rather than recurse.
	"""
	if _resolving_explosions:
		return
	_resolving_explosions = true

	var classic := not Rules.on("modern_powerups")
	while not _explosion_queue.is_empty():
		var origin: Vector2 = _explosion_queue.pop_front()
		var neighbours: Array = []
		for child in bricks_container.get_children():
			if not (child is Brick) or child.is_destroyed:
				continue
			if classic:
				# The original's blast takes the eight surrounding cells
				# outright, indestructible bricks included; only explosive
				# neighbours carry the chain on.
				var d: Vector2 = (child.position - origin).abs()
				if d.x <= BoardGeneratorScript.BRICK_W + 0.5 and d.y <= BoardGeneratorScript.BRICK_H + 0.5:
					neighbours.append(child)
			elif not child.is_indestructible() \
					and child.position.distance_to(origin) <= EXPLOSION_RADIUS:
				neighbours.append(child)
		neighbours.sort_custom(func(a, b):
			if a.position.y == b.position.y:
				return a.position.x < b.position.x
			return a.position.y < b.position.y)
		for n in neighbours:
			if is_instance_valid(n) and not n.is_destroyed:
				n.last_hit_by = BrickScript.Hit.EXPLOSION
				if classic:
					n.destroy()
				else:
					n.take_damage(1)

	_resolving_explosions = false

func _maybe_drop_capsule(brick):
	if Rules.on("smart_drops"):
		if rng.randf() < powerup_drop_chance:
			var pool := droppable_now()
			_drop_powerup(brick.position, pool[rng.randi() % pool.size()], brick)
		return
	if brick.smashed_early:
		return
	if rng.randf() < classic_drop_chance and capsules_in_play() == 0:
		_drop_powerup(brick.position, classic_drop_kind(), brick)

func classic_drop_kind() -> int:
	var slot: int = rng.randi_range(0, CLASSIC_DROP_TABLE.size() - 1)
	match CLASSIC_DROP_TABLE[slot]:
		-1:
			return PowerUpScript.Type.EXTRA_LIFE if rng.randi_range(0, 4) == 1 \
				else PowerUpScript.Type.KILL_PADDLE
		-2:
			return PowerUpScript.Type.LEVEL_WARP if rng.randi_range(0, 4) == 1 \
				else PowerUpScript.Type.KILL_PADDLE
	return CLASSIC_DROP_TABLE[slot]

func capsules_in_play() -> int:
	_capsules = _capsules.filter(func(c):
		return is_instance_valid(c) and not c.is_queued_for_deletion() and c.is_falling)
	return _capsules.size()

func classic_capsule_velocity(brick) -> Vector2:
	"""How the original launches a capsule, px/sec: off a ball hit it takes the
	ball's dx and half its dy (pre-bounce, truncated per frame); off a bullet it
	pops up with dx -1..1; off a blast, up with dx -2..2."""
	var H = BrickScript.Hit
	var blast: bool = brick.brick_type == "explosive" \
		or brick.last_hit_by in [H.EXPLOSION, H.DETONATE, H.LIGHTNING]
	if not blast and brick.last_hit_by == H.BALL:
		var v: Vector2 = brick.hit_velocity
		return Vector2(v.x, float(int(v.y / 60.0 / 2.0)) * 60.0)
	if not blast and brick.last_hit_by == H.BULLET:
		return Vector2(rng.randi_range(-1, 1), -2) * 60.0
	return Vector2(rng.randi_range(-2, 2), -2) * 60.0

func _drop_powerup(at_position: Vector2, type: int = -1, source = null):
	# Capsules drop from _on_brick_destroyed, which runs inside the physics
	# flush; adding an Area2D there raises "Can't change this state while
	# flushing queries". Defer the insertion.
	if type < 0:
		var pool := droppable_now()
		type = pool[rng.randi() % pool.size()]
	var powerup = PowerUpScript.new()
	powerup.position = at_position
	powerup.setup(type)
	# Only draw on the RNG when the flight is actually used, so the straight-fall
	# rules keep the exact random sequence they always had.
	if source != null and not Rules.on("straight_capsules"):
		powerup.launch(classic_capsule_velocity(source))
	powerup.collected.connect(powerup_manager.activate_powerup)
	playfield.call_deferred("add_child", powerup)
	_capsules.append(powerup)
	audio_manager.play_powerup_spawn()

func droppable_now() -> Array:
	"""Only drop capsules that can actually DO something right now.

	A capsule that falls, is caught, and produces no visible result reads as a
	broken game. Board-affecting types are pointless with no destructible bricks
	left, and Split Ball is pointless at the ball cap.
	"""
	var destructible := 0
	var explosives := 0
	var convertible := 0
	for b in _live_bricks():
		if b.is_indestructible():
			continue
		destructible += 1
		if b.brick_type == "explosive":
			explosives += 1
		else:
			convertible += 1

	var pool: Array = []
	for t in DROPPABLE_POWERUPS:
		if _would_have_effect(t, destructible, explosives, convertible):
			pool.append(t)
	# Extra Life always does something, so the pool can never be empty.
	return pool if not pool.is_empty() else [PowerUpScript.Type.EXTRA_LIFE]

func _would_have_effect(t: int, destructible: int, explosives: int, convertible: int) -> bool:
	match t:
		PowerUpScript.Type.SET_OFF_EXPLODING:
			return explosives > 0        # nothing to detonate otherwise
		PowerUpScript.Type.MULTIPLY_EXPLODING:
			return convertible > 0       # nothing left to convert otherwise
		PowerUpScript.Type.ZAP_BRICKS, PowerUpScript.Type.FALLING_BRICKS:
			return destructible > 0
		PowerUpScript.Type.SPLIT_BALL:
			return powerup_manager != null \
				and powerup_manager.extra_balls.size() < PowerUpManagerScript.MAX_EXTRA_BALLS
	return true

func _spawn_explosion_effect(at_position: Vector2, color: Color):
	var fx = BrickExplosionScript.new()
	fx.start_color = color
	fx.position = at_position
	playfield.add_child(fx)

# ------------------------------------------------------------- board / defeat

func _board_complete():
	if is_board_complete_flag:
		return
	is_board_complete_flag = true
	# Token: if another transition advances the level while this one is waiting,
	# this one is stale and must not advance it a second time.
	var level_at_start: int = current_level

	ball.is_active = false
	if Rules.on("modern_scoring"):
		score += BOARD_CLEAR_BONUS
		score_changed.emit(score)
	audio_manager.play_board_complete()
	var last_board: bool = current_level >= board_generator.board_count()
	hud.show_message("CAMPAIGN COMPLETE" if last_board else "BOARD CLEAR", 1.4,
		Color(0.5, 1.0, 0.6))

	if use_campaign_mode and campaign_manager:
		campaign_manager.complete_level(score)

	await _wait(BOARD_TRANSITION_DELAY)
	if is_game_over:
		return
	# The board may have been rebuilt while this transition was pending (a Level
	# Warp queued behind another completion, or a test resetting state). A stale
	# transition must not advance the level a second time.
	if not is_board_complete_flag:
		return
	if current_level != level_at_start:
		return

	powerup_manager.clear_all()
	# D-040: clearing the last board ends the run, as the original does after
	# its 50th. It used to re-serve the last board forever.
	if last_board:
		_game_over(true)
		return
	# SINGLE SOURCE OF TRUTH. This used to increment Game.current_level, then ask
	# campaign_manager.next_level() to advance ITS OWN counter, then read that
	# back -- two increments from two counters that drift apart. Levels jumped by
	# two. Game owns the level; the manager is told which one to start.
	current_level += 1
	if use_campaign_mode and campaign_manager:
		campaign_manager.start_level(current_level)

	build_board()
	reset_ball()

func _game_over(campaign_complete: bool = false):
	if is_game_over:
		return
	is_game_over = true
	ball.is_active = false
	powerup_manager.clear_all()
	audio_manager.stop_music()
	if campaign_complete:
		audio_manager.play_board_complete()
	else:
		audio_manager.play_game_over()
	game_over.emit()
	game_over_screen.show_game_over(score, current_level, campaign_complete)

# ------------------------------------------------------------- power-up hooks

func _on_powerup_activated(powerup_type: int, _duration: float):
	# Catching any capsule scores, including a harmful one -- the risk of
	# reaching for a red capsule is part of the trade.
	score += POWERUP_CATCH_SCORE
	score_changed.emit(score)
	audio_manager.play_powerup_collect()
	hud.show_message(_powerup_label(powerup_type), 1.4, _powerup_color(powerup_type))

func _on_powerup_expired(_powerup_type: int):
	pass

func _powerup_label(t: int) -> String:
	return PowerUpScript.label_for(t)

func _powerup_color(t: int) -> Color:
	return PowerUpScript.color_for(t)

# ----------------------------------------------------------------- screenshake

func shake_screen(intensity: float = 5.0):
	shake_intensity = maxf(shake_intensity, intensity)

func _process(delta):
	if _swallow_click_frames > 0:
		_swallow_click_frames -= 1
	_update_mouse_mode()
	_update_fuse_hum()

	if shake_intensity > 0.0:
		shake_intensity = move_toward(shake_intensity, 0.0, shake_decay * delta * maxf(shake_intensity, 1.0))
		if shake_intensity < 0.1:
			shake_intensity = 0.0
			camera.position = Vector2.ZERO
		else:
			camera.position = Vector2(
				fx_rng.randf_range(-shake_intensity, shake_intensity),
				fx_rng.randf_range(-shake_intensity, shake_intensity)
			)

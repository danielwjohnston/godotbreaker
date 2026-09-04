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

const STARTING_LIVES := 3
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
var _explosion_queue: Array = []
var _resolving_explosions: bool = false

signal score_changed(new_score: int)
signal lives_changed(new_lives: int)
signal level_changed(level: int)
signal game_over

func _ready():
	# Runs must differ. A fixed seed meant every playthrough dropped the same
	# capsules in the same order on the same boards -- the game contributed no
	# variability at all, only the player did.
	#
	# Determinism is still required for the test suite (Stage 5), so headless
	# runs stay seeded. Headless is exactly and only the harness.
	if OS.has_feature("headless"):
		rng.seed = hash("DXBALL")
	else:
		rng.randomize()
	run_seed = rng.seed

	process_mode = Node.PROCESS_MODE_ALWAYS
	playfield.process_mode = Node.PROCESS_MODE_PAUSABLE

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

	_connect_primary_ball(ball)

	score_changed.emit(score)
	lives_changed.emit(lives)

	build_board()
	reset_ball()
	_open_menu()

func _open_menu():
	awaiting_menu = true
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

func _on_menu_new_campaign():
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
	use_campaign_mode = true
	if campaign_manager:
		current_level = maxi(campaign_manager.current_level, 1)
		campaign_manager.start_level(current_level)
	build_board()
	reset_ball()
	_close_menu()

func _on_menu_arcade():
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

func _input(event: InputEvent):
	# The dev console works everywhere, including on the title screen and while
	# paused -- that is the point of it.
	if event is InputEventKey and event.pressed and not event.echo:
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
		elif ball.is_parked:
			# Also the Grab Paddle release: README says the left button releases
			# the ball from the paddle when in grab mode.
			launch_ball()
		elif paddle.guns_active:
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
				get_tree().quit()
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
				b.launch(paddle.position.x, paddle.velocity_x, paddle.accel_x)
	else:
		ball.rest_on_paddle(paddle)
		ball.launch(paddle.position.x, paddle.velocity_x, paddle.accel_x)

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

	if falling_bricks_active:
		for brick in _live_bricks():
			brick.position.y += FALLING_BRICKS_SPEED * _delta

	_tick_stall_timer(_delta)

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

	var bolt = LightningScript.new()
	playfield.add_child(bolt)
	bolt.strike(victim.position, rng)
	audio_manager.play_zap()
	shake_screen(4.0)
	victim.destroy()

func grant_extra_life():
	lives += 1
	lives_changed.emit(lives)

# ------------------------------------------------------------------- ball I/O

func _on_paddle_hit(_paddle_x: float):
	audio_manager.play_paddle_hit()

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

func lose_life():
	"""Spend one life and serve the next ball. Shared by ball loss and Kill Paddle."""
	if dev_invincible:
		await get_tree().create_timer(0.3).timeout
		if not is_game_over and not is_board_complete_flag:
			reset_ball()
		return
	lives -= 1
	lives_changed.emit(lives)
	audio_manager.play_life_lost()
	powerup_manager.clear_all()

	if lives <= 0:
		_game_over()
		return

	await get_tree().create_timer(0.6).timeout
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

func set_off_exploding():
	"""Set-Off Exploding (INSTANT): detonate every explosive brick, with chains.

	This capsule is only OFFERED on boards that already contain explosive bricks
	(see droppable_now) -- BOOM used to fall on level 1, which is all standard
	bricks, be caught, and produce nothing at all.
	"""
	var any := false
	for brick in _live_bricks():
		if brick.brick_type == "explosive":
			_explosion_queue.append(brick.position)
			brick.destroy()
			any = true
	if any:
		audio_manager.play_explosion()
		shake_screen(6.0)
		_resolve_explosions()

func multiply_exploding():
	"""Multiply Exploding (INSTANT): convert bricks to explosive.

	Previously only converted "standard" bricks, so on an all-multi-hit board it
	was a silent no-op.
	"""
	var converted := _seed_explosives(MULTIPLY_CONVERT_COUNT)
	if converted > 0:
		shake_screen(3.0)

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

func _live_bricks() -> Array:
	var out := []
	for c in bricks_container.get_children():
		if c is Brick and not c.is_destroyed:
			out.append(c)
	return out

# ------------------------------------------------------------------ scoring

func _on_brick_damaged(_brick):
	audio_manager.play_brick_damaged()

func speed_score_multiplier() -> float:
	"""Brick value scales with current ball speed, per the game's own hint.

	This is what makes Grab Paddle and Fast Ball interesting: holding a fast ball
	is worth more, and Grab lets you keep one while still aiming.
	"""
	if not is_instance_valid(ball):
		return 1.0
	var span: float = maxf(1.0, ball.max_speed - ball.min_speed)
	var t: float = clampf((ball.effective_speed() - ball.min_speed) / span, 0.0, 1.0)
	return lerpf(SPEED_SCORE_MIN, SPEED_SCORE_MAX, t)

func _on_brick_destroyed(brick):
	_stall_timer = 0.0
	score += int(round(brick.points * speed_score_multiplier()))
	score_changed.emit(score)
	# Only destructible bricks were ever counted (board_generator excludes
	# indestructible ones), so only they may decrement the counter.
	if not brick.is_indestructible():
		bricks_remaining -= 1

	audio_manager.play_brick_destroyed()
	_spawn_explosion_effect(brick.position, brick.color)
	shake_screen(minf(brick.points / 10.0, 6.0))

	if brick.brick_type == "explosive":
		_explosion_queue.append(brick.position)
		audio_manager.play_explosion()

	if rng.randf() < powerup_drop_chance:
		_drop_powerup(brick.position)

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

	while not _explosion_queue.is_empty():
		var origin: Vector2 = _explosion_queue.pop_front()
		var neighbours: Array = []
		for child in bricks_container.get_children():
			if child is Brick and not child.is_destroyed and not child.is_indestructible():
				if child.position.distance_to(origin) <= EXPLOSION_RADIUS:
					neighbours.append(child)
		neighbours.sort_custom(func(a, b):
			if a.position.y == b.position.y:
				return a.position.x < b.position.x
			return a.position.y < b.position.y)
		for n in neighbours:
			if is_instance_valid(n) and not n.is_destroyed:
				n.take_damage(1)

	_resolving_explosions = false

func _drop_powerup(at_position: Vector2):
	# Capsules drop from _on_brick_destroyed, which runs inside the physics
	# flush; adding an Area2D there raises "Can't change this state while
	# flushing queries". Defer the insertion.
	var pool := droppable_now()
	var powerup = PowerUpScript.new()
	powerup.position = at_position
	powerup.setup(pool[rng.randi() % pool.size()])
	powerup.collected.connect(powerup_manager.activate_powerup)
	playfield.call_deferred("add_child", powerup)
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
	score += BOARD_CLEAR_BONUS
	score_changed.emit(score)
	audio_manager.play_board_complete()
	hud.show_message("BOARD CLEAR", 1.4, Color(0.5, 1.0, 0.6))

	if use_campaign_mode and campaign_manager:
		campaign_manager.complete_level(score)

	await get_tree().create_timer(BOARD_TRANSITION_DELAY).timeout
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
	# SINGLE SOURCE OF TRUTH. This used to increment Game.current_level, then ask
	# campaign_manager.next_level() to advance ITS OWN counter, then read that
	# back -- two increments from two counters that drift apart. Levels jumped by
	# two. Game owns the level; the manager is told which one to start.
	current_level += 1
	if use_campaign_mode and campaign_manager:
		campaign_manager.start_level(current_level)

	build_board()
	reset_ball()

func _game_over():
	if is_game_over:
		return
	is_game_over = true
	ball.is_active = false
	powerup_manager.clear_all()
	audio_manager.play_game_over()
	game_over.emit()
	game_over_screen.show_game_over(score, current_level)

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

	if shake_intensity > 0.0:
		shake_intensity = move_toward(shake_intensity, 0.0, shake_decay * delta * maxf(shake_intensity, 1.0))
		if shake_intensity < 0.1:
			shake_intensity = 0.0
			camera.position = Vector2.ZERO
		else:
			camera.position = Vector2(
				rng.randf_range(-shake_intensity, shake_intensity),
				rng.randf_range(-shake_intensity, shake_intensity)
			)

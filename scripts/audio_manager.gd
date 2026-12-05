extends Node
class_name AudioManager

var paddle_hit_player: AudioStreamPlayer
var wall_hit_player: AudioStreamPlayer
var brick_hit_player: AudioStreamPlayer
var brick_destroy_player: AudioStreamPlayer
var powerup_spawn_player: AudioStreamPlayer
var powerup_collect_player: AudioStreamPlayer
var life_lost_player: AudioStreamPlayer
var explosion_player: AudioStreamPlayer
var board_complete_player: AudioStreamPlayer
var game_over_player: AudioStreamPlayer
var gunfire_player: AudioStreamPlayer
var zap_player: AudioStreamPlayer
var paddle_explode_player: AudioStreamPlayer
## The last-brick fuse hum: looped, faded in as the fuse burns down.
var voltage_player: AudioStreamPlayer

## In-game music, as the original had: F5 moves to the next tune, F6 switches
## music off and on. The tunes are our own (tools/gen_music.py).
const MUSIC_TRACKS := ["res://audio/music_1.ogg", "res://audio/music_2.ogg",
	"res://audio/music_3.ogg"]
const MUSIC_VOLUME_DB := -10.0
const SETTINGS_PATH := "user://dx_ball_settings.cfg"
var music_player: AudioStreamPlayer
var music_track: int = 0
var music_enabled: bool = true
## F7: sound effects off and on (the music has F6).
var effects_enabled: bool = true
const EFFECTS_OFF_DB := -80.0
var _music_streams: Array = []

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS

	board_complete_player = _create_player("res://audio/board_complete.wav")
	game_over_player = _create_player("res://audio/game_over.wav")

	paddle_hit_player = _create_player("res://audio/paddle_hit.wav")
	wall_hit_player = _create_player("res://audio/wall_hit.wav")
	brick_hit_player = _create_player("res://audio/brick_hit.wav")
	brick_destroy_player = _create_player("res://audio/brick_destroy.wav")
	powerup_spawn_player = _create_player("res://audio/powerup_spawn.wav")
	powerup_collect_player = _create_player("res://audio/powerup_collect.wav")
	life_lost_player = _create_player("res://audio/life_lost.wav")
	explosion_player = _create_player("res://audio/explosion.wav")
	gunfire_player = _create_player("res://audio/gunfire.wav")
	zap_player = _create_player("res://audio/zap.wav")
	paddle_explode_player = _create_player("res://audio/paddle_explode.wav")
	voltage_player = _create_player("res://audio/voltage.wav")
	# Pause holds the music where it is, and the fuse hum. The engine pauses a
	# PAUSABLE player when the game pauses and resumes it when play resumes,
	# telling it once each way. This node itself must run during pause (the
	# F-keys work at the pause screen), so these two opt back in.
	#
	# They used to be told every frame instead, from _process. In the browser
	# build each "not paused" restarts the sound on a new Web Audio source
	# without stopping the old one, so the music piled up a source a frame
	# until iOS Safari killed the page a brick or two into a game (D-062).
	voltage_player.process_mode = Node.PROCESS_MODE_PAUSABLE
	var hum = voltage_player.stream
	if hum is AudioStreamWAV:
		hum.loop_mode = AudioStreamWAV.LOOP_FORWARD
		hum.loop_begin = 0
		hum.loop_end = int(hum.get_length() * hum.mix_rate)

	music_player = AudioStreamPlayer.new()
	music_player.volume_db = MUSIC_VOLUME_DB
	music_player.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(music_player)
	for path in MUSIC_TRACKS:
		var tune = load(path)
		if tune is AudioStreamOggVorbis:
			tune.loop = true
		if tune:
			_music_streams.append(tune)
	_load_music_setting()

# ----------------------------------------------------------------------- music

func start_music():
	if not music_enabled or _music_streams.is_empty() or music_player.playing:
		return
	_play_track(music_track)

func stop_music():
	if music_player and music_player.playing:
		music_player.stop()

func next_track() -> int:
	"""F5: on to the next tune (and switch music on if it was off)."""
	if _music_streams.is_empty():
		return music_track
	music_track = (music_track + 1) % _music_streams.size()
	if not music_enabled:
		set_music_enabled(true)
	_play_track(music_track)
	return music_track

func toggle_music() -> bool:
	"""F6: music off, or back on. Returns the new state."""
	set_music_enabled(not music_enabled)
	if music_enabled:
		start_music()
	return music_enabled

func set_music_enabled(on: bool):
	music_enabled = on
	if not on:
		stop_music()
	_save_music_setting()

func _play_track(i: int):
	music_player.stream = _music_streams[i]
	music_player.play()
	# A tune picked at the pause screen (F5, F6) waits for play to resume.
	if not music_player.can_process():
		music_player.stream_paused = true

func toggle_effects() -> bool:
	"""F7: sound effects off, or back on. Returns the new state."""
	set_effects_enabled(not effects_enabled)
	return effects_enabled

func set_effects_enabled(on: bool):
	effects_enabled = on
	_apply_effects_volume()
	_save_music_setting()

func _apply_effects_volume():
	for child in get_children():
		if child is AudioStreamPlayer and child != music_player and child != voltage_player:
			child.volume_db = 0.0 if effects_enabled else EFFECTS_OFF_DB
	if voltage_player and not effects_enabled:
		voltage_player.stop()

func _load_music_setting():
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(SETTINGS_PATH) and cfg.load(SETTINGS_PATH) == OK:
		music_enabled = bool(cfg.get_value("audio", "music", true))
		effects_enabled = bool(cfg.get_value("audio", "effects", true))
	_apply_effects_volume()

func _save_music_setting():
	# Keep the rules (and anything else) already in the file.
	var cfg := ConfigFile.new()
	if FileAccess.file_exists(SETTINGS_PATH):
		cfg.load(SETTINGS_PATH)
	cfg.set_value("audio", "music", music_enabled)
	cfg.set_value("audio", "effects", effects_enabled)
	cfg.save(SETTINGS_PATH)

func _create_player(path: String) -> AudioStreamPlayer:
	var player = AudioStreamPlayer.new()
	var stream = load(path)
	if stream:
		player.stream = stream
	add_child(player)
	return player

func play_paddle_hit():
	if paddle_hit_player: paddle_hit_player.play()

func play_wall_hit():
	if wall_hit_player: wall_hit_player.play()

func play_brick_destroyed():
	if brick_destroy_player: brick_destroy_player.play()

func play_brick_damaged():
	if brick_hit_player: brick_hit_player.play()

func play_powerup_spawn():
	if powerup_spawn_player: powerup_spawn_player.play()

func play_powerup_collect():
	if powerup_collect_player: powerup_collect_player.play()

func play_life_lost():
	if life_lost_player: life_lost_player.play()

func play_board_complete():
	if board_complete_player: board_complete_player.play()

func play_game_over():
	if game_over_player: game_over_player.play()

func play_gunfire():
	if gunfire_player: gunfire_player.play()

func play_zap():
	if zap_player: zap_player.play()

func set_voltage(level: float):
	"""Play the fuse hum at `level` 0..1: from near-silent to full, rising a
	little in pitch, as the original's did over its countdown."""
	if voltage_player == null or voltage_player.stream == null or not effects_enabled:
		return
	# Paused, the hum is held, not "stopped": starting it again would play it
	# over the pause screen. The engine resumes it with the game.
	if not voltage_player.can_process():
		return
	var t := clampf(level, 0.0, 1.0)
	voltage_player.volume_db = lerpf(-36.0, 0.0, t)
	voltage_player.pitch_scale = lerpf(0.9, 1.25, t)
	if not voltage_player.playing:
		voltage_player.play()

func stop_voltage():
	# A held hum does not count as playing, but must be stopped all the same,
	# or it would resume with the game after the fuse had ended.
	if voltage_player and (voltage_player.playing or voltage_player.stream_paused):
		voltage_player.stop()

func is_voltage_playing() -> bool:
	return voltage_player != null and voltage_player.playing

func play_paddle_explode():
	if paddle_explode_player: paddle_explode_player.play()

func play_explosion():
	if explosion_player: explosion_player.play()

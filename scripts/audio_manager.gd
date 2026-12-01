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
	var hum = voltage_player.stream
	if hum is AudioStreamWAV:
		hum.loop_mode = AudioStreamWAV.LOOP_FORWARD
		hum.loop_begin = 0
		hum.loop_end = int(hum.get_length() * hum.mix_rate)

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
	if voltage_player == null or voltage_player.stream == null:
		return
	var t := clampf(level, 0.0, 1.0)
	voltage_player.volume_db = lerpf(-36.0, 0.0, t)
	voltage_player.pitch_scale = lerpf(0.9, 1.25, t)
	voltage_player.stream_paused = get_tree().paused
	if not voltage_player.playing:
		voltage_player.play()

func stop_voltage():
	if voltage_player and voltage_player.playing:
		voltage_player.stop()

func is_voltage_playing() -> bool:
	return voltage_player != null and voltage_player.playing

func play_paddle_explode():
	if paddle_explode_player: paddle_explode_player.play()

func play_explosion():
	if explosion_player: explosion_player.play()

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

func play_paddle_explode():
	if paddle_explode_player: paddle_explode_player.play()

func play_explosion():
	if explosion_player: explosion_player.play()

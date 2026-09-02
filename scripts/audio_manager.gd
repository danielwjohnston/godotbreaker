extends Node
class_name AudioManager

# Audio playback stubs (actual audio files to be added in polish phase)
func play_paddle_hit():
	print("[AUDIO] Paddle hit sound")

func play_wall_hit():
	print("[AUDIO] Wall hit sound")

func play_brick_destroyed():
	print("[AUDIO] Brick destroyed sound")

func play_brick_damaged():
	print("[AUDIO] Brick damaged sound")

func play_powerup_spawn():
	print("[AUDIO] Power-up spawn sound")

func play_powerup_collect():
	print("[AUDIO] Power-up collect sound")

func play_life_lost():
	print("[AUDIO] Life lost sound")

func play_board_complete():
	print("[AUDIO] Board complete sound")

func play_game_over():
	print("[AUDIO] Game over sound")

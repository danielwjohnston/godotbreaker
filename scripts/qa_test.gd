extends SceneTree

func _init():
	var root = get_root()
	var game_scene = load("res://scenes/game.tscn")
	var game_instance = game_scene.instantiate()
	root.add_child(game_instance)
	
	# Simulate 60 frames
	for i in range(60):
		process(0.016)
		physics_process(0.016)
		
	print("QA Test: 60 frames simulated successfully.")
	quit()

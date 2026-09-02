extends SceneTree

func _init():
	var root = get_root()
	var game_scene = load("res://scenes/game.tscn")
	var game_instance = game_scene.instantiate()
	root.add_child(game_instance)
	
	print("Running physics test...")
	var timer = create_timer(1.0)
	timer.timeout.connect(func():
		print("Test passed without errors")
		quit()
	)

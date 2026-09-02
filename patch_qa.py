with open('/Users/dwjohnston/Projects/dx-ball-godot/scripts/game.gd', 'r') as f:
    content = f.read()

funcs = """
	if OS.has_environment("QA_TEST"):
		get_tree().create_timer(1.0).timeout.connect(func(): get_tree().quit())
"""

content = content.replace('func _ready():\n', 'func _ready():\n' + funcs)

with open('/Users/dwjohnston/Projects/dx-ball-godot/scripts/game.gd', 'w') as f:
    f.write(content)

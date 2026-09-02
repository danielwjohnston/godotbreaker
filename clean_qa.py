with open('/Users/dwjohnston/Projects/dx-ball-godot/scripts/game.gd', 'r') as f:
    lines = f.readlines()

new_lines = []
for line in lines:
    if 'OS.has_environment("QA_TEST")' in line:
        continue
    if 'get_tree().create_timer(1.0).timeout.connect' in line:
        continue
    new_lines.append(line)

with open('/Users/dwjohnston/Projects/dx-ball-godot/scripts/game.gd', 'w') as f:
    f.writelines(new_lines)

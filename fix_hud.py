with open('/Users/dwjohnston/Projects/dx-ball-godot/scripts/hud.gd', 'r') as f:
    lines = f.readlines()

ready_idx = -1
container_idx = -1
for i, line in enumerate(lines):
    if line.strip() == "func _ready():":
        ready_idx = i
    if "var container = Control.new()" in line:
        container_idx = i
        break

# message_label block is lines 13 to 26
msg_block = lines[13:27]
del lines[13:27]

# now find container_idx again
for i, line in enumerate(lines):
    if "container.add_child(level_label)" in line:
        # insert after this
        for m in reversed(msg_block):
            lines.insert(i + 1, m)
        break

with open('/Users/dwjohnston/Projects/dx-ball-godot/scripts/hud.gd', 'w') as f:
    f.writelines(lines)

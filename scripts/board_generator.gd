extends Node
class_name BoardGenerator

var BrickScript = preload("res://scripts/brick.gd")

# ASCII Map: S=Standard, M=Multi-hit, E=Explosive, I=Invulnerable, space/dot=Empty
const CAMPAIGN_BOARDS = [
	# Level 1: The Basics
	[
		"  SSSSSSSS  ",
		" SSSSSSSSSS ",
		"SSSSSSSSSSSS",
		"SS  SSSS  SS",
		"SSSSSSSSSSSS"
	],
	# Level 2: Double Trouble
	[
		"MMMM    MMMM",
		"MMMM    MMMM",
		"    SSSS    ",
		"  SSSSSSSS  ",
		"    SSSS    "
	],
	# Level 3: Explosive Core
	[
		" SSSSSSSSSS ",
		" SSSMMMMSSS ",
		" SSSM  MSSS ",
		" SSSMEEMSSS ",
		" SSSSSSSSSS "
	],
	# Level 4: The Invulnerable Wedge
	[
		"I          I",
		"II        II",
		"III  SS  III",
		"MMI  SS  IMM",
		"MMMI    IMMM"
	],
	# Level 5: Checkerboard
	[
		"S S S S S S ",
		" M M M M M M",
		"S S S S S S ",
		" M M M M M M",
		"E E E E E E "
	],
	# Level 6: The Fort
	[
		"IIIIIIIIIIII",
		"ISSSSSSSSSSI",
		"IS   EE   SI",
		"IS MMMMMM SI",
		"ISSSSSSSSSSI"
	],
	# Level 7: Wings
	[
		"MM        MM",
		"MMM      MMM",
		"MMSM    MSMM",
		"MSSM    MSSM",
		"MSESSSSSSESM"
	],
	# Level 8: Cascade
	[
		"S           ",
		"SM          ",
		"SME         ",
		"SMEI        ",
		"SMEIS       "
	],
	# Level 9: Core Reactor
	[
		"    IIII    ",
		"  IISSSSII  ",
		"  ISEEESSI  ",
		"  IISSSSII  ",
		"    IIII    "
	],
	# Level 10: V
	[
		"M          M",
		"MM        MM",
		" MM      MM ",
		"  SMEEEMS   ",
		"   SSSSS    "
	],
	# Level 11: The Cage
	[
		"IIIMMMMIIIII",
		"I MEEEEEE  I",
		"I MM E EE  I",
		"II  MME   MI",
		"IIIIIIIIIIII"
	],
	# Level 12: Final Stand
	[
		"MMMMMMMMMMMM",
		"MEEEEEEEEEEM",
		"IMMMMMMMMMMI",
		"M SSSSSSSS M",
		"I IMMMMMMI I"
	]
]

func get_board_for_level(level: int) -> Array:
	var index = clamp(level - 1, 0, CAMPAIGN_BOARDS.size() - 1)
	return CAMPAIGN_BOARDS[index]

func create_board(level: int, bricks_container: Node, game_ref) -> int:
	var layout = get_board_for_level(level)
	var brick_count = 0
	
	# Assuming viewport is 640 wide. 12 cols * 40 width = 480. 
	# So offset by 80 to center.
	var start_x = 80.0
	var start_y = 60.0
	var brick_w = 40.0
	var brick_h = 20.0
	
	for row in range(layout.size()):
		var line_str = layout[row]
		for col in range(len(line_str)):
			var char = line_str[col]
			if char == " " or char == ".":
				continue
				
			var brick = BrickScript.new()
			brick.position = Vector2(start_x + col * brick_w + (brick_w/2), start_y + row * brick_h + (brick_h/2))
			bricks_container.add_child(brick)
			
			if char == "S":
				brick.setup("standard", 1, 10, Color.RED)
			elif char == "M":
				brick.setup("multi_hit", 3, 20, Color.BLUE)
			elif char == "E":
				brick.setup("explosive", 1, 50, Color.ORANGE)
			elif char == "I":
				brick.setup("invulnerable", 9999, 0, Color.GRAY)
				
			if char != "I":
				brick_count += 1
				
			brick.destroyed.connect(game_ref._on_brick_destroyed)
			brick.damaged.connect(game_ref._on_brick_damaged)
			
	return brick_count

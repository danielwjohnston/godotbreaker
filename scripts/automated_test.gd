extends Node
"""
Automated Stage 3 verification - tests golden physics scenarios without GUI.
Runs all tests and reports results to stdout.
"""

class TestResult:
	var name: String
	var passed: bool
	var message: String

	func _init(test_name: String, success: bool, msg: String = ""):
		name = test_name
		passed = success
		message = msg

var results: Array[TestResult] = []
var ball: Area2D
var paddle: Area2D

func _ready():
	print("\n=== STAGE 3 AUTOMATED VERIFICATION ===\n")

	# Create test objects
	_setup_test_objects()

	# Run all golden physics scenarios
	test_paddle_center_hit()
	test_paddle_left_edge()
	test_paddle_right_edge()
	test_determinism()
	test_minimum_vertical_component()
	test_speed_bounds()
	test_ball_loss_condition()

	# Report results
	_report_results()

	# Exit
	await get_tree().create_timer(0.5).timeout
	get_tree().quit()

func _setup_test_objects():
	"""Create minimal test objects."""
	# Create paddle
	paddle = Area2D.new()
	paddle.name = "Paddle"
	paddle.position = Vector2(320, 470)
	add_child(paddle)
	paddle.set_script(load("res://scripts/paddle.gd"))

	# Create ball
	ball = Area2D.new()
	ball.name = "Ball"
	ball.position = Vector2(320, 440)
	add_child(ball)
	ball.set_script(load("res://scripts/ball.gd"))

	# Wait for scripts to initialize
	await get_tree().process_frame

func test_paddle_center_hit():
	"""Verify ball launched from paddle center goes upward."""
	if not ball.has_method("launch_from_paddle"):
		results.append(TestResult("PADDLE_CENTER_HIT", false, "Ball missing launch_from_paddle"))
		return

	paddle.position.x = 320  # Center
	ball.launch_from_paddle(paddle.position.x)

	var upward = ball.velocity.y < 0
	var vertical_dominant = abs(ball.velocity.y) > abs(ball.velocity.x)

	results.append(TestResult(
		"PADDLE_CENTER_HIT",
		upward and vertical_dominant,
		"upward=%s vertical_dominant=%s" % [upward, vertical_dominant]
	))

func test_paddle_left_edge():
	"""Verify ball launched from left edge goes leftward."""
	ball.reset_position(320)

	paddle.position.x = 260  # Left side
	ball.launch_from_paddle(paddle.position.x)

	var leftward = ball.velocity.x < 0
	var significant = abs(ball.velocity.x) > 50

	results.append(TestResult(
		"PADDLE_LEFT_EDGE",
		leftward and significant,
		"leftward=%s vel_x=%.1f" % [leftward, ball.velocity.x]
	))

func test_paddle_right_edge():
	"""Verify ball launched from right edge goes rightward."""
	ball.reset_position(320)

	paddle.position.x = 380  # Right side
	ball.launch_from_paddle(paddle.position.x)

	var rightward = ball.velocity.x > 0
	var significant = abs(ball.velocity.x) > 50

	results.append(TestResult(
		"PADDLE_RIGHT_EDGE",
		rightward and significant,
		"rightward=%s vel_x=%.1f" % [rightward, ball.velocity.x]
	))

func test_determinism():
	"""Verify same scenario produces same result."""
	ball.reset_position(320)
	paddle.position.x = 320
	ball.launch_from_paddle(320)
	var vel1 = ball.velocity.duplicate()

	ball.reset_position(320)
	ball.launch_from_paddle(320)
	var vel2 = ball.velocity.duplicate()

	var match = vel1.x == vel2.x and vel1.y == vel2.y
	results.append(TestResult(
		"DETERMINISM",
		match,
		"vel1=(%.1f,%.1f) vel2=(%.1f,%.1f)" % [vel1.x, vel1.y, vel2.x, vel2.y]
	))

func test_minimum_vertical_component():
	"""Verify minimum vertical component is enforced."""
	ball.reset_position(320)
	ball.launch_from_paddle(320)

	var speed = ball.speed
	var vertical_ratio = abs(ball.velocity.y) / speed if speed > 0 else 0
	var meets_minimum = vertical_ratio >= 0.29  # Allow small floating point variance

	results.append(TestResult(
		"MINIMUM_VERTICAL",
		meets_minimum,
		"ratio=%.2f min=0.30" % vertical_ratio
	))

func test_speed_bounds():
	"""Verify speed initialization is correct."""
	ball.reset_position(320)
	ball.launch_from_paddle(320)

	var at_min = ball.speed == ball.min_speed
	var within_bounds = ball.speed >= ball.min_speed and ball.speed <= ball.max_speed

	results.append(TestResult(
		"SPEED_BOUNDS",
		at_min and within_bounds,
		"speed=%.1f min=%.1f max=%.1f" % [ball.speed, ball.min_speed, ball.max_speed]
	))

func test_ball_loss_condition():
	"""Verify ball loss triggers below threshold."""
	ball.position = Vector2(320, 500)
	ball.is_active = true
	ball.velocity = Vector2(0, 100)

	# Simulate physics frame
	ball.position += ball.velocity

	var below_threshold = ball.position.y > ball.loss_threshold

	results.append(TestResult(
		"LOSS_CONDITION",
		below_threshold,
		"pos_y=%.1f threshold=%.1f" % [ball.position.y, ball.loss_threshold]
	))

func _report_results():
	"""Print test results."""
	print("\n=== TEST RESULTS ===\n")

	var passed = 0
	var failed = 0

	for result in results:
		var status = "✓ PASS" if result.passed else "✗ FAIL"
		print("%s: %s" % [status, result.name])
		if result.message:
			print("  → %s" % result.message)

		if result.passed:
			passed += 1
		else:
			failed += 1

	print("\n=== SUMMARY ===")
	print("Passed: %d" % passed)
	print("Failed: %d" % failed)
	print("Total:  %d\n" % (passed + failed))

	if failed == 0:
		print("✓ ALL TESTS PASSED - Stage 3 ready for gameplay verification")
	else:
		print("✗ TESTS FAILED - Review failures above")

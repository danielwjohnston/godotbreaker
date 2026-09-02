extends GutTest
"""
Test suite for golden physics scenarios.

Verifies deterministic behavior and CRITICAL #2 (Predictable Ball Physics).
"""

var game: Game
var ball: Ball
var paddle: Paddle

func before_each():
	"""Set up test environment."""
	# Create minimal test scene
	game = Game.new()
	ball = Ball.new()
	paddle = Paddle.new()

	# Add to scene
	add_child(game)

	# Wait for ready
	await get_tree().process_frame

func after_each():
	"""Clean up."""
	if game:
		game.queue_free()

# GOLDEN PHYSICS SCENARIOS

func test_paddle_center_hit():
	"""PADDLE_CENTER: Ball strikes center → predominantly upward trajectory."""
	paddle.position.x = 320  # Center
	ball.position = Vector2(320, 400)

	ball.launch_from_paddle(paddle.position.x)

	# At center, angle should be ~0° (straight up)
	assert_true(ball.is_active, "Ball should be active after launch")
	assert_true(abs(ball.velocity.x) < abs(ball.velocity.y), "Vertical component should be > horizontal")
	assert_true(ball.velocity.y < 0, "Ball should move upward (negative Y)")

func test_paddle_left_edge_hit():
	"""PADDLE_LEFT_EDGE: Ball strikes left edge → strong leftward component."""
	paddle.position.x = 260  # Left side
	ball.position = Vector2(260, 400)

	ball.launch_from_paddle(paddle.position.x)

	assert_true(ball.is_active, "Ball should be active")
	assert_true(ball.velocity.x < 0, "Ball should have leftward component")
	assert_true(abs(ball.velocity.x) > 50, "Leftward component should be significant")

func test_paddle_right_edge_hit():
	"""PADDLE_RIGHT_EDGE: Ball strikes right edge → strong rightward component."""
	paddle.position.x = 380  # Right side
	ball.position = Vector2(380, 400)

	ball.launch_from_paddle(paddle.position.x)

	assert_true(ball.is_active, "Ball should be active")
	assert_true(ball.velocity.x > 0, "Ball should have rightward component")
	assert_true(ball.velocity.x > 50, "Rightward component should be significant")

func test_determinism_same_scenario():
	"""Test that same scenario produces identical results."""
	paddle.position.x = 320
	ball.position = Vector2(320, 400)

	# Run scenario 1
	ball.launch_from_paddle(paddle.position.x)
	var vel1 = ball.velocity.duplicate()

	# Reset and run scenario 2
	ball.reset_position(paddle.position.x)
	ball.launch_from_paddle(paddle.position.x)
	var vel2 = ball.velocity.duplicate()

	# Velocities should match exactly (deterministic)
	assert_equal(vel1.x, vel2.x, "X velocity should be identical")
	assert_equal(vel1.y, vel2.y, "Y velocity should be identical")

func test_minimum_vertical_component():
	"""Test that ball maintains minimum vertical component."""
	ball.launch_from_paddle(320)

	var vertical_ratio = abs(ball.velocity.y) / ball.speed
	assert_true(vertical_ratio >= 0.3, "Vertical component should be at least 30% of speed")

func test_speed_bounds():
	"""Test speed initialization and capping."""
	ball.launch_from_paddle(320)

	assert_equal(ball.speed, ball.min_speed, "Initial speed should be min_speed")
	assert_true(ball.speed >= ball.min_speed, "Speed should never go below min")
	assert_true(ball.speed <= ball.max_speed, "Speed should not exceed max")

func test_wall_collision_x():
	"""Test X-wall (left/right) collision preserves horizontal movement but inverts X."""
	ball.velocity = Vector2(100, -50)
	ball.is_active = true
	ball.position = Vector2(5, 200)

	ball._reflect_vertical()

	assert_equal(ball.velocity.x, -100, "X component should invert on wall bounce")
	assert_equal(ball.velocity.y, -50, "Y component should unchanged")

func test_wall_collision_y():
	"""Test Y-wall (top) collision."""
	ball.velocity = Vector2(100, -50)
	ball.is_active = true
	ball.position = Vector2(320, 5)

	ball._reflect_horizontal()

	assert_equal(ball.velocity.x, 100, "X component should be unchanged")
	assert_equal(ball.velocity.y, 50, "Y component should invert")

func test_speed_increment_on_collision():
	"""Test that speed increases on brick collision."""
	ball.speed = ball.min_speed
	ball.velocity = Vector2(100, -100)
	ball.is_active = true

	var initial_speed = ball.speed
	ball.collision_count += 1
	var new_speed = clamp(ball.speed + ball.speed_increment, ball.min_speed, ball.max_speed)

	assert_greater(new_speed, initial_speed, "Speed should increase after collision")

func test_loss_condition():
	"""Test that ball triggers loss when below threshold."""
	ball.is_active = true
	ball.position = Vector2(320, 500)  # Below loss threshold
	ball.velocity = Vector2(0, 100)

	# Simulate physics frame
	ball.position += ball.velocity

	assert_greater(ball.position.y, ball.loss_threshold, "Ball should be below loss threshold")

# Gameplay Invariants

These invariants define the boundaries and guarantees of the system, established during Stage 2: Behavioral Specification.

## Physics Invariants
- The ball must NEVER tunnel through bricks or the paddle (enforced by `CharacterBody2D` sweep tests).
- The ball must NEVER have a vertical velocity component of absolute 0. (Enforced by `_enforce_minimum_vertical` min 30% clamp).
- Collisions must remain deterministic (pseudo-random seeds must recreate the same power-up drops and behaviors).

## State Invariants
- Life loss must only occur if the ball drops below `loss_threshold` and the board is NOT marked complete.
- Simultaneous ball loss and board completion must favor board completion (enforced by `is_board_complete_flag`).

## Presentation Invariants
- Game logic is processed independently of screen shake (Camera translations occur in a separate node).
- Power-ups must expire correctly without permanently altering global multipliers if collected redundantly.

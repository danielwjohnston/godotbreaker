# POWER-UP SPECIFICATION

> **Scope.** This document specifies the **remixed** power-ups — the
> `modern_powerups` and `timed_powerups` addons (on in the All New preset).
> The original's power-ups, which Classic plays by, are in `docs/RULESETS.md`.

Baseline gameplay specification — **not optional embellishment**. The reference
set is the 18 modifiers shown on the original DX-Ball reference card: 15
beneficial or situational, 3 explicitly harmful.

Behaviour is a reference; no artwork, sound or code is copied. Icons and colours
here are our own.

## Taxonomy

| Class | Modifiers |
|---|---|
| **Paddle** | Expand Paddle, Shrink Paddle, Super Shrink, Grab Paddle, Shooting Paddle, Kill Paddle |
| **Ball** | Split Ball, Shrink Ball, Fast Ball, Slow Ball, FireBall |
| **Board** | Thru Brick, Set-Off Exploding, Level Warp, Zap Bricks, Multiply Exploding, Falling Bricks |
| **Resource** | Extra Life |

## Duration semantics

Three distinct kinds. Conflating them is a design error.

- **INSTANT** — fires once, changes state, then is done. No timer, nothing to
  expire: Extra Life, Kill Paddle, Level Warp, Zap Bricks, Set-Off Exploding,
  Multiply Exploding.
- **TIMED** — alters game state for a bounded period, then restores: Expand,
  Shrink, Super Shrink, Fast Ball, Slow Ball, Shrink Ball, FireBall, Thru Brick,
  Grab Paddle, Shooting Paddle, Falling Bricks.
- **STRUCTURAL** — changes how many entities the simulation manages. Not a
  status flag: **Split Ball**.

## Split Ball is architectural, not a status effect

Once active the game maintains multiple independent ball instances. Critically:

> Losing one ball must NOT cost a life while another ball remains in play.

Implemented in `Game._on_ball_lost()`: when the primary ball is lost, an
in-play extra is promoted to primary and no life is deducted. A life is spent
only when no ball remains. Asserted by the `[lives]` and `[multiball]` checks in
`scripts/gameplay_test.gd`.

## Conflict rules

- Paddle-width modifiers are mutually exclusive; acquiring one cancels any other
  and applies its own width **absolutely**. Never by inverse arithmetic — the
  original bug multiplied speed by 0.5 on pickup and by 2.0 on expiry, which
  corrupted any change that happened in between.
- Ball-speed modifiers are likewise exclusive and applied as a *multiplier* kept
  separate from the collision speed ramp, so the ramp survives a modifier.
- FireBall supersedes Thru Brick while both are active (FireBall destroys
  outright; Thru Brick only passes through).
- Re-acquiring an active TIMED modifier refreshes its timer; it does not stack.
- `clear_all()` on life loss and board change restores every modifier and
  removes extra balls.

## The 18

| # | Modifier | Class | Kind | Behaviour | Status |
|---|---|---|---|---|---|
| 1 | Expand Paddle | Paddle | TIMED | Paddle widens to 100px | **DONE** |
| 2 | Shrink Paddle | Paddle | TIMED | Paddle narrows to 38px | **DONE** |
| 3 | Super Shrink | Paddle | TIMED | Paddle narrows to 24px — harsher than Shrink | **DONE** |
| 4 | Grab Paddle | Paddle | TIMED | Ball sticks on contact; click/SPACE releases it, letting the player aim | **DONE** |
| 5 | Shooting Paddle | Paddle | TIMED | Paddle gains guns; fire upward to destroy bricks directly | **DONE** |
| 6 | Kill Paddle | Paddle | INSTANT | **Harmful.** Destroys the paddle; costs a life immediately | **DONE** |
| 7 | Split Ball | Ball | STRUCTURAL | Spawns additional independent balls | **DONE** |
| 8 | Shrink Ball | Ball | TIMED | Ball radius reduced; harder to track | **DONE** |
| 9 | Fast Ball | Ball | TIMED | Ball speed multiplier increased | **DONE** |
| 10 | Slow Ball | Ball | TIMED | Ball speed multiplier reduced | **DONE** |
| 11 | FireBall | Ball | TIMED | Ball destroys bricks outright and does not bounce off them | **DONE** |
| 12 | Thru Brick | Board | TIMED | Ball penetrates destructible bricks instead of bouncing | **DONE** |
| 13 | Set-Off Exploding | Board | INSTANT | Detonates every explosive brick on the board, with chain reactions | **DONE** |
| 14 | Level Warp | Board | INSTANT | Immediately completes the board without clearing it | **DONE** |
| 15 | Zap Bricks | Board | INSTANT | Destroys a selection of bricks outright | **DONE** |
| 16 | Multiply Exploding | Board | INSTANT | Converts standard bricks to explosive, raising cascade potential | **DONE** |
| 17 | Falling Bricks | Board | TIMED | **Harmful.** The brick field descends toward the paddle | **DONE** |
| 18 | Extra Life | Resource | INSTANT | +1 life | **DONE** |

## Harmful modifiers

Kill Paddle, Super Shrink and Falling Bricks are hazards. They are dropped from
the same pool as beneficial pickups, so a falling capsule carries risk and the
player must decide whether to catch it — this tension is a core part of the
original's feel, not a bug.

Drop rate is `Game.POWERUP_DROP_CHANCE` per destroyed brick, drawn from the
seeded RNG so a given seed reproduces the same run.

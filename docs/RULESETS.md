# RULE SETS — Classic, Combo, All New

The game plays by the **original DX-Ball 1.07 rules** unless you switch on
addons. Everything this project built on top of the original is an addon with
its own toggle on the title menu's **Rules & Addons** screen.

| Preset | What it is |
|---|---|
| **Classic** | Every addon off: the original's rules. The default with no saved settings. |
| **Combo** | The original's rules plus three feel/quality addons: paddle english & spin, smart capsule drops, quick anti-stall. |
| **All New** | Every addon on: this project's own rules, as they were before the classic rework. |
| **Custom** | Any other mix. Reached by ticking individual addons. |

Settings persist in `user://dx_ball_settings.cfg`. Code: `scripts/rules.gd`.
Rules change only between games: gameplay reads them at each decision.

**Provenance.** Classic numbers come from the decompiled, function-matched
reconstruction of `DXBALL.EXE` v1.07 (github.com/N0zoM1z0/dx-ball), read as a
reference for behaviour and numbers. No code, artwork, audio or board layouts
were taken. Boards, art and sound remain this project's own. See
`docs/DXBALL_REFERENCE.md`, Addendum 3.

---

## Addons

Each row is what turning the addon ON changes, relative to Classic.

| Addon | Classic (off) | Addon (on) |
|---|---|---|
| `english_spin` — Paddle english & spin | Paddle motion has no effect on the ball. | A moving paddle adds angle; an accelerating one adds curving spin. |
| `smooth_angles` — Smooth return angles | 8 fixed return angles (below). Serve always 75°. | Continuous ±60° by impact point; serves from centre; anti-vertical bias. |
| `modern_speed` — Modern speed curve | Integer speed levels 4–9 (below). Fast/Slow change the level instantly. | 320 → 640 px/s, +9 every 8 impacts. Fast/Slow are ×1.45 / ×0.62 multipliers. |
| `timed_powerups` — Timed power-ups | Effects last until a life is lost or the board changes. | Effects expire after 8–16 s (`powerup_manager.gd` `DURATIONS`). |
| `modern_powerups` — Remixed power-ups | The original's effects (below). | This project's versions, documented in `docs/POWERUP_INTERACTIONS.md`. Explosions damage within a 46 px radius instead of destroying the 3×3 block. |
| `smart_drops` — Smart capsule drops | 20 % per brick, one capsule on screen at a time, the original's odds. | 15 % per brick, any number at once, equal odds, never a capsule that would do nothing. |
| `straight_capsules` — Straight-falling capsules | Capsules leave with the ball's motion and arc under gravity. | Capsules fall straight down at 130 px/s. |
| `modern_scoring` — Modern scoring | 2 × speed level per hit (below). No board bonus. | Brick values (10 / 20–40 / 50) × 0.7–2.2 by speed, +1000 per board. |
| `quick_lightning` — Quick anti-stall | Last-brick fuse and 300-bounce zap (below). | Lightning takes the lowest brick after 18 s with no kill, then every 5 s. |

---

## Classic rules (the original)

### Ball

- Moves in **whole pixels per frame at 60 fps**. Speed is an integer **level 4–9**; a
  serve starts at level 5.
- Velocity = `(trunc(cos·level·1.2), −trunc(sin·level))` px/frame, from tables
  holding `int(value·1024)` computed with π = 3.14159. Level 5 at 75° is
  `(1,−4)`; at 135° `(−4,−3)`. Speed therefore varies a little by angle — that is
  the original's feel, and it is kept.
- **Paddle zones.** The impact point as a fraction of paddle width from the left
  edge picks one of 8 angles (0° = right, 90° = straight up):

  | ≤ 0.07 | ≤ 0.20 | ≤ 0.35 | ≤ 0.50 | ≤ 0.65 | ≤ 0.80 | ≤ 0.93 | above |
  |---|---|---|---|---|---|---|---|
  | 150° | 135° | 120° | 105° | 75° | 60° | 45° | 30° |

  There is no vertical angle, so no anti-stall bias is needed.
- **Serve.** A fresh ball rests just right of the paddle's centre, so every serve
  leaves at 75°, up and to the right.
- **Speed ramp.** Every wall or brick strike counts. On a paddle touch, if the
  count is over 40, the level rises by one (max 9) and the count resets.
- **Bounces** only flip the sign of dx or dy, so the components survive exactly.
- **Paddle.** Base width **73 px** (inferred — see the deviations table), at
  y = 450. Expand steps it to 146, 219, 292.
- **Grab.** The ball is held where it lands, no further out than 80 % of the
  half-width, and keeps its level through the release.

### Power-ups

No timers. Every lasting effect ends when a life is lost or the board changes.

| Capsule | Original behaviour |
|---|---|
| Expand Paddle | Below base width → base; otherwise + one base width, max 4×. |
| Shrink Paddle | At or below base → half base, rounded down (36 px); otherwise − one base width. |
| Super Shrink | Half the base width, rounded down (36 px). |
| Grab Paddle | Every paddle touch holds the ball; click releases. |
| Shooting Paddle | Each click fires a pair, if that keeps ≤ 6 bullets in the air. Bullets 8 px/frame. A click on a parked ball serves **and** fires. |
| Kill Paddle | Lose a life. |
| Split Ball | **Every** ball in play gains a twin flying the mirror direction (1→2→4…). A held ball's twin is held one level slower. Safety cap 64 balls. |
| Shrink Ball | Small ball. Replaces Fireball (they share one sprite slot). |
| Fast Ball | +2 levels, max 9. Instant. |
| Slow Ball | Level 4. Instant. Also turns a shrunken ball back to normal size. |
| FireBall | Still bounces, but every brick it touches — indestructible ones too — becomes an explosive and goes off. Replaces Shrink Ball. |
| Thru Brick | Passes through every brick, indestructible ones too, destroying each outright. Bullets pierce too. |
| Set-Off Exploding | Every explosive brick goes off. |
| Multiply Exploding | Every explosive brick turns its four neighbours explosive — **empty cells included**, which grow new charges. |
| Zap Bricks | Indestructible bricks turn breakable, multi-hit bricks go to their last hit, Falling Bricks stops. Destroys nothing. |
| Falling Bricks | Each paddle touch drops every brick with an empty cell below it by one row. The grid floor (the 14th row, ending at y = 340, well above the paddle at 450) stops it. |
| Level Warp | Advance to the next board. |
| Extra Life | +1 life (max 20). **Also disarms Guns, Grab and Thru Brick** — an original quirk, kept. |

**Explosions** destroy the 3×3 block around them outright — indestructible
bricks included. Only explosive neighbours carry the chain on.

### Capsule drops

- A destroyed brick drops a capsule **1 time in 5**, and only if **no capsule is
  already falling**.
- Odds: one roll in 19. Expand has two slots (≈ 10.5 %). Slots 0 and 1 are Extra
  Life and Level Warp one time in five (≈ 1 % each); otherwise Kill Paddle, which
  ends up ≈ 13.7 %. Every other capsule ≈ 5.3 %.
- **Flight.** Off a ball hit, a capsule takes the ball's dx and half its dy
  (before the bounce), so it often pops upward first. Off a bullet: dx −1..1,
  upward. Off a blast: dx −2..2, upward. Gravity adds 1 px/frame every 21 frames.
  Capsules bounce off the side walls and the ceiling.
- Catching any capsule scores +100.

### Scoring

| Event | Points |
|---|---|
| Ball hit that damages or destroys a brick | 2 × speed level (10 at level 5, 18 at level 9) — **every** hit on a multi-hit brick |
| Bullet hit | 4 |
| A brick going off in a blast (lightning included) | 4 |
| An explosive brick set off by a ball or bullet | its hit, plus 4 for its own blast |
| Set-Off Exploding | 4 per charge for the hit, plus 4 per blast |
| Catching a capsule | 100 |
| Clearing a board | 0 |

### Anti-stall

- **Last brick.** When exactly one brick remains, a fuse of 40–60 s (random)
  starts; when it burns down, lightning takes the brick. Any other count disarms it.
- **300 strikes.** A ball that strikes walls or bricks 300 times without touching
  the paddle triggers Zap Bricks.

### Lives and campaign

- 3 lives. Extra lives come only from the capsule; max 20.
- Losing a life keeps the board as it is, clears every effect, capsule and bullet,
  and serves a new level-5 ball.
- **Clearing the last board ends the run** with a "CAMPAIGN COMPLETE" screen (D-040).

---

## Bricks

| Letter | Brick | Original behaviour |
|---|---|---|
| `S` | Standard | One hit. |
| `M` | Multi-hit | Three hits; every hit scores. |
| `E` | Explosive | Its blast takes the 3×3 block around it. |
| `I` | Steel | Indestructible (Thru, blasts and Zap aside). |
| `V` | Invisible | Not drawn; the first hit reveals it as an ordinary brick and scores, the second destroys it. Zap reveals it. |
| `R` | Hardening | The first hit turns it to steel, which counts as clearing it and scores. Zap turns it ordinary; Thru or a blast destroys it first. |

Invisible bricks appear from board 30 and hardening ones from board 34. The
suite checks every board stays winnable even once every hardening brick is
steel.

## Known deviations from the original

All deliberate. None of them is hidden by a toggle.

| Area | Original | Here |
|---|---|---|
| Brick grid | 20 × 20 cells of 30 × 15 px | 12 × 14 cells of 40 × 20 px — our boards are authored for it |
| Board content | `DEFAULT.BDS` layouts | Our own 50 boards (not copied) |
| Art, sound, music | The original's sprites, WAVs and MIDI tunes | Our own: drawn and synthesised from code |
| Paddle base width | Stored in the original's sprite file (not available) | **73 px, inferred**: the reconstruction records 146 in a live run and 219 in its fixtures, 2× and 3× of 73 — the only integer base from which both are reachable. The remixed rules keep 60. |
| Last-brick fuse | Wall-clock time | Game time, so it stops while paused |

Closed on 2026-12-01: invisible and hardening bricks, the rising fuse hum, the
5 px capsule-catch inset, blast chains spreading a step every 4 frames, no
capsule roll for bricks Thru smashes early, and a fireball that looks like one.

Everything else in "Classic rules" above is asserted in `scripts/gameplay_test.gd`
(sections headed `classic:`).

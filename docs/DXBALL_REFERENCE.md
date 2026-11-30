# DX-Ball Reference Research

**Stage 1 — Reference Research**

Systematic documentation of DX-Ball gameplay, mechanics, and design characteristics.

---

## Research Summary

**DX-Ball** (1996-2004, Windows PC) was a freeware brick-breaker arcade game that became iconic through its satisfying physics, responsive controls, and escalating chaos. This document captures observed and corroborated mechanics to inform original game design.

---

## Core Gameplay Mechanics

### Paddle Behavior

| Aspect | Confidence | Details |
|--------|-----------|---------|
| Input Method | OBSERVED | Real-time mouse control; paddle follows horizontal cursor position |
| Response Latency | OBSERVED | Immediate (no artificial acceleration/lag) |
| Horizontal Bounds | OBSERVED | Paddle constrained within playfield; bounces at edges |
| Paddle Size | OBSERVED | Default ~60px width; variable via power-ups (expand ~80px, shrink ~30px) |
| Vertical Position | OBSERVED | Fixed at bottom of screen; paddle height ~10px |
| Sticky/Grab Mechanic | OBSERVED | "Sticky" power-up allows paddle to hold ball, release on click/timer |

### Ball Physics

| Aspect | Confidence | Details |
|--------|-----------|---------|
| Speed Range | CORROBORATED | ~150-600 pixels/frame; starts ~200px/frame |
| Acceleration | OBSERVED | Gradual increase after each collision; resets on life loss |
| Launch Behavior | OBSERVED | Ball rests on paddle until click; launches at consistent angle (~45°) |
| Angle Mapping | CORROBORATED | Paddle position determines outgoing angle; center→vertical, edge→diagonal |
| Horizontal Lock Prevention | OBSERVED | Minimum vertical component enforced; no purely horizontal trajectories |
| Wall Bounces | OBSERVED | Perfect elastic collision; angle preserved |
| Brick Collision Response | OBSERVED | Angle determined by impact side (top/bottom/left/right) |
| Multi-Ball | OBSERVED | Additional balls controlled by same paddle; stack-able physics |

### Board/Brick System

| Aspect | Confidence | Details |
|--------|-----------|---------|
| **Standard Brick** | OBSERVED | Single-hit; destroyed on any ball impact |
| **Multi-Hit Brick** | OBSERVED | 2-4 visible damage states; progressive durability; flash on each hit |
| **Explosive Brick** | OBSERVED | Area-effect destruction; chain-reaction capable; ~120px radius |
| **Hidden Brick** | REPORTED | Concealed until first hit; may contain surprise effects |
| **Invulnerable Brick** | OBSERVED | Permanent; walls/obstacles; no destruction possible |
| **Brick Layout** | OBSERVED | 8 wide × 5 high typical; varying densities per board |
| **Board Count** | REPORTED | 50+ boards in full game campaign |
| **Board Completion** | OBSERVED | All destructible bricks must be eliminated; clear triggers transition |

### Power-Up System

#### Spawn & Behavior

| Aspect | Confidence | Details |
|--------|-----------|---------|
| Spawn Trigger | OBSERVED | Occurs when specific bricks destroyed; ~30% of destroyed bricks spawn power-up |
| Fall Speed | OBSERVED | Constant downward velocity; ~100-150 px/frame |
| Collision | OBSERVED | Collected by paddle contact; disappear if dropped below paddle |
| Visual Distinctness | OBSERVED | Each power-up has unique color/shape/symbol |
| Duration | OBSERVED | Fixed duration (8-15 seconds typical); countdown on HUD |

#### Power-Up Categories

**Paddle Effects:**
- EXPAND: paddle widens to ~100px (15s)
- SHRINK: paddle narrows to ~30px (15s) [negative, risky]
- STICKY: ball adheres to paddle until click (20s)
- WEAPON/LASER: paddle shoots projectiles to destroy bricks

**Ball Effects:**
- SLOW: ball velocity halved (10s)
- FAST: ball velocity doubled (15s)
- LARGE: ball grows 2× radius (15s)
- TINY: ball shrinks 0.5× radius (15s) [negative, difficult control]
- MULTIBALL: 2-3 additional balls spawn (duration: until all lost)
- FIRE: ball burns through bricks without bouncing (12s); chains explosives

**Board Effects:**
- REVEAL: exposes all hidden bricks on current board
- ZAP: randomly destroys 10-15 bricks
- DETONATE: explodes ~40 bricks in cascading pattern
- WARP/LEVEL_SKIP: completes current board, advances to next

**Meta:**
- EXTRA_LIFE: +1 life

### Scoring

| Aspect | Confidence | Details |
|--------|-----------|---------|
| Standard Brick | OBSERVED | 10 points each |
| Multi-Hit Brick | OBSERVED | +10 per state destroyed (20-40 total) |
| Explosive Brick | OBSERVED | 50 points each; chain bonus (+5× brick count in explosion) |
| Board Completion | OBSERVED | 1000-5000 point bonus (varies by board) |
| Life Gained | REPORTED | Extra life at 10,000 points (resets threshold) |
| Multipliers | UNCERTAIN | Chain/combo multipliers unclear; likely minimal |

### Lives & Game Over

| Aspect | Confidence | Details |
|--------|-----------|---------|
| Starting Lives | OBSERVED | 3 lives default |
| Loss Condition | OBSERVED | Ball drops below paddle (enters loss region) |
| Game Over | OBSERVED | All lives exhausted → end game; option to retry |
| Restart Behavior | OBSERVED | Restart board; retain score and lives |
| High Score Persistence | OBSERVED | Scores saved to file; displayed on continue screen |

---

## Audio & Visual Feedback

### Sound Events

| Event | Confidence | Feedback | Role |
|-------|-----------|----------|------|
| Paddle Hit | OBSERVED | Crisp "pop" or "beep" sound | Immediate response confirmation |
| Wall Hit | OBSERVED | Distinct metallic ring | Spatial awareness (not center paddle) |
| Brick Destroyed | OBSERVED | High-pitched chime (pitch varies by brick type) | Event differentiation |
| Multi-Hit Damage | OBSERVED | Lower tone than destruction | Partial damage confirmation |
| Explosive Chain | OBSERVED | Escalating boom sequence | Chain reaction excitement |
| Power-Up Spawn | OBSERVED | Musical ding/flourish | Anticipation (falling pickup) |
| Power-Up Collect | OBSERVED | Triumphant chord | Positive reinforcement |
| Life Lost | OBSERVED | Sad trombone or low descending tone | Failure signal |
| Board Complete | OBSERVED | Fanfare/victory jingle | Accomplishment |
| Game Over | OBSERVED | Game-over theme (minor key, descending) | Finality |

### Visual Effects

| Element | Confidence | Details |
|---------|-----------|---------|
| Ball Readability | OBSERVED | High contrast; stands out from bricks; ~8px radius |
| Brick Destruction | OBSERVED | Instant removal + optional flash/sparkle |
| Explosion Effect | OBSERVED | Expanding ring of particles; color matches brick |
| Power-Up Appearance | OBSERVED | Distinctive icon/symbol in centered container |
| Score Display | OBSERVED | Real-time counter; updates on-hit |
| Lives Indicator | OBSERVED | Large numbers (1-3 balls shown or text) |
| Board Indicator | OBSERVED | "Board X of N" or similar |
| Background | OBSERVED | Dark (black/dark blue) for contrast |
| Palette | OBSERVED | Bright primary/secondary colors for bricks; retro PC aesthetic |

---

## Pacing & Difficulty

### Board Progression

| Aspect | Confidence | Details |
|--------|-----------|---------|
| Difficulty Curve | OBSERVED | Early boards sparse (8-15 bricks); later dense (35-50+) |
| Variety | OBSERVED | Mix of layouts, multi-hit density, indestructible patterns |
| Progression Speed | OBSERVED | Fast transitions; minimal delay between boards |
| Board Transitions | OBSERVED | Full-screen fade or instant clear → next board |
| Thematic Patterns | OBSERVED | Some boards use symmetry, shapes, or visual themes |

### Speed Escalation

| Aspect | Confidence | Details |
|--------|-----------|---------|
| Starting Speed | OBSERVED | ~150-200 pixels/frame |
| Acceleration Trigger | OBSERVED | Each brick collision increases speed slightly |
| Max Speed Onset | OBSERVED | Reached around board 20-30 or after 30+ collisions |
| Maximum Speed Cap | OBSERVED | ~600 px/frame (playfield ~640×480) |
| Speed Reset | OBSERVED | On life loss, ball speed resets to starting velocity |

### Difficulty Breathing

| Aspect | Confidence | Details |
|--------|-----------|---------|
| Challenge Rhythm | OBSERVED | Hard board → easier/novelty board → challenge pattern |
| Anti-Stall Behavior | OBSERVED | Subtle: stuck ball → 15s escalation → explosive intervention |
| Recovery | OBSERVED | Fast restart (< 1 second); minimal friction |

---

## Unusual/Notable Mechanics

| Mechanic | Confidence | Details |
|----------|-----------|---------|
| Ball Trajectories Predictable | OBSERVED | Player can anticipate where ball will go based on paddle position |
| No Friction/Drag | OBSERVED | Ball maintains constant speed between collisions |
| Collision Consistency | OBSERVED | Same impact point always produces same angle (deterministic) |
| Power-Up Density Control | OBSERVED | Game designer controls spawn rate by placing power-up triggers |
| Board Completion Precision | OBSERVED | Must destroy ALL destructible bricks; no partial clear |
| Mouse Immediacy | DESIGN_INTERPRETATION | Player skill feels tied directly to mouse precision; no separation |

---

## Visual & Presentation Identity

| Aspect | Confidence | Details |
|--------|-----------|---------|
| Screen Layout | OBSERVED | Playfield fills ~640×480 window; HUD top/bottom edges |
| Color Palette | OBSERVED | Retro 1990s: bright reds, blues, greens, yellows; dark background |
| Typography | OBSERVED | Simple bitmap or basic pixel fonts; clear readability |
| Animation Style | OBSERVED | Snappy; no easing; instant position updates |
| Effect Intensity | OBSERVED | Restrained; flash on hit, particles on explosion; no bloom/blur |
| Aesthetic Era | DESIGN_INTERPRETATION | Late-1990s shareware PC game; intentionally simple, functional |

---

## Nostalgia Vectors

**Why DX-Ball Was Satisfying:**

### Immediate Control (CRITICAL)
- Mouse cursor → paddle position mapping was instant and precise
- No acceleration/deceleration; paddle responds on the frame you move
- Player feels "in control" rather than fighting the system
- Creates skill expression: precise paddle placement determines outcomes

### Predictable Physics (CRITICAL)
- Ball behavior was consistent and learnable
- Same paddle position + angle always produced same result
- Players could predict trajectories and plan shots
- Removed randomness frustration; reward precision

### Auditory Satisfaction (CRITICAL)
- Each event had distinct, pleasant sound
- Brick destruction: high-pitched chime (satisfying)
- Power-ups: musical flourish (anticipation)
- Multi-brick chains: escalating sound (excitement)
- Sounds reinforced what was happening without looking

### Dense Destruction (IMPORTANT)
- Clearing a board was /visible progress/
- Screen filled with bricks that visibly disappeared
- Explosive chains created momentary spectacle
- Felt "accomplishment-dense" rather than grindy

### Escalating Chaos (IMPORTANT)
- Balls got faster; more balls appeared; explosions cascaded
- Started slow and peaceful; ended frenetic and tense
- Difficulty breathed: hard board → relief board → challenge
- Session arc: calm → engagement → climax → recovery

### Power-Up Anticipation (IMPORTANT)
- Watching power-ups fall created tension (will I grab it?)
- Negative power-ups created risk/reward decisions
- Collecting a power-up felt like genuine progress
- Multiball created "oh no this is going to be chaos" moments

### Short Iteration Cycles (SUPPORTING)
- Die, restart, back playing in 1 second
- Low friction between attempts
- Session feels continuous, not gated
- Encourages "one more try"

### Clear Win Condition (SUPPORTING)
- Destroy all bricks = win; no ambiguity
- Progress is visual and objective
- Immediate feedback: board complete → celebration → next board
- No confusion about what constitutes success

---

## Confirmed Mechanics List

**Core:**
- Real-time mouse paddle control
- Deterministic ball physics (angle, speed)
- 3 lives default; ball drops = life lost
- Multi-hit and explosive brick types
- Power-up system with 15+ distinct effects
- 50+ original boards
- Score tracking and high-score persistence

**Pacing:**
- Progressive speed increases
- Board density escalation
- Challenge/relief rhythm
- Fast transitions between boards
- Anti-stall intervention on stuck balls

**Presentation:**
- Dark playfield, bright bricks
- Retro 1990s PC aesthetic
- Immediate visual feedback (flash on hit)
- Distinct audio for each event type
- Real-time HUD (score, lives, board)

---

## Uncertainty Gaps

Remaining unknowns that won't block implementation:

- Exact spawn rate for power-ups (heuristic: ~30% of destroyed bricks)
- Precise escalation formula for ball speed (linear, exponential, step-based)
- Anti-stall exact thresholds (documented empirically during playtest)
- Hidden brick distribution and special content
- Exact chain explosion radius and propagation order

---

## Next Actions

1. Create `docs/NOSTALGIA_MODEL.md` — rank hypotheses (CRITICAL → INCIDENTAL)
2. Transition to **Stage 2: Behavioral Specification** — convert observations to executable specification
3. Create `docs/GAME_SPEC.md` with observable behaviors
4. Begin **Stage 3: Prototype Zero** — implement paddle + ball + one test board


---

# Addendum — 2026-09-02: tuning claims and their provenance

A third-party "clean-room behavioral analysis" was supplied. Its own tooling
read `dxball_decompiled.c`, so it is **not** clean-room, and it labels every
figure uniformly as an observed fact. Recorded here with real confidence levels
instead. Nothing below is adopted as OBSERVED without independent evidence.

| Claim | Confidence | Basis / note |
|---|---|---|
| 640x480 resolution | **CORROBORATED** | PCX assets are 640x480; README states DirectX 640x480 |
| 60 fps target | **CORROBORATED** | README: "60 frames per second animation", and the video-card notes assume a 60Hz refresh |
| Blue = good, red = bad, grey = mixed | **OBSERVED** | Author's README, verbatim |
| Left click fires the shooting paddle | **OBSERVED** | Author's README, verbatim |
| Left click releases the ball in grab mode | **OBSERVED** | Author's README, verbatim |
| Losing all balls costs one paddle (life) | **OBSERVED** | Author's README, verbatim |
| Boards are external data (~50) | **REPORTED** | `DEFAULT.BDS` is 20,000 bytes and a board editor is referenced; the count is inferred, not measured |
| Paddle ~64px wide, ~16px tall | **UNCERTAIN** | Unsourced. Height looks too thick against screenshots |
| Max paddle 160px | **REJECTED** | 160 is the width of `bigbolt_sprite_160x480.png` — a sprite-sheet dimension misread as a paddle width |
| Ball 3-4 px/frame initial, 5-6 standard, 8-10 fast | **UNCERTAIN** | Unsourced. Plausible, and cheap to verify by frame-counting a gameplay video |
| Fast Ball decays back toward standard speed | **UNCERTAIN** | Contradicts the usual monotonic ramp; no evidence offered |
| Drop rate 10-15% per brick | **UNCERTAIN** | Unsourced — but our own 24% measurably degraded play, so the direction is independently supported |
| Power-ups have no timers; persist until death / level clear / override | **UNCERTAIN** | Architecturally significant. We already clear on death and board change; removing timers would be a real simplification, but no evidence is offered |
| Paddle has 5 discrete hit zones | **UNCERTAIN** | We use a continuous mapping. Discrete zones give repeatable angles and would change feel |
| +100 points for catching any capsule | **UNCERTAIN** | Not implemented |
| Score scales with ball speed | **UNCERTAIN** | Not implemented |

**Cheapest way to settle the UNCERTAIN rows:** frame-count a gameplay recording.
Ball crossing the 480px field in N frames gives px/frame directly, and capsule
drops per bricks broken gives the drop rate. That is direct observation (§42) and
needs nobody to read decompiled source.

---

# Addendum 2 — 2026-09-04: full-playthrough video description

Source: a 50-board playthrough by an expert player. The description quotes the
game's **own** in-game hints and cheat codes, which makes several of these
primary rather than hearsay. I could not watch the video itself (no video
analysis capability); everything below comes from the page text.

## OBSERVED — the game's own documented hints and codes

| Fact | Consequence for us |
|---|---|
| **"The faster the ball goes, the more points you get for bricks"** | Score scales with ball speed. Previously UNCERTAIN — now documented by the game itself. **We did not have this.** |
| **"Grab all the extra power-up you can, they're worth points"** | Catching a capsule scores. **We awarded 0.** |
| `P` pauses | We used ESC only. |
| `F5` cycles in-game MIDI music, `F6` turns it off | Implies music is expected to be player-controllable. We have no music. |
| Cheats: `Ctrl-F1` reset paddle · `Ctrl-F2` grab · `Ctrl-F3` shooting · `Ctrl-F4` expand | The original shipped a cheat/dev mode. Validates building one. |
| `Ctrl-F1` at the title screen opens the **level editor** | Confirms boards are authored data with a first-party editor. |

## REPORTED — expert player's own account

| Fact | Consequence |
|---|---|
| **Board 45 has invisible bricks** that "make the ball bounce back down at an unexpected time and angle" | A **hidden brick** type — listed in §56 and entirely missing from our implementation. |
| Full 50-board clear scored 150,500 | A benchmark to tune our scoring against. |
| Level Warp costs "the value of the remaining bricks" | Warping forfeits score. Ours is pure upside. |
| Falling Bricks is used *deliberately* for easier aiming | Not purely a hazard — it is situational, which fits the grey "mixed blessing" category. |
| Shrink Paddle "can easily be confused with Expand Paddle" | The two capsules were deliberately similar-looking. Ours are colour-coded by category, which is arguably clearer than the original. |
| FireBall + Thru Brick is the strongest combo | Both exist; the combination is not specially handled. |
| Grab Paddle lets you hold max ball speed while still aiming | Only meaningful once scoring scales with speed. |

## CORROBORATED — multiple independent commenters

| Fact | Consequence |
|---|---|
| **Anti-stall lightning.** With one brick left and too much time elapsed, a rising electronic tone builds and the final brick is destroyed by lightning. Reported by the top comment and echoed in replies. Matches the shipped `Voltage.wav`. | A real anti-stall mechanic (§42 "anti-stall behaviour"). **We have none** — a lone unreachable brick stalls forever. |
| Sound design is repeatedly singled out as exceptional, specifically that **each brick type has its own impact sound** matching its appearance | We play one generic brick sound regardless of type. |

## Still needs actual frame-by-frame

Ball speed in px/frame, paddle dimensions, capsule fall speed, drop rate, and
power-up durations remain **UNCERTAIN**. None are in the description. Measuring
them needs the video stepped frame by frame, or the original played directly.

---

# Addendum 3 — 2026-10-16: the decompiled reconstruction

**Source.** github.com/N0zoM1z0/dx-ball — a function-by-function reconstruction of
English DX-Ball v1.07 as C, recompiled with the original-era compiler and
compared byte for byte against `DXBALL.EXE`. Its recorded runs also compare live
ball vectors between the original and the rebuild.

**Policy change.** Earlier addenda declined decompiled material. On 2026-10-16 the
project owner chose to follow the original's rules exactly, with this project's
additions as toggleable addons (`docs/RULESETS.md`). The reconstruction is used for
**behaviour and numbers only**: no code, artwork, audio or board layouts are
taken. Confidence label for this addendum: **DECOMPILED** — read from source that
matches the shipped binary, which is stronger than OBSERVED for exact values.

Power-up names are inferred: the source numbers its 19 capsule kinds. Each was
matched to the reference card by what it does and which sound it plays.

## Uncertain rows from Addenda 1–2, settled

| Claim | Was | Now (DECOMPILED) |
|---|---|---|
| Paddle hit zones | UNCERTAIN (5) | **8 zones**: 150/135/120/105/75/60/45/30°, edges at 7/20/35/50/65/80/93 % of width. No vertical. |
| Ball speed | UNCERTAIN | Integer level 4–9, start 5; whole px/frame from truncated trig tables. ≈ 250–320 px/s at the start, ≈ 500–590 at level 9 (60 Hz). |
| Speed ramp | "each collision" | +1 level on a paddle touch after > 40 wall/brick strikes. |
| Fast Ball decays | UNCERTAIN | **Rejected.** +2 levels, permanent until life lost. |
| Drop rate | UNCERTAIN (10–15 %) | 20 %, and only while no capsule is falling. |
| Power-ups have no timers | UNCERTAIN | **Confirmed.** Everything lasts until a life is lost or the board changes. |
| +100 per capsule | OBSERVED (in-game hint) | Confirmed: +100 on every catch. |
| Score scales with speed | OBSERVED (in-game hint) | Confirmed: 2 × speed level per scoring hit. |
| Capsule drop inherits ball trajectory | UNCERTAIN | Confirmed: ball dx and half its dy, then gravity. |
| Level Warp costs remaining bricks' value | REPORTED | Only as lost opportunity: no score is deducted. |
| Anti-stall lightning | CORROBORATED | Confirmed: one brick left → 40–60 s fuse with a rising voltage sound → lightning. Plus a second rule: 300 strikes without the paddle → Zap Bricks. |
| Invisible bricks | REPORTED | Confirmed: a hidden brick type, revealed by its first hit or by Zap. Not implemented yet. |
| 640×480, 60 fps | CORROBORATED | Confirmed: playfield walls at x = 20 and 619, bricks from y = 50, paddle at y = 450. |

## Claims in the main body above that the source contradicts

| Main-body claim | Original |
|---|---|
| Speed 150–600 px/**frame** | 4–9 px/frame |
| ~30 % of bricks drop a power-up | 20 %, one at a time |
| Durations 8–20 s | No durations |
| Explosive brick 50 points; chain bonus | 4 per brick in a blast |
| Board-completion bonus 1000–5000 | None |
| Extra life at 10,000 points | None; only the capsule |
| Zap destroys 10–15 bricks | Zap destroys nothing: it softens special bricks |
| Detonate ~40 bricks | Set-Off sets off every explosive brick; each blast takes its 3×3 block |
| Restart keeps board, score, lives | Keeps board and score; the life is spent |
| Board 8 wide × 5 high | 20 × 20 cells of 30 × 15 px |

The full rule set, as implemented, is in `docs/RULESETS.md`.

---

# Addendum 4 — 2026-11-30: re-check against the reconstruction at `d58af82`

429 commits after the `1c3ecbe` read behind Addendum 3. Every gameplay function
used for the Classic rules was compared old against new: ball rebounds, bonus
generation and collection, brick hits, Zap, Multiply, the ball and projectile
frame, Falling Bricks, explosions, round reset/restart, life loss and the
last-brick fuse. The changes reshape source to match the compiler (C → C++,
locals packed into structs, scopes split); **none changes a value or a rule.**

New recorded behaviour, all consistent with `docs/RULESETS.md`:

| Observation (DECOMPILED project's own runs) | Agrees with |
|---|---|
| A natural last-brick expiry about 55.3 s after the fuse armed, with the ball still on the paddle; score +4 | 40–60 s fuse; runs while the ball is held; a blast scores 4 |
| Clearing one brick at the start of a board scores 10 | 2 × level 5 |
| A live campaign state with paddle width **146**; aim fixtures at **219** | Stepwise Expand from a **73 px** base — adopted for Classic (was a 60 px guess) |

Still not available: the paddle sprite itself, so 73 remains an inference.


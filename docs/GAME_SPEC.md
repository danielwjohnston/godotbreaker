# Game Specification

**Stage 2 — Behavioral Specification**

Observable, testable requirements derived from reference research and nostalgia model.

---

## Philosophy

This spec converts subjective goals ("ball should feel good") into objective, measurable behaviors. Tests verify compliance.

---

## Input & Control

### Mouse Paddle Control (CRITICAL)

**Requirement:**  
Paddle horizontal position is a direct function of mouse cursor X position. No acceleration, smoothing, or animation.

**Observable Behavior:**
```
paddle_x = clamp(mouse_x, left_bound, right_bound)
response_latency < 16ms (one 60 FPS frame)
```

**Test Cases:**
1. Move mouse left → paddle moves left within 1 frame
2. Move mouse right → paddle moves right within 1 frame
3. Stop mouse → paddle stops within 1 frame (no momentum)
4. Paddle never extends beyond playfield bounds
5. Window focus loss → paddle stays in place (does not follow cursor outside window)

**Acceptance Criterion:**  
All test cases pass. Latency measured at < 16ms on 60 FPS display.

---

## Simulation: Ball Physics (CRITICAL)

### Deterministic Motion

**Requirement:**  
Ball motion is computed deterministically. Same paddle position + incoming velocity always produces identical outgoing velocity.

**Observable Behavior:**
```
outgoing_velocity = f(paddle_x, incoming_velocity)
function f is pure (no randomness, no state-dependent variation)
```

**Test Cases:**
1. Ball strikes paddle center at fixed incoming angle → outgoing velocity is consistent (±0.1%)
2. Ball strikes paddle left edge → outgoing angle has strong leftward component (deterministic)
3. Ball strikes paddle right edge → outgoing angle has strong rightward component (deterministic)
4. Same scenario repeated 10 times → 10 identical trajectories

**Acceptance Criterion:**  
Variance in repeated scenarios is < 0.1% (floating-point precision).

---

### Speed Bounds

**Requirement:**  
Ball maintains constant speed between collisions. Speed increases gradually over the course of a board, with a maximum cap.

**Observable Behavior:**
```
initial_speed = 200 pixels/frame
acceleration_per_collision = +5 pixels/frame
max_speed = 600 pixels/frame
speed_reset_on_life_loss = yes
```

**Test Cases:**
1. Ball launched → speed = 200 px/frame
2. After 50 brick collisions → speed approaches 450 px/frame
3. After 80+ collisions → speed caps at 600 px/frame
4. Ball lost → respawn speed = 200 px/frame

**Acceptance Criterion:**  
Speed increases smoothly; max cap is enforced; resets on loss.

---

### Minimum Vertical Component (CRITICAL)

**Requirement:**  
Ball velocity must maintain a minimum vertical component. No purely horizontal trajectories.

**Observable Behavior:**
```
min_vertical_component = 0.3 * speed  (30% of speed in vertical)
if |vy| < min_vertical_component:
    vy = sign(vy) * min_vertical_component  (enforce or correct)
```

**Test Cases:**
1. Ball approaches paddle horizontally (vy ≈ 0) → corrected to min_vertical
2. Ball never bounces horizontally off wall → always has vertical component
3. Paddle impact at shallow angle → minimum vertical enforced

**Acceptance Criterion:**  
Ball never remains horizontal; always has vertical motion.

---

### Collision Response (Non-Negotiable)

**Requirement:**  
Collisions are deterministic and consistent.

#### Paddle Collision

**Behavior:**
```
impact_zone = paddle_x / paddle_width  (0.0=left, 1.0=right)
outgoing_angle = lerp(-60°, +60°, impact_zone)  (left edge to right edge)
outgoing_speed = clamp(incoming_speed + 5, initial_speed, max_speed)
```

**Test Cases:**
1. Center paddle hit → outgoing angle near vertical (~10°)
2. Left edge hit → strong leftward angle (~-50°)
3. Right edge hit → strong rightward angle (~+50°)
4. Paddle hit consistently increases speed

---

#### Wall Collision

**Behavior:**
```
collision_normal = (1, 0) [left/right] or (0, 1) [top]
reflect: velocity = velocity - 2 * (velocity · normal) * normal
speed remains unchanged
```

**Test Cases:**
1. Ball hits left wall → bounces right, angle preserved
2. Ball hits right wall → bounces left, angle preserved
3. Ball hits top wall → bounces down, angle preserved
4. Ball never leaves playfield through walls

---

#### Brick Collision

**Behavior:**
```
impact_face = determine_nearest_face(ball_center, brick_bounds)
collision_normal = face_normal[impact_face]
reflect using normal (same as wall)
brick_health -= 1
if brick_health == 0: brick_destroyed()
```

**Test Cases:**
1. Ball hits brick top → bounces down
2. Ball hits brick side → bounces horizontally
3. Multi-hit brick: each hit reduces health, last hit destroys
4. No penetration (ball never embeds in brick)

---

### Playfield Bounds

**Requirement:**  
Ball stays within playfield (X: [0, 640], Y: [0, 480]). Loss occurs when Y > 480 (below paddle).

**Test Cases:**
1. Ball at Y=480 (paddle level) → still playable
2. Ball at Y=481 → life lost
3. Ball bounces off top wall (Y=0)
4. Ball bounces off side walls

---

## Simulation: Bricks & Destruction (IMPORTANT)

### Brick Types

#### Standard Brick
```
health = 1
destruction_score = 10
```

#### Multi-Hit Brick
```
health = 2-4 (configurable per brick)
destruction_score = 10 * health  (points awarded per hit)
visual_state = health (changes appearance per hit)
```

#### Explosive Brick
```
health = 1
destruction_score = 50
on_destroy: trigger_explosion(pos, radius=120px, cascade_chain=yes)
explosion: destroys all bricks within radius
```

#### Invulnerable Brick
```
health = infinite
destruction_score = 0
on_collision: ball bounces (treated as wall)
```

### Destruction Events

**Requirement:**  
All destructible brick destruction is deterministic. Chain explosions propagate in consistent order.

**Test Cases:**
1. Standard brick destroyed by ball → removes from board, score +10
2. Multi-hit brick hit once → health drops, score +10, appearance changes
3. Multi-hit brick hit until destroyed → final hit triggers full destruction, total score = 10 * health
4. Explosive brick destroyed → propagates to adjacent bricks within 120px
5. Chain reaction → each explosion triggers adjacent bricks deterministically
6. Explosion order → clockwise or consistent; reproducible with same seed

**Acceptance Criterion:**  
Same destruction sequence always produces identical result (score, bricks destroyed, chain order).

---

## Simulation: Lives & Game State (CRITICAL)

### Life System

**Requirement:**  
Player starts with 3 lives. Each ball loss decrements lives. Game ends at 0 lives.

**Observable Behavior:**
```
lives_remaining = 3 - losses
loss_condition: ball.y > playfield_max_y
game_over_condition: lives_remaining == 0
```

**Test Cases:**
1. Ball lost → lives -= 1
2. Respawn after loss → ball_count = 1, speed = initial_speed
3. Lose all 3 lives → game over
4. Never decrement multiple lives for one loss
5. Never decrement lives if lives already zero

**Acceptance Criterion:**  
Life system is deterministic; no double-decrements or soft-locks.

---

### Board Completion

**Requirement:**  
Board completes when all destructible bricks are destroyed. Completion triggers score bonus and board transition.

**Observable Behavior:**
```
board_complete_condition: destructible_brick_count == 0
on_complete: score += board_bonus (1000-5000)
             transition to next_board
             speed resets to initial_speed
             lives unchanged
```

**Test Cases:**
1. Destroy all destructible bricks → board complete message
2. Invulnerable bricks remain after board complete
3. No score awarded for invulnerable bricks
4. Transition to next board
5. New board loads with correct brick layout

**Acceptance Criterion:**  
Board completion is not triggered early; completion clears bricks and advances.

---

## Simulation: Scoring (IMPORTANT)

### Scoring Rules

| Event | Points |
|-------|--------|
| Standard brick destroyed | 10 |
| Multi-hit brick damaged | 10 (per hit, not per final destruction) |
| Explosive brick destroyed | 50 |
| Brick in explosion chain | 10 |
| Board completion | 1000-5000 (varies by board) |
| Extra life earned | 0 (triggered at score milestone) |

**Requirement:**  
Score is deterministic and non-decreasing. No duplicate scoring.

**Test Cases:**
1. Standard brick destroyed → score += 10 (not 20 or 5)
2. Multi-hit brick hit 3 times then destroyed → score += 40 (10×4 hits)
3. Explosion chain destroys 5 bricks → score += 5×10 = 50 (plus explosive bonus)
4. Same scenario replayed → identical score (reproducible)
5. Extra life threshold reached → lives += 1

**Acceptance Criterion:**  
Score matches expected value; no rounding errors; no duplicates.

---

## Audio Feedback (CRITICAL)

### Sound Requirements

**Requirement:**  
Every significant event produces a distinct, immediate sound. Sounds are not delayed.

| Event | Sound Requirement |
|-------|-------------------|
| Paddle collision | Crisp beep/chime (immediate, <50ms latency) |
| Wall collision | Distinct metallic ring |
| Brick destroyed (standard) | High-pitched chime |
| Brick damaged (multi-hit) | Mid-range tone |
| Explosive brick destroyed | Deep boom + escalating chain sounds |
| Power-up spawned | Musical flourish |
| Power-up collected | Triumphant chord |
| Life lost | Sad trombone or descending tone |
| Board completed | Fanfare/victory jingle |
| Game over | Game-over theme |

**Test Cases:**
1. Each event has audible, distinct sound
2. Paddle hit produces immediate sound (< 50ms)
3. Chain explosions produce escalating/multiplying sounds (not single sound)
4. No sound distortion or clipping
5. Audio does not muffle or mask game logic (non-blocking)

**Acceptance Criterion:**  
All sounds present, distinct, and prompt. No audio lag.

---

## Visual Feedback (IMPORTANT)

### Brick Destruction

**Requirement:**  
Brick destruction is immediately visible.

**Observable Behavior:**
```
on_destroyed: brick removed from render list (same frame)
optional: brief flash (1-2 frames)
optional: particle effect
```

**Test Cases:**
1. Brick destroyed → visually removed from screen within 1 frame
2. No delay between collision and removal
3. Multi-hit brick shows visual state change (color, opacity, cracks)
4. Explosion chain shows cascade (not all at once)

---

### Ball Readability

**Requirement:**  
Ball is always visually distinct and readable against playfield.

**Test Cases:**
1. Ball contrasts against background
2. Ball remains visible during dense action (multiball, explosions)
3. Ball not obscured by HUD

---

## Game State & Persistence

### Save System

**Requirement:**  
High scores persist across sessions.

**Observable Behavior:**
```
on_game_over: save top_10_scores to file
on_startup: load high_scores
on_title_screen: display high_scores
```

**Test Cases:**
1. Complete game → score saved
2. Restart application → high score appears
3. Multiple sessions → scores accumulate correctly

---

### Reset Conditions

**Requirement:**  
Game state resets cleanly between plays.

**Test Cases:**
1. Play game 1 → score = X → game over
2. Play game 2 → score starts at 0 (not X)
3. Play game 2 → lives = 3 (not affected by game 1)
4. No state bleed between sessions

---

## Accessibility & Player Options

### Required Options

1. **Mouse Input** — primary control method
2. **Keyboard Fallback** — arrow keys move paddle
3. **Settings Menu** — accessible from title screen
4. **Pause** — available during gameplay
5. **Restart Board** — available without menu navigation

### Optional (Future)

- Gamepad support
- Reduced screen shake option
- Audio volume controls per channel
- Colorblind-friendly palette option

---

## Performance Targets

### Frame Rate

**Requirement:**  
Stable 60 FPS on Apple Silicon Mac mini.

**Test Cases:**
1. Normal gameplay: 60 FPS maintained
2. Multiball (5 balls) + explosions: 60 FPS maintained
3. No frame drops on board transitions
4. FPS meter shows 60 (or higher on capable displays)

---

### Input Latency

**Requirement:**  
Paddle response latency < 16ms (one 60 FPS frame).

**Test Cases:**
1. Mouse move → paddle follows within 1 frame
2. No cumulative lag over long sessions

---

## Testing & Verification

### Unit Test Zones

1. **Physics** — determinism, speed, angle mapping
2. **Scoring** — no duplicates, accurate values
3. **Life System** — increments/decrements correctly
4. **Board Completion** — triggers when appropriate, not early
5. **State Transitions** — no soft-locks, clean resets

### Integration Test Zones

1. **Gameplay Loop** — play to completion
2. **Ball Physics + Audio** — destruction events produce sound
3. **Multiball Scenarios** — stress test with 5+ balls
4. **Chain Reactions** — explosions propagate correctly
5. **Session Lifecycle** — start → play → end → reload

---

## Acceptance Gate for Stage 2

**Stage 2 passes when:**

1. All CRITICAL requirements defined (paddle control, ball physics, lives, audio)
2. All IMPORTANT requirements defined (destruction, scoring, visual feedback)
3. Test cases written for each requirement
4. Specification is self-contained (no external dependencies)

**Do NOT proceed to Stage 3 (Prototype Zero) until Stage 2 spec is complete and reviewed.**

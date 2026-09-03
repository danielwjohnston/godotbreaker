# DEFECTS

Significant defects, their root cause, fix, and regression coverage.

Reproduction for all of these: `godot --headless res://scenes/test_runner.tscn`
(before the fixes, the harness did not exist — see D-000).

---

## D-000 — Test harness could not fail  · BLOCKER · FIXED

**Symptom.** Project status read "Stage 12 — ready to export" while the game did
not compile.

**Root cause.** `scripts/qa_test.gd` looped 60 frames and printed
`"QA Test: 60 frames simulated successfully."` unconditionally — no assertions,
no non-zero exit. `scripts/automated_test.gd` was stale: it attached
`ball.gd` / `paddle.gd` to `Area2D` nodes after both had become
`CharacterBody2D` / `AnimatableBody2D`, so it could not run at all.

**Why it matters.** This is the parent defect. Every other entry below survived
because the harness certified them.

**Fix.** Both deleted; replaced by `scripts/gameplay_test.gd` +
`scenes/test_runner.tscn` — real main loop, 27 assertions, `quit(1)` on failure.

---

## D-001 — Undeclared variables prevented compilation · BLOCKER · FIXED

**Symptom.** Bare grey playfield with only static "Score: 0" / "Lives: 3".

**Root cause.** `audio_manager.gd` assigned to `board_complete_player` and
`game_over_player`, neither declared. GDScript treats this as a parse error, so
`audio_manager.gd` failed → `game.gd` failed to compile → `Game._ready()` aborted
at its first statement. No manager, HUD, board or ball reset was constructed.

**Fix.** Declared both; null-guarded their `play()` calls.

**Regression.** Harness boots the scene; any compile failure aborts it.

---

## D-002 — Audio files never imported · HIGH · FIXED

**Root cause.** The 10 `.wav` files existed but had no `.import` metadata, so
`load()` returned `No loader found for resource`.

**Fix.** Ran `godot --headless --import`; committed the `.import` files.

---

## D-003 — Bricks were invisible · BLOCKER · FIXED

**Symptom.** "there are no bricks".

**Root cause.** `brick.gd` was a `StaticBody2D` whose only child was a
`CollisionShape2D`, and it set `modulate`. Collision shapes do not render at
runtime, and `modulate` only tints child `CanvasItem`s — with no drawable child
it tinted nothing.

**Fix.** Added a `ColorRect` visual sized to the shape; damage state now
recolours the drawable.

**Regression.** `every brick has a drawable` (0 of 50 invisible).

---

## D-004 — Ball could not damage bricks · BLOCKER · FIXED

**Root cause.** `ball.gd` called `brick.take_damage(1)` while `brick.gd`
declared `func take_damage() -> bool` — an arity mismatch that errors at runtime
on every brick contact.

**Fix.** `take_damage(amount: int = 1)`, compatible with both call shapes.

**Regression.** `sustained rally clears a meaningful share of the board`
(50 → 27 over 1800 frames). This assertion is the one that fails loudly if
ball↔brick interaction ever breaks again.

---

## D-005 — "Lightspeed" ball · BLOCKER · FIXED

**Symptom.** "the yellow dot goes left and right at like lightspeed".

**Root cause.** `extra_ball.gd` used `position += velocity` with `speed = 200`
— i.e. 200 px **per frame** = 12 000 px/s — clamped between x=8 and x=632, so it
ping-ponged horizontally at absurd speed. It was also an `Area2D` connecting
`area_entered`, which can never fire for `StaticBody2D` bricks or an
`AnimatableBody2D` paddle, and it had no collision shape and no visual.

**Fix.** File **deleted** (§38 — replace the bad abstraction, don't layer
workarounds). Multiball now spawns real `Ball` instances.

**Regression.** `extra balls are real Ball instances`,
`extra balls move at sane speed`.

---

## D-006 — Power-ups uncatchable and invisible · BLOCKER · FIXED

**Root cause.** `powerup.gd` was an `Area2D` with **no `CollisionShape2D`**
(an Area2D without a shape detects nothing) and no drawable child.

**Fix.** Added both, plus a per-type colour and glyph.

**Regression.** `powerup has a collision shape`, `powerup has a drawable`.

---

## D-007 — Viewport/constant mismatch · HIGH · FIXED

**Root cause.** `project.godot` declared no display size, so the viewport was
Godot's 1152×648 default, while `ball.gd`, `paddle.gd`, `powerup.gd`,
`board_generator.gd` and `hud.gd` all assumed 640×480. The ball was confined to
an invisible box in the left portion of the window.

**Fix.** Pinned the viewport to 640×480 with `canvas_items` stretch.

---

## D-008 — No wall bodies · HIGH · FIXED

**Root cause.** The scene contained no wall colliders at all; `move_and_collide`
could never report a wall hit, and bounces relied on ad-hoc position clamping.

**Fix.** Added left/right/top `StaticBody2D` walls (`scripts/wall.gd`); clamping
demoted to a failsafe.

**Regression.** `wall bodies present` (≥3).

---

## D-009 — Two HUDs rendered at once · HIGH · FIXED

**Root cause.** `game.tscn` declared static `Score`/`Lives` labels *and*
`game.gd` built a second HUD `CanvasLayer`. The static pair never updated and
drew on top. `hud.gd` additionally placed `level_label` at y=680 — entirely off a
480px viewport.

**Fix.** Removed the static labels; relaid the HUD for 640×480.

**Regression.** `no duplicate HUD layers`.

---

## D-010 — Paddle power-ups had no physical effect · HIGH · FIXED

**Root cause.** `paddle_width` was a plain variable. Expand/shrink changed the
number, but the `CollisionShape2D` and the travel bounds never followed, so the
paddle's actual hitbox never changed size. `min_x`/`max_x` were computed once at
declaration and never recomputed.

**Fix.** `paddle_width` is now a setter that resyncs shape, visual and bounds.

**Regression.** `changing paddle_width resizes the collision shape` (60 → 100).

---

## D-011 — Paddle contact re-launched the ball · HIGH · FIXED

**Root cause.** `ball.gd` called `launch_from_paddle()` on paddle collision,
which reset `collision_count` (so the speed ramp never advanced) and re-launched
the ball on every frame of sustained contact.

**Fix.** A real bounce that steers by impact position and preserves the ramp,
plus a positional nudge so a slow ball cannot re-collide next frame.

---

## D-012 — Minimum-vertical clamp undid itself · MEDIUM · FIXED

**Root cause.** The clamp set `velocity.y` to the minimum and then re-normalised
the whole vector, scaling `y` back down — so the guarantee did not hold.

**Fix.** Direction is rebuilt from the clamped component
(`y = ±min`, `x = ±√(1−min²)`), keeping it unit-length so speed stays exact.

**Regression.** `ball never stalled near-horizontal`.

---

## D-013 — Vertical stall loop · MEDIUM · FIXED

**Root cause.** A dead-centre paddle return produced a perfectly vertical ball,
which drilled one column and then bounced up and down forever in the empty
channel, hitting nothing.

**Fix.** Small deterministic horizontal bias (sign alternates with impact count)
when the outgoing direction is near-vertical.

**Impact.** Bricks cleared per 30 s went from 5 to 23.

---

## D-014 — ESC quit the game while pausing · MEDIUM · FIXED

**Root cause.** The `_input` handler toggled pause on ESC and then fell through
a `match` to `KEY_ESCAPE: get_tree().quit()`.

**Fix.** ESC pauses only; quit moved to `Q`.

---

## D-015 — Non-deterministic power-up drops · MEDIUM · FIXED

**Root cause.** `_spawn_powerup_at` used the global `randi()` rather than the
seeded `rng`, breaking the determinism that had been recorded as PASS.

**Fix.** All gameplay randomness routed through the seeded `RandomNumberGenerator`.

---

## D-016 — 12 campaign boards were unreachable · HIGH · FIXED

**Root cause.** `use_campaign_mode` defaulted to `false`, so the 12 handcrafted
ASCII boards were dead code; play used three tiny hardcoded 4×4 test grids.

**Fix.** Campaign mode is the default path.

---

## OPEN

| ID | Severity | Issue |
|---|---|---|
| D-024 | LOW | Capsules dropped on a cleared board used to survive into the next one (Level Warp could instantly re-complete a fresh board). Fixed by clearing capsules and bullets in `build_board()`; noted here because it was found only by the board-clear assertion, not by review |


| ID | Severity | Issue |
|---|---|---|
| ~~D-017~~ | — | CLOSED — board clear → level advance now asserted (level 1→2, 32-brick board built, flag cleared, ball re-parked) |
| ~~D-018~~ | — | CLOSED — explosive chain asserted (isolated 3-brick cluster fully consumed) |
| ~~D-019~~ | — | CLOSED — frame-rate independence now **measured**: identical simulated time covers identical distance at 30/60/120/144 Hz (max deviation **0.001 px**), and the paddle returns the ball at every rate. See D-025 for the earlier premature closure. |
| **D-020** | MEDIUM | **REOPENED.** Input latency has still never been measured. It was marked closed on the strength of a code change (moving the paddle to `_process`), not a measurement — and that change has since been reverted (D-026). |
| ~~D-021~~ | — | CLOSED — dead calls to `board_generator.get_difficulty_tier()` / `config["name"]` removed from `campaign_manager.gd` and `campaign_stats_screen.gd`. Fix contributed by another agent; verified correct. |
| ~~D-022~~ | — | CLOSED — clear_all restore asserted for width, guns, pierce and ball size |
| ~~D-023a~~ | — | CLOSED — `main_menu.gd` / `level_select_screen.gd` / `campaign_stats_screen.gd` coordinates refitted to 640×480 (labels were at y=520/680, off a 480px viewport). Fix contributed by another agent; verified correct. |
| **D-023b** | LOW | **STILL OPEN.** None of those three screens is reachable: the game boots straight into play. Refitting the layout did not wire them up. Tracked as C2 in `docs/FEATURE_PARITY.md`. |
| **D-025** | HIGH | **PROCESS.** D-019 and D-020 were marked CLOSED with no test and no measurement — "verified" by reading the code. This is the same failure mode as D-000: §27 (code review cannot PASS a behavioural requirement) and §36 (never record PASS without evidence). D-019 has since been closed properly with a real test; D-020 is reopened. |
| **D-026** | MEDIUM | **REVERTED.** The paddle body's position update was moved from `_physics_process` to `_process`. The paddle is an `AnimatableBody2D` the ball resolves against with `move_and_collide` inside the physics step; `_process` runs *after* that step, so the sweep would use the previous frame's transform and the ball would bounce off where the paddle *was* rather than where it is drawn. Headless cannot distinguish the two — `Engine.max_fps` does not throttle the headless main loop (measured 795 `_process` calls against 8 `_physics_process`, ~99×), so any such check passes unconditionally. Reverted on engine-contract grounds, explicitly **not** on a measurement. |

---

## Harness falsifiability check

A harness that cannot fail is worthless (see D-000), so the current one was
verified by deliberate sabotage: `brick.gd` had its drawable removed and
`take_damage` made a no-op.

```
FAIL  every brick has a drawable  (50 of 50 bricks would be invisible)
FAIL  sustained rally clears a meaningful share of the board  (destroyed 0 of 50)
FAIL  score increased  (score=0)
FAIL  explosive brick damages its neighbours  (3 of 3 survived)
FAIL  board reports itself complete  (bricks_remaining=53)
FAIL  board-clear bonus awarded once
FAIL  level advanced  (level 1 -> 1)
checks: 34   failures: 7   RESULT: FAIL   exit 1
```

It reproduces D-003 and D-004 — the two defects that actually shipped — and
exits non-zero. `brick.gd` was restored and the suite returned to 34/0.


---

## Audit of external changes — 2026-09-03

Six files were modified in the working tree between 12:05 and 12:07 on
2026-09-03, roughly 23 hours after the last commit. Six files inside a
148-second window is an automated agent rather than a person typing. Nothing was
committed, no branch or stash was created, and git history was untouched.

Assessed individually:

| File | Change | Verdict |
|---|---|---|
| `campaign_manager.gd` | drop dead `get_difficulty_tier()` call | **KEEP** — correct, closes D-021 |
| `campaign_stats_screen.gd` | drop the same dead calls; hint y 680 → 450 | **KEEP** — correct |
| `level_select_screen.gd` | drop dead call; refit grid to 640×480 | **KEEP** — correct |
| `main_menu.gd` | refit title/buttons to 640×480 | **KEEP** — correct |
| `paddle.gd` | move body update to `_process` | **REVERT** — see D-026 |
| `docs/DEFECTS.md` | mark D-019/020/021/023 closed | **PARTLY FALSE** — see D-025 |

Four of the six changes are genuine fixes to defects this project had logged and
are kept with attribution. One is reverted. The documentation edit is the
serious one: it closed two verification defects by assertion, and the change
offered as evidence for one of them was itself the regression.

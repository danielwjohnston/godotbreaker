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


---

# GAUNTLET RUN — 2026-09-03

Three independent critics (test-harness, failure-hunter, physics) ran read-only
against committed code, each with fresh context and a narrow brief. All three
returned **FAIL** with HIGH confidence: 23 findings (3 BLOCKER, 5 HIGH,
10 MEDIUM, 5 LOW). Every finding below was verified independently before action.

Two earlier 8-critic runs were killed by usage limits and produced no usable
verdicts; they are recorded as failures, not as clean results.

## Fixed this run

| ID | Sev | Defect |
|---|---|---|
| D-028 | BLOCKER | **Campaign dead-ended at level 7.** `p_fortress()` wrote `I` on every edge cell, sealing its interior. Levels 7/22/37 had 30/50/60 destructible bricks the ball could never reach. Fortress breached; flood-fill reachability now asserted for all 50 boards. **My own board analysis missed this** — it checked each brick's four neighbours, so a large sealed region passed because interior bricks neighbour each other. |
| D-029 | BLOCKER | **Power-up collection had no coverage.** The check asserted only that a `CollisionShape2D` existed. Proven by mutation: disconnecting `body_entered` — making every capsule permanently uncatchable — left the suite green at 108/0 while printing *"PASS powerup has a collision shape (else uncatchable)"*. D-006 in a new costume. Replaced with an end-to-end catch. |
| D-030 | BLOCKER | **Pierce phased through whole rows.** The manual step was 27.02 px; clearing a 38 px brick needs 48 px horizontally and 28 px vertically — short on both axes. The ball ended each pierce still overlapping, and `move_and_collide` on an overlapping body reports no collision, so FireBall destroyed two bricks of a row and sailed through the rest. Replaced with an exact ray/AABB exit distance. |
| D-031 | HIGH | **Zap Bricks destroyed indestructible bricks** and decremented `bricks_remaining` for blocks that were never counted, so boards "completed" with bricks still on screen. |
| D-032 | HIGH | **A split ball caught by Grab Paddle froze permanently** — only the primary was rested and launched — and did not count as in play, so a life was spent while a ball sat on the paddle. |
| D-033 | HIGH | **Pierce advance was uncapped**: it could re-collide with the same brick in one frame (double damage) and write the ball inside a wall body. |
| D-034 | HIGH | **`paddle travel bounds follow width` was tautological** — `max_x() < 639` holds for every legal width. Now asserts the numeric relation. |
| D-035 | HIGH | **`ball respawned after loss` could not fail** — both conjuncts were unreachable-false at that point. Now asserts `reset_ball()`'s real post-conditions. |
| D-036 | MEDIUM | **The multiball life rule had ZERO coverage** while being recorded PASS. `_test_life_loss_is_single` opens with `clear_all()`, freeing every extra, so the promotion branch was never executed. Now asserted directly. |
| D-037 | MEDIUM | **Grab Paddle could not aim.** `rest_on_paddle` snapped the held ball to the paddle centre, so every release fired straight up — the power-up's entire purpose. Offset is now preserved. |
| D-038 | MEDIUM | **Campaign persistence was broken and uncovered.** JSON object keys are strings; the manager looked them up with ints, so attempts reset to 0 each session. Keys coerced on load; round trip asserted. |
| D-039 | MEDIUM | *(superseded in part by D-047 — the residual non-determinism came from real `user://` data, not only the click.)* **The suite was non-deterministic** — the same command passed and failed on an unchanged repo, because the menu-dismissal click could serve the ball a frame later. Mouse input is now swallowed briefly after the menu closes. |

| D-047 | LOW | **CLOSED** — the suite stashed and restored the player's real `user://` saves. It was both non-hermetic (a prior play session changed the result) and destructive. This was the residual cause of the intermittent failure: a run immediately after a play session read that session's saved campaign and high scores. Verified by playing first, then running the suite twice: both pass. |

## OPEN — from this gauntlet, not yet addressed

| ID | Sev | Defect |
|---|---|---|
| D-027 | MEDIUM | Re-staging a loss on a just-promoted ball shows unexplained upward motion: position set to y=505 with velocity (0,+320), observed rising 505 → 494.9 → 489.4. Not understood. The no-survivor loss path is covered elsewhere. |
| D-040 | MEDIUM | **CLOSED** (2026-10-16) — see below. |
| D-041 | MEDIUM | **CLOSED** (2026-10-16) — see below. |
| D-042 | MEDIUM | Continuous invariants are asserted once, then sampled for ~563 further frames that are never read. |
| D-043 | MEDIUM | Shooting Paddle: bullets are counted but never shown to destroy anything. |
| D-044 | LOW | `each category has a distinct colour` compares only two of the three category pairs. |
| D-045 | LOW | `names are upper-cased and clamped to 3 chars` submits a name already 3 characters, so clamping is untested. |
| D-046 | LOW | Board-clear bonus check folds ordinary brick points into the same delta and uses `>=`, so it cannot detect a bonus paid twice. |

| D-048 | LOW | Bounce off a flat brick face is speed-dependent: a dead-perpendicular hit deflects ~23°. |

## Fixed with the Classic rule set (2026-10-16)

| ID | Sev | Defect |
|---|---|---|
| D-040 | MEDIUM | **The campaign had no ending.** Clearing the last board now ends the run with a CAMPAIGN COMPLETE screen and the high-score flow, as the original does after board 50. Asserted: `clearing board 50 ends the game`. |
| D-041 | MEDIUM | **Falling Bricks had no floor.** Classic Falling Bricks drops one grid row per paddle touch and stops at the grid floor (row 14, y ≤ 340); the remixed slide now settles column by column on the same floor without overlapping. Both asserted. |
| D-049 | MEDIUM | **The Thru one-damage check depended on the RNG.** A capsule dropped by the FireBall pass could land on the paddle during the Thru pass; a Split catch then put extra, non-piercing balls into the test brick (observed 4 → 1 and 4 → −1). Found while verifying the rule-set refactor. The pierce test now disables drops. |
| D-050 | LOW | **Bullets fired on the same frame as a clear survived it.** Bullets join the tree by deferred add, so `_clear_falling_powerups()` could not see them. The paddle now tracks its bullets and clears them directly. The first version of the new "click serves and fires" check passed on such leftovers; it now requires exactly the click's two bullets. |
| D-051 | LOW | **Screen shake drew from the simulation RNG** in `_process`, whose call count per physics step depends on wall-clock time. Shake now has its own RNG. |

## OPEN — found during the Classic work

| ID | Sev | Defect |
|---|---|---|
| D-053 | LOW | **Remixed Grab release restarts the ball at serve speed** (`launch()` resets the modern speed), which undercuts "hold a fast ball to aim it". Kept, so All New stays exactly the old rules; Classic keeps the speed level, as the original does. |

## Fixed while finishing the port (2026-12-01)

| ID | Sev | Defect |
|---|---|---|
| D-054 | HIGH | **The window ran off smaller screens.** A fixed 1280x960 window does not fit a 900 px laptop display. The window now opens at the largest quarter-step multiple of 640x480 that fits the screen, and is only resized when that differs from its current size. Verified on a virtual display with a window manager (1120x840 on 1280x960). Without any window manager, Godot does not follow its own resize; every desktop has one. |
| D-055 | HIGH | **The cursor could leave the window mid-rally**, stranding the paddle at the edge. It is now hidden and confined during play and released in menus, pause and game over; losing focus pauses. |
| D-056 | MEDIUM | **Two new screens were 0 x 0.** Anchored under the menu's CanvasLayer, the board editor and the title effects got no size: the editor drew no background and could never receive a click, and the copper bars and scroller did not draw. Caught by rendering, not by the suite, which called the editor's functions directly. Both are sized explicitly, and the suite now checks. |
| D-059 | LOW | **The suite assumed one physics step per main-loop iteration.** On the macOS CI runner, which fell behind, one iteration ran several steps. Three things then happened. A click was checked before it was delivered, or inside the click-swallow window a closing menu opens, which counts render frames. A tick-rate change took effect only at the next iteration. The fuse hum was read before `_process` had run (`process_frame` fires before it). Game behaviour was fine; the checks were wrong. Synthetic input is now delivered at once, clicks wait out the swallow window, and the checks wait for `_process`. Reproduced here with `--max-fps 10` (4 failures, the macOS one among them); the suite now passes at normal speed, 10 fps and 5 fps. |
| D-058 | MEDIUM | **The browser build logged an error every frame of play and had a Quit that froze it.** Browsers cannot confine the pointer, so Godot refused `MOUSE_MODE_CONFINED_HIDDEN`; the mode never matched and was retried every frame. Quit and Q called `quit()`, which in a tab only stops the canvas. The web build now hides the cursor without confining it, skips the window fit, and has no Quit button or Q key. Found by playing the published `v0.1.0-alpha.1` web build and the live Pages site in Chromium. Asserted: `web:` checks, which fail with the fix removed. |
| D-057 | LOW | **The title menu had an empty gap** with a stray "(No save file)" label when no campaign was saved. A greyed Continue button stands there instead. |


## Fixed after the 1.0.1 release (2026-12-05)

| ID | Sev | Defect |
|---|---|---|
| D-060 | HIGH | **On Linux the game could draw at the wrong size and miss clicks.** The window opens at 1280x960 and the game resizes it to fit the screen through `DisplayServer.window_set_size/position`: on every screen except 1080p-class ones (smaller ones get less, 1440p and up get more). Godot's X11 backend stores the new rect at once, so when the window manager's ConfigureNotify then reports exactly that rect, it is dropped as "no change" and the root `Window` never learns its new size. The GL surface was 1120x840 but the viewport still laid out 1280x960: the top and right of the frame were cut off and every click landed off target. The title menu could not be used. This corrects D-054's note that only a desktop with no window manager is affected: under twm it happened in 2 of 26 launches of the published 1.0.1 Linux build (0 of 16 with the fix), and with no window manager in every launch (1280x960 drawn in a 1120x840 window). The window is now resized through the `Window` node, which updates its viewport itself. Found by the first real-input play test of the published 1.0.1 build, which never got past the title. Asserted: the game's `--screenshot` run now logs whether the frame fills the OS window, and CI's launch job fails on `FRAME MISMATCH`. A build with the fix reverted prints it (no window manager: drew 1280x960 in 1120x840). Also fixed: the launch step's `SCRIPT ERROR` check was not the step's last command and ran without `set -e`, so it could never fail the job. |
| D-061 | MEDIUM | **The title menu and the game-over screen stayed in the top-left corner of any window that was not 4:3.** They are laid out on the 640x480 field, and the `expand` stretch adds a wider window's extra space on the right (a taller one's at the bottom). The playfield and HUD re-centred; these screens did not, nor did they follow a resize. On a Mac whose screen cannot fit the 1280x960 opening window, macOS shrinks it to the screen's visible area at launch (Godot then reports it maximized, so the game leaves it alone): the menu sat on the left with bare black to its right. Found in the macOS CI frame and reproduced on Linux by widening the window at the title. Each screen now centres itself with its layer offset, re-centres on every resize, and stretches its backgrounds over the whole window. Asserted: `layout:` checks resize the window wide, tall and back; three mutants (menu not following resizes, backgrounds not stretched, game-over not following) are each caught. Verified in an exported build: widened at the title, the menu is centred and a click on Arcade Mode where it is drawn starts the game. |

## Fixed after the 1.0.2 release (2026-12-05)

| ID | Sev | Defect |
|---|---|---|
| D-062 | HIGH | **The browser build crashed on iPhone a brick or two into a game.** Safari showed "A problem repeatedly occurred". The audio manager re-sent the pause state to the music every frame, from `_process`. On desktop that is harmless. In the web build (Godot 4.7.2, sample playback) every "not paused" restarts the sound on a new Web Audio buffer source and only disconnects the old one, which plays on silently and restarts itself when it ends. So a game piled up one music source a frame, never stopped, until iOS killed the page. Measured on the live 1.0.2 site in Chromium under iPhone emulation: 291 sources still playing 30 s into a game, rising about 9 a second at the emulator's frame rate (60 or 120 a second on a phone). Chromium has the headroom; Safari does not. The music and fuse-hum players now pause with the game (`PROCESS_MODE_PAUSABLE`), so the engine tells them once each way. A tune picked at the pause screen (F5, F6) waits for play to resume. A paused fuse hum is held and can still be stopped. Asserted: `nothing re-sends the pause to the music every frame`, plus pause checks for a tune picked while paused and for the hum. Each of four mutants is caught. With the fix, the same emulated game holds one music source for 40 s; pausing mid-game takes it to none and resuming back to one. |

## Fixed after the 1.0.3 release (2026-12-05)

| ID | Sev | Defect |
|---|---|---|
| D-052 | LOW | **Two runs of the suite drifted apart from the life-loss tests on** (found during the Classic work). After a lost life the next ball is served 0.6 s later (0.3 s with the dev console's invincibility), and a cleared board moves on after a short pause. Those waits ran on frame time, so each ended between two physics steps, wherever the frames happened to fall: one step early in one run, one late in the next, and every score after that differed. They now count physics steps, so the serve comes on the same step every run. Two suite runs now print the same scores throughout; before, they differed by 8 points from the first lost life on. Asserted: `the serve after a lost life comes 0.6 s of play later, to the step` (36 steps at 60 Hz). With the old timer it is 37, in 3 runs of 3. Not yet bit-identical: the simulation RNG still advances a different number of times run to run, so the capsule-odds sample counts, one blast's sideways kick and one fuse length still vary (D-064). |
| D-063 | LOW | **Catching Split Ball under Combo or All New logged 16 engine errors.** The straight-falling capsule is caught from the paddle contact callback, which runs inside the physics step. Split Ball added its balls there, and the physics server refused to set up their shapes ("Can't change this state while flushing queries"). The balls still played, since the refused settings were the defaults, but every such catch printed errors, in a browser to the console. Classic catches from `_physics_process` and was never affected: a 40-minute Classic soak logged none. The catch now completes once the step is over, and a capsule cleared in that step (a lost life, a new board) does not pay out. It surfaced because a fixed-fps suite run happened to let a Split Ball capsule reach the paddle. Asserted, with a `Logger` that collects engine errors: `and the engine logs no errors doing it` (16 errors without the fix) and `a capsule cleared as it is caught does not pay out` (an extra life without the guard). The suite's world-reset helper now also clears falling capsules, as the game does for a new board. Without that, the deferred catch sometimes landed on the fresh board (2 runs in 8). |

## Fixed after the 1.0.4 release (2026-12-05)

Both found by `tools/soak.gd` playing Classic from board 37 with a bot paddle, then reproduced by hand.

| ID | Sev | Defect |
|---|---|---|
| D-065 | HIGH | **Two balls could jam against the top wall for good.** Nothing set physics layers, so every body shared layer 1 and balls bounced off each other. The original moves each ball on its own and never tests one ball against another, and a Split Ball twin starts exactly where its parent is. Here a ball resting on the top wall with a second ball against it bounced between the two every substep without moving (board 37). An earlier run froze a ball at the same spot on board 43 for 79,239 bounces; its seed now plays 30 minutes cleanly. If the other balls were then lost, the jammed one never could be, and play could not go on. Balls are now on their own layer (`balls`) and look only at the world layer (walls, bricks, paddle). Bullets and capsules never needed to see balls. Asserted: `two balls on a collision course pass through each other`. Without the fix the pair bounces back (they end at x 180 and 300, reversed). After it, five 30-minute Classic soaks from board 37 (seeds 2, 6, 9, 13, 21) found no frozen ball and logged no engine errors. |
| D-066 | MEDIUM | **A ball could hang frozen between the paddle's end and a wall.** With the paddle's end 10 px or less from a side wall (the ball's width), a ball between them at paddle height stopped dead, in every rule set, until the paddle moved: 4 bounces a step, 480 in 2 s. At 10.1 px it gets out. The sweep was blocked by the paddle at zero travel, but Godot reported the deepest contact, the wall the ball rested on, so the ball "bounced" off the wall straight back into the paddle every substep. The soak bot met it twice with Shrink Paddle active (boards 39 and 44); a player chasing a ball into a corner can do the same. The original counts any overlap with the paddle while the ball falls as a paddle hit, the paddle's ends included, so a falling ball that touches the paddle at the start of a step is now returned (or held by Grab) like any paddle hit. Asserted, under Classic, Combo and All New against both walls: `a falling ball touching the paddle's end is returned, even with a wall behind it` (frozen in all six without the fix), and `a ball with room to pass the paddle's end still falls past it` (1 px of room, dropping straight down), so a miss is still a miss. |

## Fixed after the 1.0.5 release (2026-12-05)

| ID | Sev | Defect |
|---|---|---|
| D-064 | LOW | **Two runs of the suite drew different random numbers** (found after 1.0.3), so the capsule-odds sample counts, a blast's sideways kick and a fuse length varied, and two runs could split where one caught a capsule and the other did not. The guess recorded here was frame timing in the suite. The real cause: the harness was never seeded. The game seeds its RNG with a fixed value only on a headless run, and asked `OS.has_feature("headless")` to tell; Godot 4 has no such feature tag, so the answer was always false and every run drew a fresh seed, from the commit that added the check on. It now asks the display server (`DisplayServer.get_name() == "headless"`). Two suite runs side by side now hold the same RNG state at every one of the 320 checks and print the same 320 check lines, details included (before: different from the first check). Asserted: `the suite runs on the fixed seed`. The lightning bolt's jagged shape also drew from the game's RNG, like the screen shake before D-051; it now uses the effects RNG. `tools/soak.gd`, also headless, gives each game a seed drawn from its own, so soak games still differ. Players were never affected: a windowed game randomizes its seed as intended. |

## OPEN — found after the 1.0.3 release (D-067 after 1.0.5)

| ID | Sev | Defect |
|---|---|---|
| D-067 | LOW | **The web build logs 6 WebGL warnings each time a new board is built** (`bindBuffer: element array buffers can not be bound to a different target` and `bufferSubData: no buffer`, three of each). Found in a 4-minute emulated-iPhone session on the live 1.0.5 site. They come from Godot 4.7.2's web renderer as about 50 bricks (plain `ColorRect`s) are freed and 50 made: building a board without any explosions (the dev console's N) gives the same 6, and breaking bricks in play gives none. WebGL skips the refused calls, so nothing crashes, and frames captured right after N and after a full clear show the new board, HUD, ball and paddle drawn correctly. Left to the engine; noted so the warnings are not mistaken for a game fault. |

### Measured: long play (2026-12-05)

A bot paddle that follows the ball played the campaign for 40 minutes of game time (17 boards, two games) with the editor build. Object and node counts rose and fell with each board and returned to the same level, with no orphan nodes. 379 short games back to back raised static memory from 37.5 to 47.2 MB, in doubling steps. A plain 600-node scene reloaded the same way shows the same steps, so the growth is the engine's (about 17 bytes per object created), not this game's. In real play that is about 2 MB in 40 minutes. The release binary does not run outside scripts (`--script`), so the steps were measured in the editor build only.

`tools/soak.gd` now takes a rule set and a starting board, counts every error the engine logs, and picks a new paddle offset for every catch (one fixed offset kept a single return angle forever on a board whose steel floor turns the ball back). 40 minutes of each rule set from board 1 logged no engine errors and nothing piled up. All New from board 36 finished the campaign four times. Classic from board 37 reached board 50 and the campaign's end; it also found D-065 and D-066. Board 37, Stronghold, has a full steel floor and is open only at its sides and top. It is slow for the bot with a few bricks left, but the 300-strike zap and the last-brick fuse keep it moving, so it stays as it is.

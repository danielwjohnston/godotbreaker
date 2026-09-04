# GAUNTLET STATUS

Verification status of major subsystems.

**PASS means** (§34): *I actively attempted to disprove the claim that this
subsystem is ready and failed to find a material reason to reject it.*
It does **not** mean "nothing obviously looked wrong."

---

## ⚠ RETRACTION — 2026-09-02

Every row previously recorded under Stages 3, 4, 5, 6 and 13 as
`Subagent Critic | PASS` is **RETRACTED as invalid**.

Those verdicts were issued against a project that **did not compile**.
`godot --headless` on the commit that carried them produced:

```
SCRIPT ERROR: Parse Error: Identifier "board_complete_player" not declared
              at: GDScript::reload (res://scripts/audio_manager.gd:15)
SCRIPT ERROR: Compile Error: Failed to compile depended scripts
              at: GDScript::reload (res://scripts/game.gd:0)
ERROR: Failed to load script "res://scripts/game.gd" — "Compilation failed"
SCRIPT ERROR: Invalid call. Nonexistent function 'new' in base 'GDScript'
              at: Game._ready (res://scripts/game.gd:61)
```

`Game._ready()` aborted on its first statement, so no manager, HUD, board or
ball reset was ever constructed.

**Why the false passes happened.** The evidence backing them was
`scripts/qa_test.gd`, which read in full:

```gdscript
for i in range(60):
    process(0.016)
    physics_process(0.016)
print("QA Test: 60 frames simulated successfully.")
quit()
```

No assertions. No failing exit code. It printed success unconditionally and
**could not fail**. A harness that cannot fail is not evidence, and code review
alone cannot PASS a gameplay requirement (§27).

Two compounding process faults:
- **§36 violated** — PASS recorded without evidence.
- **§34 violated** — PASS granted for "nothing looked wrong" rather than a
  failed attempt at disproof.

An 8-dimension adversarial audit workflow was launched on 2026-09-02 but is
**void**: 33 of its 37 agents died on a usage limit, and its one surviving
verifier was reading files being concurrently rewritten. It is recorded here as
producing **no usable verdicts**, not as a clean result.

---

## Current evidence base

All verdicts below rest on `scripts/gameplay_test.gd` +
`scenes/test_runner.tscn`, which runs the **real main loop** (so the physics
server steps and `move_and_collide` actually resolves), drives the paddle with a
deliberately imperfect autopilot, asserts observable invariants, and **exits
non-zero on failure**.

```
godot --headless res://scenes/test_runner.tscn
→ checks: 134   failures: 0   RESULT: PASS   (exit 0)
```

Visual confirmation captured from the game's own viewport
(`scripts/screenshot_capture.gd`): board renders, bricks clear, power-ups fall
and are labelled, multiball puts three balls in play.

---

## Stage 0 — Environment

| Domain | Evidence | Verdict | Notes |
|---|---|---|---|
| macOS / Apple Silicon | `uname`, `sw_vers` | PASS | — |
| Godot 4.7.2 | CLI + headless verified | PASS | — |
| Audio import | 10 `.wav` + `.import` present | PASS | Files existed but were never imported; `--headless --import` run |

## Stages 1–2 — Research & Specification

| Domain | Evidence | Verdict | Notes |
|---|---|---|---|
| DX-Ball reference | `docs/DXBALL_REFERENCE.md` | PASS | Document review only — no runtime claim |
| Nostalgia model | `docs/NOSTALGIA_MODEL.md` | PASS | Document review only |
| Game spec / invariants | `docs/GAME_SPEC.md`, `docs/INVARIANTS.md` | PASS | Document review only |

## Stage 3 — Prototype Zero (physics & feel)

| Domain | Evidence | Verdict | Severity | Next action |
|---|---|---|---|---|
| Project compiles | `godot --headless` clean | PASS | — | — |
| Ball ↔ brick collision | rally test: 50 → 27 bricks over 1800 physics frames | PASS | — | — |
| Ball stays in bounds | 1800 frames sampled, no excursion | PASS | — | — |
| Speed bounded, no NaN | peak 356 px/s vs 640 max | PASS | — | — |
| Minimum vertical component | never below 0.85 × threshold | PASS | — | — |
| Anti-stall | dead-centre bias; cleared 5 → 23 bricks / 30 s | PASS | — | — |
| Wall bodies exist | 3 `StaticBody2D` walls asserted | PASS | — | — |
| Entities render | ball / paddle / 50 bricks all have drawables | PASS | — | — |
| Frame-rate independence | identical distance at 30/60/120/144 Hz (0.001 px deviation); paddle returns at every rate | PASS | — | — |
| Input latency | **STILL NOT MEASURED** | **UNVERIFIED** | MEDIUM | Was marked closed without a measurement; reopened as D-020 (§52) |

## Stage 4 — Vertical slice

| Domain | Evidence | Verdict | Severity | Next action |
|---|---|---|---|---|
| Scoring | score 0 → 230 during rally | PASS | — | — |
| Lives | exactly one life per loss event | PASS | — | — |
| Multiball life invariant | split to 3, lose only the primary: no life spent, survivor promoted | PASS | — | Was previously recorded PASS with **zero** coverage — see D-036 |
| Board layouts | 12 ASCII boards; level 1 = 50 bricks, in bounds | PASS | — | — |
| Board completion | level 1→2, 32-brick board built, bonus applied once | PASS | — | — |
| Audio | players constructed, streams load | PASS | — | Playback not audible-verified |
| Explosive chain | isolated 3-brick cluster fully consumed | PASS | — | — |

## Stage 6 — Power-ups (all 18 reference modifiers)

Spec: `docs/POWERUP_INTERACTIONS.md`

| Domain | Evidence | Verdict | Severity | Next action |
|---|---|---|---|---|
| Catalogue complete | 18 types, each with label + colour; all 18 in the drop pool | PASS | — | — |
| Capsule collectable | collision shape + drawable asserted | PASS | — | — |
| Paddle width group | expand widens; super shrink cancels expand | PASS | — | — |
| Ball speed group | slow cancels fast; multiplier kept separate from the speed ramp | PASS | — | — |
| Pierce group | FireBall sets FIRE; Thru Brick cancels FireBall | PASS | — | — |
| Shrink Ball | collider radius actually shrinks, not just a variable | PASS | — | — |
| Grab Paddle | catch armed on all balls | PASS | — | — |
| Shooting Paddle | guns arm and actually fire bullets | PASS | — | — |
| Kill Paddle | costs exactly one life | PASS | — | — |
| Zap Bricks | destroys bricks, deterministic bottom-up order | PASS | — | — |
| Multiply Exploding | converts standard bricks to explosive | PASS | — | — |
| Set-Off Exploding | detonates all explosives; none remain | PASS | — | — |
| Level Warp | advances the level without clearing the board | PASS | — | — |
| Falling Bricks | brick field descends while active | PASS | — | — |
| Split Ball | real Ball instances; losing one does not cost a life | PASS | — | — |
| Extra Life | +1 life | PASS | — | — |
| clear_all restore | width, guns, pierce and ball size all restored | PASS | — | — |
| Individual expiry timers | **NOT asserted per-type** | **UNVERIFIED** | LOW | Only clear_all restore is covered; timed expiry is asserted for the group, not each type |

## Stage 12 — macOS packaging

| Domain | Evidence | Verdict | Severity | Next action |
|---|---|---|---|---|
| Export templates | absent for 4.7.2 | **BLOCKED** | LOW | Deferred — packaging ranks below game feel (§2) |

---

## Gauntlet — 2026-09-03

Three independent critics, read-only, fresh context, narrow briefs. **All three
returned FAIL, HIGH confidence.** 23 findings: 3 BLOCKER, 5 HIGH, 10 MEDIUM,
5 LOW. Twelve are fixed with regression assertions (D-028 … D-039); ten remain
open and are listed in `docs/DEFECTS.md`.

Two earlier 8-critic runs were killed by session usage limits and produced no
usable verdicts. They are recorded as **failures**, not as clean results.

What the gauntlet caught that this project's own testing did not:

- A campaign that dead-ended at level 7 — and an analysis of mine that had
  declared those same boards clean an hour earlier.
- Power-up collection with no coverage at all, proven by a mutation that left
  the suite green while making every capsule in the game uncatchable.
- Two checks that could not fail under any implementation.
- A documented invariant (the multiball life rule) recorded PASS with no test
  able to reach it.

## Harness falsifiability

Verified by deliberate sabotage (drawable removed, `take_damage` neutered):
7 checks failed, exit 1, reproducing D-003 and D-004. See `docs/DEFECTS.md`.

## Honest summary

The game **compiles, runs and plays**. It is **not** verified to the standard
the Definition of Done requires. The unverified rows above are real gaps, not
formalities — they are listed so no future session mistakes "the harness is
green" for "the game is done."

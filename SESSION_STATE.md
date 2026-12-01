# SESSION STATE

## Current Objective

The game now follows the **original DX-Ball 1.07 rules** (Classic, the default)
with this project's additions as **toggleable addons** and presets (Combo,
All New). See `docs/RULESETS.md`. Next: the remaining gaps between Classic and
the original (the "Known deviations" table there), then the OPEN list in
`docs/DEFECTS.md`.

## Current Stage

**Stage 6/7 — power-ups and board system**, now with two rule sets.
Not Stage 12; see `GAUNTLET_STATUS.md`.

## Last Known Good Commit

Branch `claude/trusting-babbage-cip84e`. Suite: **245 checks, 0 failures, exit 0**
on Godot 4.7.2 (Linux headless), two consecutive runs on 2026-11-30.

**2026-10-25 triage pass:** merged `main` into this branch (one commit: the PR
template; no gameplay files touched). The suite was not re-run then; the
2026-11-30 runs above cover the merged branch.

**2026-11-30 re-check of the reconstruction** (`d58af82`, 429 commits on): no
rule changed. Its recorded paddle widths (146 live, 219 in fixtures) imply a
73 px base, so Classic now uses 73 (All New keeps 60). See
`docs/DXBALL_REFERENCE.md` Addendum 4.

## Completed This Session

- **Reference:** read the decompiled, function-matched reconstruction of
  `DXBALL.EXE` (github.com/N0zoM1z0/dx-ball) for behaviour and numbers only.
  The owner chose to follow it. `docs/DXBALL_REFERENCE.md` Addendum 3 settles the
  UNCERTAIN rows and lists main-body claims the source contradicts.
- **Rules module** `scripts/rules.gd`: 9 addons, presets, saved to
  `user://dx_ball_settings.cfg`; **Rules & Addons** screen on the title menu.
- **Classic rules** implemented: 8 paddle zones, integer speed levels with the
  original's velocity truncation, 40-strike ramp, timer-less power-ups with the
  original semantics, the 1-in-19 drop table with one capsule at a time,
  arcing capsules, 2 × level scoring, last-brick fuse and 300-strike zap.
- **D-040** (campaign never ended) and **D-041** (Falling Bricks had no floor)
  fixed in both rule sets.
- Found and fixed along the way: D-049 (RNG-dependent pierce check), D-050
  (bullets surviving a clear), D-051 (shake drew simulation randomness).
- The 151 legacy checks run under All New and still pass; 92 new checks cover
  the rules module, the Rules screen and Classic.
- Mutation-tested (7 of 7 caught): wrong paddle zone, one-capsule rule removed,
  ramp disabled, grid floor removed, Extra Life quirk removed, bounce speed
  altered, capsule gravity removed. The serve check missed the wrong zone at
  first (80 and 75 degrees give the same level-5 vector); it now asserts the angle.

## Current Findings

- All New is intended to be the old rules exactly. Two places needed care to
  stay bit-identical: the serve must not normalise the direction twice, and
  `launch()` must keep resetting the modern speed. D-053 records the latter.
- The suite is not bit-reproducible run to run (D-052): process-time timers.
  A regression diff of printed scores is therefore not meaningful; rely on checks.

## Reproduction

```
godot --headless res://scenes/test_runner.tscn        # 243 checks, exit 0
godot --path . res://scenes/screenshot_runner.tscn    # writes /tmp/dxshots/*.png
open -a Godot --args --path .                         # play it
godot --headless --path . --export-release "macOS" build/macOS/DX-Ball.zip
godot --headless --path . --export-release "Windows" build/Windows/DX-Ball.exe
godot --headless --path . --export-release "Linux" build/Linux/DX-Ball.x86_64
```

Exports need the 4.7.2 export templates installed. Presets pack
`boards/*.txt` explicitly: the default filter takes resources only, and the
first export shipped without the campaign (it fell back to one placeholder
board). The universal macOS build needs `import_etc2_astc` on, and is ad-hoc
signed only (not notarized).

Controls: mouse = paddle · click/SPACE = serve, release grab, fire guns ·
ESC/P = pause · R = restart · Q = quit

## Files Currently Involved

- `scripts/rules.gd` — rule sets and addon toggles
- `scripts/ball.gd` — classic motion model alongside the modern one
- `scripts/powerup_manager.gd`, `powerup.gd`, `paddle.gd`, `bullet.gd`, `brick.gd`
- `scripts/game.gd` — scoring, drops, explosions, anti-stall, campaign end
- `scripts/main_menu.gd` — Rules & Addons screen
- `scripts/gameplay_test.gd` — sections headed `classic:` and `rules:`

## Next Actions

1. Brick types the original has and we do not: invisible bricks, bricks that
   turn indestructible when hit (FEATURE_PARITY A21).
2. Fireball / small-ball visuals; the last-brick rising hum.
3. D-052 — make timers count physics time so the suite is bit-reproducible.
4. Re-run the gauntlet (three critics) on the two rule sets.

## Do Not Forget

- A green harness is **not** a finished game.
- Never record PASS without runtime evidence. Prove a new check can fail first —
  this session's first serve check passed under a wrong zone until it also
  asserted the angle.
- The reconstruction is for behaviour and numbers. Never copy its code, and never
  use the original's boards, art or sound.
- Verify that string-anchored edits actually applied.

## Blockers

- None for builds: Windows, Linux and universal macOS exports work from Linux
  (2026-11-30, pre-release `v0.1.0-preview.1`). Proper macOS signing and
  notarization would need an Apple Developer ID.

# SESSION STATE

## Current Objective

Work the OPEN list in `docs/DEFECTS.md` (D-027, D-040 … D-048), highest value
first: **D-040 (the campaign has no ending)** and **D-047 (the suite is not
hermetic — it destroys the player's real `user://` save data)**.

## Current Stage

**Stage 6/7 — power-ups and board system, post-gauntlet repair.**
Not Stage 12. The earlier "ready to export" record was retracted; see
`GAUNTLET_STATUS.md`.

## Last Known Good Commit

`main`, pushed. Suite: **134 checks, 0 failures, exit 0**.

## Completed This Session

- **Phase 1 (parity):** boards moved to external data and grown 12 → 50
  (`boards/campaign.txt`, `tools/gen_boards.py`); persistent top-10 high-score
  table with initials entry; title menu wired (it had been unreachable dead
  code); frame-rate independence measured at 0.001 px across 30/60/120/144 Hz.
- **Phase 2 (gauntlet):** three independent critics, all FAIL, 23 findings.
- **Phase 3 (repair):** 12 findings fixed, each with a regression assertion.
  108 → 134 checks.
- Audited six foreign working-tree edits from another agent: four kept, one
  reverted, one documentation change corrected.

## Current Findings

- The gauntlet caught a campaign that **dead-ended at level 7** — and an
  analysis of mine that had declared those boards clean an hour earlier. My
  check looked at each brick's four neighbours; the correct test is a flood-fill
  from outside the grid. That is now asserted for all 50 boards.
- Power-up collection had **no coverage at all**. Proven by mutation: making
  every capsule uncatchable left the suite green at 108/0.
- The multiball life rule was recorded PASS while **no test could reach the
  branch** (`clear_all()` freed the extras before the loss was staged).
- Two of my own edits this session silently failed to apply because a string
  anchor had drifted. Both were caught only by the new assertions.

## Current Failure

None blocking. Ten findings open, listed in `docs/DEFECTS.md`.

## Reproduction

```
godot --headless res://scenes/test_runner.tscn        # 134 checks, exit 0
godot --path . res://scenes/screenshot_runner.tscn    # writes /tmp/dxshots/*.png
open -a Godot --args --path .                         # play it
```

Launch via `open -a Godot`, not the bare `godot` symlink: the symlink runs the
binary without bundle identity, so macOS screen capture cannot see the window.

Controls: mouse = paddle · click/SPACE = serve, release grab, fire guns ·
ESC = pause · R = restart · Q = quit

## Files Currently Involved

- `scripts/ball.gd`, `paddle.gd`, `brick.gd`, `wall.gd`, `bullet.gd`
- `scripts/game.gd`, `powerup.gd`, `powerup_manager.gd`, `high_scores.gd`
- `scripts/board_generator.gd` + `boards/campaign.txt` + `tools/gen_boards.py`
- `scripts/gameplay_test.gd` + `scenes/test_runner.tscn` — the only real evidence

## Next Actions

1. **D-040** — the campaign never ends; clearing board 50 re-serves board 50.
2. **D-047** — make the suite hermetic; it currently reads and destroys the
   player's real save data under `user://`.
3. **D-041** — Falling Bricks has no floor; repeated catches push the field
   permanently past the ball-loss line.
4. **D-027** — investigate the unexplained upward motion of a just-promoted ball.
5. Re-run the gauntlet on the settled result (three critics, not eight).

## Do Not Forget

- A green harness is **not** a finished game. The open rows are real gaps.
- Never record PASS without runtime evidence (§34, §36). This project has now
  produced false PASSes **three separate times**.
- Prove a new check can fail before trusting it — by mutation or a validity gate.
- Do not edit files underneath a read-only audit; that voided the first attempt.
- Eight-agent fan-outs have been killed by usage limits twice. Three works.
- Verify that string-anchored edits actually applied; two silently did not.

## Blockers

- macOS export templates for 4.7.2 absent (Stage 12 only, deliberately deferred).

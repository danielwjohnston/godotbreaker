# AUTOMATION PLAN — autonomous run, 2026-09-03

Governed by the ULTRA-GAUNTLET master prompt: §6 (autonomous continuation),
§4 (ULTRA inside, GAUNTLET outside), §32–36 (critic firewall, PASS rule),
§39 (stages), §2 (success hierarchy).

## Standing rules for this run

1. **No PASS without runtime evidence** (§34, §36). Every claim lands as an
   assertion in `scripts/gameplay_test.gd` or it is not claimed.
2. **A check that cannot fail is not evidence.** Any new probe is validated by
   sabotage or by a validity gate before it is trusted.
3. **Never edit files underneath a read-only audit.** Implementation settles and
   commits *before* critics run. (This invalidated the first audit attempt.)
4. **Commit at every coherent milestone** (§13). No large uncommitted state.
5. **Honest status.** Unverified stays UNVERIFIED in `GAUNTLET_STATUS.md`.

## Order of work

Priority follows the success hierarchy, not convenience. Content structure and
correctness outrank presentation.

### Phase 1 — structural (P1)
| Item | Why first |
|---|---|
| **B2** boards → external data | Blocks B1. Content cannot scale while boards are GDScript literals. |
| **B1** 12 → 50 boards | Largest single parity gap. Cheap once B2 lands. |
| **D1** high-score table + persistence | Named file in the original (`SCORE.DAT`); meta-progression is missing entirely. |
| **C2** wire the main menu | Three screens exist and are unreachable — dead code that reads as a feature. |

### Phase 2 — GAUNTLET
Run the multi-dimension adversarial audit against **settled, committed** code.
Independent critics, fresh context, each with one narrow dimension and an
explicit output contract (§9). Findings are adversarially verified before being
accepted (§34: try to disprove, not to confirm).

### Phase 3 — repair
Every CONFIRMED finding gets a fix **and** a regression assertion. FAILs return
to the builder role, then re-verify.

### Phase 4 — handoff
`SESSION_STATE.md`, `GAUNTLET_STATUS.md` and `docs/DEFECTS.md` updated to the
true state. Push. Leave the next action unambiguous.

## Explicitly out of scope this run

- Anything requiring the decompiled source or extracted assets (§1).
- Adopting the UNCERTAIN tuning numbers in `docs/DXBALL_REFERENCE.md`; they need
  observation, not more guessing.
- macOS packaging (§2 ranks it below game feel; export templates absent).
- P3 presentation work (sprites, fonts, copper bars) — real, but it cannot
  outrank structural gaps.

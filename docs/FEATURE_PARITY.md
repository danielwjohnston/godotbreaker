# FEATURE PARITY CHECKLIST

Purpose: enumerate the original's **feature surface** so gaps are visible rather
than merely unnoticed — including dimensions we had never specified.

Evidence: the shipped file manifest (filenames and sizes are facts), the
author's README (documentation), the in-game bonus table and, since 2026-10-16,
the decompiled reconstruction of the original — **for behaviour and numbers
only** (owner's decision; `docs/DXBALL_REFERENCE.md` Addendum 3). No code,
artwork, audio or board layouts are used. The original's rules are the
**Classic** rule set; this project's additions are toggleable addons
(`docs/RULESETS.md`).

Priority follows the success hierarchy (§2): game feel and correctness outrank
content volume, which outranks presentation polish.

Status: **DONE** · **PARTIAL** · **MISSING** · **N/A** (deliberately not matching)

---

## A. Core gameplay — mostly at parity

| # | Feature | Evidence | Ours | Status |
|---|---|---|---|---|
| A1 | Paddle / ball / brick loop | — | yes | **DONE** |
| A2 | Mouse paddle control | README | yes, direct mapping | **DONE** |
| A3 | Click to serve | README | yes | **DONE** |
| A4 | Multiple balls; losing one ≠ losing a life | README verbatim | yes, asserted | **DONE** |
| A5 | Lives ("paddles"); game over at zero | README | yes | **DONE** |
| A6 | Clear all bricks → next board | README | yes, asserted | **DONE** |
| A7 | 18 power-ups | bonus table | all 18 | **DONE** |
| A8 | Blue/red/grey capsule semantics | README verbatim | yes | **DONE** |
| A9 | Grab mode: click releases | README verbatim | yes | **DONE** |
| A10 | Shooting paddle: click fires | README verbatim | yes | **DONE** |
| A11 | Brick types incl. indestructible | bonus table implies | 4 types | **DONE** |
| A12 | Explosive chain reactions | bonus table | deterministic | **DONE** |
| A13 | Discrete paddle hit zones | DECOMPILED: **8** zones | 8 zones (Classic); continuous is an addon | **DONE** |
| A14 | Capsule drop inherits ball trajectory | DECOMPILED | ball dx, half dy, gravity (Classic); straight fall is an addon | **DONE** |
| A15 | Score scales with ball speed | DECOMPILED: 2 × level per hit | yes, both rule sets | **DONE** |
| A16 | +100 for catching any capsule | DECOMPILED | yes | **DONE** |
| A17 | Original power-up semantics (no timers, stepwise paddle, Split doubles, Zap softens, …) | DECOMPILED | Classic; remix is an addon | **DONE** |
| A18 | Original drop table and one-capsule-at-a-time | DECOMPILED | Classic; smart drops is an addon | **DONE** |
| A19 | Last-brick lightning fuse; 300-strike zap | DECOMPILED | Classic; 18 s lightning is an addon | **DONE** |
| A20 | Campaign ends after the last board | DECOMPILED | yes (D-040) | **DONE** |
| A21 | Invisible bricks; bricks that harden when hit | DECOMPILED | none | **MISSING** |

## B. Content volume — the largest gap

| # | Feature | Evidence | Ours | Status | Priority |
|---|---|---|---|---|---|
| B1 | ~50 boards | `DEFAULT.BDS` 20,000 bytes | **50** | **DONE** | — |
| B2 | Boards as external data | `.BDS` is a data file | `boards/campaign.txt` | **DONE** | — |
| B3 | Board editor | README links one | none | **MISSING** | P3 |
| B4 | Handcrafted board design | credited to Sarah Welch | 12 handcrafted | **PARTIAL** | P2 |

> B1+B2 together are the single biggest shortfall. Boards live in
> `board_generator.gd` as ASCII literals; they should load from a data file so
> content scales without touching code.

## C. Screens and flow — almost entirely absent

| # | Feature | Evidence | Ours | Status | Priority |
|---|---|---|---|---|---|
| C1 | Intro / splash screen | `INTRO.PCX` | none | **MISSING** | P2 |
| C2 | Main menu | `MAINMENU.PCX` + `.SBK` | wired; boots to it | **DONE** | — |
| C3 | High score screen | `HIGHSCOR.PCX` | none | **MISSING** | P2 |
| C4 | Playfield background art | `MBBKGRND.PCX` | flat colour | **MISSING** | P3 |
| C5 | Bonus table on title screen | README references it | none | **MISSING** | P2 |
| C6 | Text scroller | README: "read the scroller" | none | **MISSING** | P3 |
| C7 | Options / settings | compatibility mode exists | none | **MISSING** | P2 |

> C2 is the worst offender: three screen scripts (`main_menu.gd`,
> `level_select_screen.gd`, `campaign_stats_screen.gd`) exist and are unreachable
> — the game boots straight into play. Dead code that looks like a feature.

## D. Persistence

| # | Feature | Evidence | Ours | Status | Priority |
|---|---|---|---|---|---|
| D1 | High score table | `SCORE.DAT` (660 bytes) | persistent top-10 + initials | **DONE** | — |
| D2 | Name entry on high score | implied by table | none | **MISSING** | P2 |
| D3 | Campaign progress save | — | `campaign_persistence.gd`, unwired | **PARTIAL** | P2 |

## E. Audio

| # | Feature | Evidence | Ours | Status | Priority |
|---|---|---|---|---|---|
| E1 | Sound effects | 26 `.WAV` | **13**, generated | **PARTIAL** | P2 |
| E2 | Music | 6 `.MDS` tracks | **none** | **MISSING** | P2 |
| E3 | Distinct paddle vs wall bounce | `Boing` + `Ricochet` | yes | **DONE** |
| E4 | Level-complete fanfare | `Fanfare.wav` | yes | **DONE** |
| E5 | Gunfire / zap / paddle explosion | `Gunfire`/`Voltage`/`Padexplo` | yes | **DONE** |
| E6 | Saucer sound | `Saucer.wav` | none | **MISSING** | see F1 |
| E7 | Volume / mute control | — | none | **MISSING** | P2 |

## F. Entities and effects not yet specified anywhere

| # | Feature | Evidence | Ours | Status | Priority |
|---|---|---|---|---|---|
| F1 | **Saucer / UFO entity** | `Saucer.wav` | **nothing** | **MISSING** | P2 |
| F2 | Copper bars | README verbatim | none | **MISSING** | P3 |
| F3 | Sine scrollers | README verbatim | none | **MISSING** | P3 |
| F4 | Dot flags | README verbatim | none | **MISSING** | P3 |
| F5 | Animated sprites throughout | `MBALL2.SBK` is **319 KB** | flat vector shapes | **MISSING** | P3 |
| F6 | Bitmap fonts | 3 `.SBK` fonts | Godot default | **MISSING** | P3 |
| F7 | Brick visual themes | `CANDY.SBK`, `CHISEL2.SBK` | flat colours | **MISSING** | P3 |

> F1 was invisible until the manifest was read — a whole entity nobody had
> specified. F2–F4 are the Amiga demo-scene presentation the author explicitly
> set out to achieve; they are a large part of why the original feels the way it
> does, and we have none of it.

## G. Robustness

| # | Feature | Evidence | Ours | Status | Priority |
|---|---|---|---|---|---|
| G1 | Frame-rate independence | 0.001 px deviation across 30/60/120/144 Hz | **DONE** | — |
| G2 | Input latency budget | mouse is the defining control | unmeasured (§52) | **UNVERIFIED** | P2 |
| G3 | Pause | — | yes | **DONE** |
| G4 | Restart | — | yes | **DONE** |

---

## Ranked plan

**P1 — correctness and structural gaps**
1. G1 frame-rate independence (a physics bug here invalidates all tuning)
2. B2 move boards to a data file, then B1 grow 12 → ~50
3. C2 wire the main menu; either reach the three orphan screens or delete them
4. D1 high score table with persistence

**P2 — content and feedback**
5. E2 music, E1 remaining effects, E7 volume control
6. C1/C3/C5 intro, high-score and bonus-table screens
7. F1 saucer entity
8. ~~A14–A16 capsule trajectory and the scoring rules~~ — done with the Classic rule set; A21 brick types remain

**P3 — presentation identity**
9. F5–F7 sprite work, bitmap fonts, brick themes
10. F2–F4 copper bars, scrollers, dot flags
11. B3 board editor

## Honest summary

Gameplay mechanics are close to parity: the loop, all 18 modifiers, and the
rules the README states verbatim are implemented and asserted.

Everything **around** the gameplay is largely absent — screens, menus, music,
persistent scores, sprite work, and the demo-scene presentation the author
considered central. Plus one entity (F1) and one whole structural approach
(B2, data-driven boards) that had never been specified at all.

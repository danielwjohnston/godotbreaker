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
| A21 | Invisible bricks; bricks that harden when hit | DECOMPILED | `V` and `R`, boards 30+ and 34+ | **DONE** |

## B. Content volume — the largest gap

| # | Feature | Evidence | Ours | Status | Priority |
|---|---|---|---|---|---|
| B1 | ~50 boards | `DEFAULT.BDS` 20,000 bytes | **50** | **DONE** | — |
| B2 | Boards as external data | `.BDS` is a data file | `boards/campaign.txt` | **DONE** | — |
| B3 | Board editor | README links one | Ctrl-F1 or Board Editor on the title; saves the player's own set | **DONE** | — |
| B4 | Handcrafted board design | credited to Sarah Welch | 50 composed boards, pattern by pattern; the editor makes more | **DONE** | — |

> B1+B2 together are the single biggest shortfall. Boards live in
> `board_generator.gd` as ASCII literals; they should load from a data file so
> content scales without touching code.

## C. Screens and flow — almost entirely absent

| # | Feature | Evidence | Ours | Status | Priority |
|---|---|---|---|---|---|
| C1 | Intro / splash screen | `INTRO.PCX` | fade-in over the title | **DONE** | — |
| C2 | Main menu | `MAINMENU.PCX` + `.SBK` | wired; boots to it | **DONE** | — |
| C3 | High score screen | `HIGHSCOR.PCX` | top-10 table on the game-over screen | **DONE** | — |
| C4 | Playfield background art | `MBBKGRND.PCX` | our own: dark gradient, faint brick grid | **DONE** | — |
| C5 | Bonus table on title screen | README references it | Power-ups & Keys screen | **DONE** | — |
| C6 | Text scroller | README: "read the scroller" | sine scroller on the title | **DONE** | — |
| C7 | Options / settings | compatibility mode exists | Rules & Addons; F6 music switch | **DONE** | — |

> C2 is the worst offender: three screen scripts (`main_menu.gd`,
> `level_select_screen.gd`, `campaign_stats_screen.gd`) exist and are unreachable
> — the game boots straight into play. Dead code that looks like a feature.

## D. Persistence

| # | Feature | Evidence | Ours | Status | Priority |
|---|---|---|---|---|---|
| D1 | High score table | `SCORE.DAT` (660 bytes) | persistent top-10 + initials | **DONE** | — |
| D2 | Name entry on high score | implied by table | three initials, asserted | **DONE** | — |
| D3 | Campaign progress save | — | saved per cleared board; Continue Campaign on the title | **DONE** | — |

## E. Audio

| # | Feature | Evidence | Ours | Status | Priority |
|---|---|---|---|---|---|
| E1 | Sound effects | 26 `.WAV` | **14**, generated: one for every event the game sounds, plus the fuse hum | **DONE** | — |
| E2 | Music | 6 `.MDS` tracks | 3 tunes of our own; F5 next, F6 off, as the original | **DONE** | — |
| E3 | Distinct paddle vs wall bounce | `Boing` + `Ricochet` | yes | **DONE** |
| E4 | Level-complete fanfare | `Fanfare.wav` | yes | **DONE** |
| E5 | Gunfire / zap / paddle explosion | `Gunfire`/`Voltage`/`Padexplo` | yes | **DONE** |
| E6 | Saucer sound | `Saucer.wav` | DECOMPILED: it is the sound of catching a good capsule, which ours has | **DONE** | — |
| E7 | Volume / mute control | — | F6 music off/on, F7 sound effects off/on; both saved | **DONE** | — |

## F. Entities and effects not yet specified anywhere

| # | Feature | Evidence | Ours | Status | Priority |
|---|---|---|---|---|---|
| F1 | ~~Saucer / UFO entity~~ | `Saucer.wav` | DECOMPILED: no such entity; `Saucer.wav` is the good-capsule catch sound | **N/A** | — |
| F2 | Copper bars | README verbatim | behind the title logo | **DONE** | — |
| F3 | Sine scrollers | README verbatim | along the bottom of the title | **DONE** | — |
| F4 | Dot flags | README verbatim | one each side of the title | **DONE** | — |
| F5 | Animated sprites throughout | `MBALL2.SBK` is **319 KB** | our own drawn look: bevelled bricks, spinning ball, fire, icons | **N/A** — deliberate |
| F6 | Bitmap fonts | 3 `.SBK` fonts | Godot default | **N/A** — deliberate |
| F7 | Brick visual themes | `CANDY.SBK`, `CHISEL2.SBK` | one bevelled theme | **N/A** — deliberate |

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

## Status (2026-12-01)

Every row is DONE except three, all deliberate (N/A): the original's sprite
art, bitmap fonts and brick themes are its own creative work, and this game
keeps its own drawn look instead. One row stays UNVERIFIED: G2, input latency,
which needs a measurement on real hardware that a headless suite cannot make
(the paddle takes the mouse position with no smoothing, in the same physics
step that resolves the ball).

The gameplay follows the original exactly in the Classic rule set
(`docs/RULESETS.md`, every rule asserted by the suite), with this project's
remix available as addons. The full game loop is in place: title with the
original's demo-scene dressing, power-up guide, rules screen, board editor,
50-board campaign with an ending, high scores with initials, saved progress,
music and effects.

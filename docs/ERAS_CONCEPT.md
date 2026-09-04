# ERAS — a concept, not a commitment

Status: **DESIGN SKETCH.** Nothing here is implemented. Recorded so the idea
survives the conversation, and so the cost of each part is visible before anyone
starts building.

## The premise

DX-Ball debuted in **1996**. Its own ancestry is already a timeline:

    Pong 1972 -> Breakout 1976 -> Arkanoid 1986 -> Megaball 1991 -> DX-Ball 1996

So a campaign that walks forward through visual and mechanical eras is not a
gimmick bolted onto a breakout game — it is the genre narrating itself.

50 boards divide into **5 eras of 10** with no structural change. The board set
is already external data with a per-level palette pass, so era is a property the
generator can already express.

**The structural beat worth protecting:** era 3 is DX-Ball's own. The player
passes *through* the game being honoured at the exact midpoint, then keeps
going. Everything before it is where the genre came from; everything after is
where it went. That is the whole idea in one sentence, and it is free.

## They are chapters, and that is the point

Framing these as **chapters** rather than skins is the more useful idea, because
it buys structural things a palette swap does not:

- **Fifty boards currently have no shape.** Board 12 and board 38 differ in
  layout and nothing else. Chapters give the run an arc, and give the player a
  sense of *where they are* in it.
- **Breathing points.** A title card between chapters is a natural rest, an
  obvious save point, and the place to show chapter score and lives remaining.
- **It gives the campaign an ENDING.** This is not hypothetical: `D-040` is an
  open defect — clearing board 50 currently re-serves board 50 forever. Finishing
  a final chapter is a real ending with a natural credits beat, so the chapter
  structure and the missing-ending bug resolve into the same piece of work.
- **The level-select screen becomes a chapter-select**, which is a far better
  interface than a 50-cell grid, and that screen already exists (unwired).
- **Difficulty can reset per chapter.** Each chapter re-teaches with its own
  vocabulary instead of the current single unbroken ramp across all 50.
- **It is a reason to keep playing.** "One more board" is weak. "I want to see
  what the next chapter looks like" is the thing that actually pulls people
  through a 50-board game.

## The five eras

| Lv | Era | Look | Mechanics available | Sound |
|---|---|---|---|---|
| 1–10 | **1970s** | 1-bit. White on black, no colour. CRT curvature, scanlines, phosphor bleed. | **None.** Paddle and ball only. Ball accelerates as the board empties, as Breakout did. | Single square-wave blip. Two pitches. |
| 11–20 | **1980s** | 16-colour, hard-edged sprite work, black background, arcade bezel framing. | Capsules appear — the 1986 set only: Expand, Laser (our Shooting Paddle), Multiball, Slow. | Chiptune. Square + triangle, arpeggios. |
| 21–30 | **1990s** | **Home.** 256-colour, bevelled bricks, Amiga demoscene furniture — copper bars, a sine scroller, dot flags. | The full 18. | Our current G-minor set: sampled-feeling, low, warm. |
| 31–40 | **2000s** | Early-3D vocabulary in 2D: gradients, specular highlights, bloom, lens flare, particle debris with momentum. | Physical additions — bricks that tumble, chain reactions with force, shockwaves. | Compressed, wide, reverbed. Loudness-war era, deliberately. |
| 41–50 | **2010s–20s** | Dynamic 2D lighting, soft shadows, volumetrics, chromatic aberration, colour grading. | Rules bend: modifiers that alter the board's own logic rather than the paddle or ball. | Sparse, sub-heavy, sound-designed rather than musical. |

## Honest cost, given what we actually have

Our renderer is `ColorRect` and `Polygon2D`. That constrains what is cheap.

**Cheap — days, not weeks**
- **Palette per era.** Brick colours already come from `board_generator` per type.
- **Background per era.** One `ColorRect`/shader behind the playfield.
- **Audio per era.** `tools/gen_audio.py` is already parameterised by waveform,
  tuning and envelope. An era argument regenerates the whole set in a new voice.
  This is the single highest impact-per-effort item on the page.
- **Mechanic gating per era.** `droppable_now()` already filters the pool by
  board state. Filtering by era as well is a few lines.

**Moderate**
- **Post-process per era.** One `CanvasLayer` + `ShaderMaterial` over the
  playfield: scanlines and barrel distortion for the 70s, dithering for the 80s,
  bloom for the 00s, aberration and grading for the 10s. One shader, era-indexed
  uniforms.
- **Particle behaviour per era.** Existing debris, retuned.

**Expensive — and one is impossible as stated**
- **Ray tracing is not happening in a 2D Godot game.** But it is also not what
  the idea needs. Godot's `Light2D` with normal maps, soft shadows and a bloom
  pass produces the *impression* convincingly, and in 2D that reads better than
  literal RT would. Worth being straight about: the last era should promise
  "modern lighting", not "ray traced".
- **Per-era sprite work.** The real cost. Five distinct visual identities is an
  artist's job, not a shader's.

## Chapter 51 — the future

Chapters 1–5 recreate authored eras. **The future cannot be authored, so it is
generated.** The form matches the content, and it makes the finale the one board
no walkthrough can spoil.

At the threshold the player chooses:

| | **FRIENDLY** | **ADVERSARY** |
|---|---|---|
| Drops | the capsules you actually chase | the capsules you actually avoid |
| Board | tuned toward how you play | tuned against how you play |
| Scoring | normal | multiplied — it has to be worth choosing |

The sharp version of this is **not** "friendly = good capsules, adversary = bad
capsules". It is **revealed preference**: the game has watched which capsules you
caught and which you let fall for fifty boards.

- FRIENDLY drops what you demonstrably chase. If you always go for Grab and
  FireBall, the future hands you Grab and FireBall.
- ADVERSARY drops what you demonstrably dodge — *your* avoided set, not a generic
  hazard list. For a player who never takes Fast Ball, the future is fast. For a
  player who hoards Extra Life, it stops giving them.

That is far more pointed than a fixed "hard mode", and it is different for every
player without anyone authoring a variant.

### The design risk, stated plainly

"Adversary punishes you with only kills and smalls and lose-a-life" as literally
described is not a game, it is a losing screen. If there is no counterplay the
choice is a trap, nobody picks it twice, and the finale becomes a joke rather
than a gauntlet.

It needs to be **hard but winnable**. Options, cheapest first:
- Fewer bricks, so the board is short even while conditions are hostile.
- Hazards drop at a *rate*, not exclusively — the good stuff is rare, not absent.
- One guaranteed lifeline mid-board, so there is a comeback to play toward.
- Score multiplier large enough that clearing it is the real high score.

The feeling to aim for is "I chose this and I can beat it", not "I was punished
for curiosity".

### What it needs that we do not have

Everything else is in place — `droppable_now()` is already a state-filtered pool
(making it *weighted* is small), `board_generator` already spawns from data, and
`campaign_persistence` already writes a save.

The missing piece is **a play profile**: per-capsule-type counts of spawned,
caught, and let-fall. Catch rate per type is the whole signal.

That is one dictionary, incremented in two places already wired
(`_on_powerup_activated` for catches, capsule despawn for misses), persisted
alongside the campaign save. It is cheap, and it is worth building **before**
any of the chapter work — because it also answers balance questions we currently
guess at: which capsules do players actually want? Is Falling Bricks read as a
hazard or a tool? Is the drop rate right?

## The roadmap this implies — and its prerequisite

A play profile that correlates outcomes against **board features** is stronger
than one that only counts capsule catches. Capsule preference is what a player
reaches for; feature correlation is what actually hurts them, which they may not
themselves know.

Features computable for free from the existing ASCII board data:
% indestructible, % multi-hit, % explosive, fill density, field depth, largest
open channel, pocket count. Outcomes to correlate: lives lost on that board,
time to clear, bricks per minute, and — the strongest single signal — whether
the player **used Level Warp to skip it**, which is explicit avoidance.

### Measured 2026-09-04: the content cannot support this yet

    % indestructible across all 50 boards
      0%      26 boards
      1-14%   21 boards
      15-29%   0 boards      <-- nothing here at all
      30%+     3 boards      <-- and all three are the same pattern

`apply_palette()` only places `I` on the bottom row every fifth column, so a
board is either ~0% indestructible or (for Stronghold) 44%. There is no middle,
and the entire high band is one archetype repeated three times.

**Three samples of one pattern cannot profile a player.** The variance the
profile would learn from does not exist. Depth is similarly lopsided: 21 of 50
boards are the maximum 8 rows.

Better distributed already: multi-hit appears on 41/50 boards, explosive on
38/50, and fill density spans 24–96 cells.

### Order of work

1. **Board variety.** Spread indestructible content across a real range and
   break the single-archetype dependency. Without this, steps 2 and 3 learn
   nothing. This is also the cheapest step — it is generator parameters.
2. **Play profile.** Per-capsule catch rates plus per-feature outcome buckets,
   persisted with the campaign save. Small, and it immediately answers balance
   questions currently settled by argument: is 15% the right drop rate, is
   Falling Bricks read as hazard or tool, which capsules do players ignore.
3. **Chapters.** The five eras, with a title card and a chapter-select. Resolves
   D-040 by giving the campaign an ending.
4. **Chapter 51.** The generated finale, driven by the profile from step 2.

Steps 1 and 2 are worth doing **regardless of whether chapters ever happen** —
one fixes a real content weakness, the other replaces guesswork with data.

### A caution on thin data

Even with better variety, a single playthrough is ~50 boards. Bucketed by
feature that is a handful of samples per bucket, and two unlucky deaths will
look like a preference. The profile must degrade gracefully: fall back to
neutral when a bucket is thin, and accumulate across playthroughs rather than
judging from one. A finale that over-fits to noise will feel arbitrary rather
than personal, which is the exact opposite of the intent.

## Boards as skill tests, not difficulty ratings

The stronger frame: a board is not "hard" or "easy", it **asks a specific
question**. Difficulty is a by-product of which question, and of how well this
player answers that kind.

Right now our 50 boards vary by *pattern* and *palette* but test one skill —
track the ball, position the paddle. A player good at board 3 is good at board
38. Geometry changes; the demand does not.

### A working taxonomy of what a breakout game can actually test

| Skill | The question the board asks | How a board asks it |
|---|---|---|
| **Angle control** | can you put the ball *there*? | a narrow channel, or bricks only reachable off a steep return |
| **Restraint** | can you decline? | hazards outnumbering bonuses in the drop pool |
| **Prediction** | can you play what you cannot see? | invisible bricks (the original's board 45) |
| **Precision under constraint** | can you play small? | a board that opens with Super Shrink |
| **Target prioritisation** | do you hit the *right* brick first? | explosive clusters where order changes the cascade |
| **Multiball management** | can you track three? | layouts that pay off splitting |
| **Speed tolerance** | can you keep up? | a board that ramps and never lets the ball slow |
| **Triage under pressure** | what do you abandon? | a descending field |
| **Recovery** | how do you play *after* it goes wrong? | measured after a life is lost, not designed for |
| **Denial** | can you *not* clear something? | leaving a brick to farm capsules — expert behaviour the reference playthrough describes |

### Why this fixes the thin-data problem

Earlier this document warns that ~50 boards bucketed by feature gives a handful
of samples per bucket, so two unlucky deaths look like a preference.

Skill-based boards dissolve that. A death is **one** sample per board; a skill is
sampled continuously *within* one:

- **Angle control** — every paddle return: did it travel toward remaining
  bricks, or into empty space?
- **Restraint** — every capsule that falls: caught, declined, or missed while
  reaching?
- **Prediction** — every invisible-brick contact: was the paddle already moving
  the right way before the bounce resolved?
- **Triage** — every descending field: which bricks got cleared first?

Hundreds of samples per playthrough instead of fifty. That is the difference
between a profile that knows you and one that over-fits to a bad night.

### What it costs

Board authoring stops being layout and becomes **intent**. Every board needs a
declared question, and the generator needs to know how to pose each one. That is
real work, and it is the honest reason this is a sketch rather than a plan.

The compensation: a procedural board becomes *specifiable*. "Generate a board
that tests angle control at medium difficulty" is a tractable instruction. "Generate
a fun board" is not.

### And it sharpens chapter 51

Friendly and adversary stop being capsule lists and become skill selections:

- **FRIENDLY** — the finale asks the questions you answer best.
- **ADVERSARY** — it asks the ones you answer worst.

That is a far better final beat than "bad capsules fall". The game says: *this
is the thing you never learned* — and then gives you one board to prove it wrong.

## Set pieces, separate from eras

The falling-blocks idea is a **set piece**, not an era — one board where the
field continuously descends and wraps top to bottom. Mechanically it is close to
Falling Bricks, which already exists, plus a wrap. That makes it cheap.

One caution, stated once and factually: Tetris is unusually aggressively
enforced, including on look-and-feel, and the folk tune associated with it has
public-domain *composition* but not public-domain *arrangements*. A descending
block field with our own music is fine; a recognisable pastiche is the one place
in this project where the originality rule (§1) has real teeth.

## What to build first, if anything

**Spike one era, end to end, before committing to five.** Era 1 (1970s) is the
right choice: it is the most visually distinct, the cheapest to build (removing
things, not adding), and it tests the hardest question — whether a board with no
power-ups at all is still fun for ten levels.

If ten power-up-free boards are boring, the whole structure needs rethinking,
and better to learn that from one era than from five.

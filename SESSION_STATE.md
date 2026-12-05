# SESSION STATE

## Current Objective

**Version 1.0.5: the port is feature-complete.** Classic follows the original
DX-Ball 1.07 (`docs/RULESETS.md`); this project's remix is a set of addons.
`docs/FEATURE_PARITY.md` has every row DONE except the original's own sprite
art, fonts and themes (deliberately not copied) and G2 (input latency,
unmeasured). Releases are published by `.github/workflows/release.yml` when the
owner pushes a `v*` tag, or when it is run by hand with a tag name. Published:
`v0.1.0-alpha.1`, `v1.0.0`, `v1.0.1` (the web build fix, D-058), `v1.0.2`
(the window fixes, D-060 and D-061), `v1.0.3` (the iPhone browser crash,
D-062), `v1.0.4` (D-052, D-063) and `v1.0.5` (D-065, D-066).

## Current Stage

**Stage 15 — released; patch releases only.**

## Last Known Good Commit

Branch `claude/trusting-babbage-cip84e`. Suite: **320 checks, 0 failures** on
Godot 4.7.2 (Linux headless), 2026-12-05. The same suite also passes running on
the data packed inside the Windows and macOS builds.

## Completed This Session

**2026-12-05 — after 1.0.5: the suite is reproducible (D-064):**
- The harness was never seeded: the game asked `OS.has_feature("headless")`,
  a tag Godot 4 does not have, so every suite run drew a fresh seed. It now
  asks the display server. Two runs side by side hold the same RNG state at
  all 320 checks and print the same 320 check lines.
- The lightning bolt's shape draws from the effects RNG, not the game's.
- New check: `the suite runs on the fixed seed`.

**2026-12-05 — 1.0.5: two frozen balls, found by soaking each rule set:**
- `tools/soak.gd` takes a rule set (`classic`, `combo`, `all_new`) and a
  starting board (`from=37`), counts every engine error, and re-aims on every
  catch. 40 minutes of each rule set: no engine errors, nothing piles up. All
  New from board 36 finished the campaign four times; Classic from 37 reached
  board 50 and the end.
- D-065: balls bounced off each other (every body was on physics layer 1); the
  original's never interact. A pair jammed against the top wall for good on
  board 37. Balls now have their own layer and see only the world.
- D-066: a ball between the paddle's end and a wall, with no room to pass,
  hung frozen in every rule set: Godot named the wall, not the paddle that
  blocked it. As in the original, a falling ball touching the paddle is now a
  paddle hit.
- Four new checks. Each fix's check fails without it (the D-066 one in all
  six rule-set and wall cases). Five 30-minute Classic soaks from board 37
  afterwards: no frozen ball, no engine errors.
- Released `v1.0.5` (PR #10; release workflow run by hand). Checked: all four
  downloads match `SHA256SUMS.txt`; `-- --self-test` in the downloaded Linux
  build passes 319 of 319, as do the exported Windows, macOS and Linux
  programs in CI. The live Pages site serves 1.0.5.
- Long browser sessions under iPhone 13 emulation (invincible via the dev
  console, served and swiped by touch): 6 minutes on this build and 4 minutes
  on the live site with a board cleared every minute. One music source the
  whole time (291 after 30 s on 1.0.2), flat 80 MB of wasm memory, no crash.
  9-10 fps there is the container's software renderer filling a 3x canvas
  (44 fps at 1x). Each new board logs 6 WebGL warnings (D-067); frames
  captured right after look right.

**2026-12-05 — 1.0.4: long-play soak, D-052, D-063:**
- `tools/soak.gd`: a bot paddle plays the campaign for N game minutes and
  prints object, node, orphan and memory counts. 40 minutes (17 boards, two
  games): nothing piles up. 379 short games: static memory steps up, but a
  plain test scene does the same, so it is the engine's (DEFECTS.md, "Measured").
- D-052: the re-serve and board-transition waits count physics steps. Two
  suite runs print the same scores. A new check fails with the old timer
  (step 37, 3 runs of 3).
- D-063: catching Split Ball on contact (Combo, All New) logged 16 engine
  errors. The catch now completes after the physics step. A `Logger` in the
  suite collects engine errors, so the check can see them.
- Ran the suite 8 times in a row: 315 of 315 each time. One test-helper race
  that my D-063 change exposed (2 runs in 8) is fixed.
- Still varied run to run: values drawn from the RNG (D-064, fixed after 1.0.5).

**2026-12-05 — 1.0.3: the iPhone browser crash (D-062):**
- The owner's iPhone (iOS 18+) showed Safari's "A problem repeatedly occurred"
  a brick or two into a game. Cause: the audio manager re-sent the pause state
  to the music every frame, and Godot 4.7.2's web audio restarts a sound on a
  new Web Audio source for every "not paused" without stopping the old one.
  Counted in Chromium under iPhone emulation by wrapping
  `AudioContext.createBufferSource`: the live 1.0.2 site had 291 sources still
  playing 30 s into a game; the fix holds one, none while paused.
- The music and hum players are now `PROCESS_MODE_PAUSABLE`, so the engine
  pauses and resumes them once each way. Six new checks; four mutants caught.
- WebKit cannot run here, so the fix is verified in Chromium only. The owner
  retests on the phone.

**2026-12-05 — 1.0.1 and 1.0.2 published:**
- `v1.0.2` released the same way. Checked: all five downloads match
  `SHA256SUMS.txt`; `-- --self-test` in the downloaded Linux build passes 305
  of 305; it played with real X input under a window manager (score 120, a
  Wide capsule caught), and with no window manager its frame fills the window;
  the live Pages site plays in a 1200x700 Chromium window, centred, with no
  errors. CI ran the same frame check in the exported programs: Windows 800x600,
  macOS 1024x645 (menu centred), Linux 1120x840.
- PR #5 merged; `v1.0.1` published by running the release workflow by hand
  (this session's git access cannot push tags). Checked: all five downloads
  match `SHA256SUMS.txt`; `-- --self-test` in the downloaded Linux build passes
  300 of 300; the live Pages site plays in Chromium with no errors (the 1.0.0
  site logged 33 in the same run).
- The real-input play test of the downloaded Linux build found D-060: in one
  launch the frame was drawn at 1280x960 inside a 1120x840 window, cropped,
  and clicks missed the menu. Godot's X11 backend skipped telling the root
  Window about the resize. Fixed by resizing through the `Window` node.
  The game's `--screenshot` run now checks the frame fills the window, and
  CI fails on a mismatch.
- D-061: the title menu and game-over screen stayed top-left in a window that
  is not 4:3 (seen in the macOS CI frame: macOS shrinks a window too big for
  the screen). They now centre themselves and follow resizes.
- Version 1.0.2 in `project.godot` and every export preset.

**2026-12-01 — the published releases:**
- `v1.0.0` checked: all five downloads match `SHA256SUMS.txt`; the Linux build
  played with real X input (title, Arcade Mode, serve, bricks broken, game
  over); the full suite (292 checks) passes on the game data packed inside the
  Windows `.exe` and the macOS `.app`.
- `v0.1.0-alpha.1` checked the same way, and its web build and the live Pages
  site played in Chromium.
- That play-through found D-058: the browser build logged an error every frame
  (pointer confinement is refused in a browser) and its Quit froze the canvas.
  Fixed here; a web export of this branch plays in Chromium with no errors.
- Version 1.0.1 in `project.godot` and every export preset.
- `-- --self-test` makes a shipped build run the suite; CI's new `launch` job
  runs it in the exported program on Windows, macOS and Linux runners. Release
  templates refuse a scene path, so this is the only way into a real build.
  First run: the Windows and Linux programs passed every check; on macOS one
  check failed from test timing on a slow runner (D-059), fixed and reproduced
  here with `--max-fps 10`. Since then all three pass 299 of 299.
- The launch job also starts each program with its renderer on. Windows fell
  back to ANGLE on Direct3D 11 (no OpenGL 3.3 driver on the runner) and drew
  the title; macOS used ANGLE on Metal. The game saves its own frame
  (`-- --screenshot`), since macOS blocks capturing other apps' windows.

**2026-12-01 — finishing the port:**
- Original brick types: invisible (`V`) and hardening (`R`), in boards 30+/34+.
- Remaining Classic details: blast chains a step every 4 frames, 5 px catch
  inset, no capsule for bricks Thru smashes early, fireball look, rising
  last-brick fuse hum.
- Music (3 tunes of our own, F5/F6), F7 sound switch, Power-ups & Keys guide,
  board editor (Ctrl-F1), title copper bars / dot flags / sine scroller / fade-in,
  playfield backdrop.
- Playability: window fits the screen; cursor confined in play; focus loss
  pauses; title menu gap closed. D-054..D-057.
- Release builds verified: the Linux build played with real X input (xdotool)
  under a window manager -- title, Arcade Mode, serve, bricks broken, game over;
  the full suite run on the Windows and macOS builds' own packed data. Wine
  crashes at start-up in this container, so the Windows engine binary itself
  was not launched.

**Earlier:**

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
- The suite is reproducible run to run (D-052, D-064): two runs print the
  same 320 check lines, details included, so a diff of two runs' output is a
  meaningful regression check.

## Reproduction

```
godot --headless res://scenes/test_runner.tscn        # 320 checks, exit 0
godot --headless --fixed-fps 60 --path . --script res://tools/soak.gd -- 40   # leak watch
godot --path . res://scenes/screenshot_runner.tscn    # writes /tmp/dxshots/*.png
open -a Godot --args --path .                         # play it
godot --headless --path . --export-release "macOS" build/macOS/DX-Ball.zip
godot --headless --path . --export-release "Windows Desktop" build/Windows/DX-Ball.exe
godot --headless --path . --export-release "Linux" build/Linux/DX-Ball.x86_64
godot --headless --path . --export-release "Web" build/Web/index.html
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

1. Owner: replay the browser build on the iPhone (1.0.3 or later), past
   board 1, with a pause and resume.
2. Play the Windows and macOS builds by hand once: CI starts their renderers
   and saves a frame, but no person has played them on real hardware.
3. Re-run the gauntlet (three critics) on the two rule sets.

## Do Not Forget

- A green harness is **not** a finished game.
- Never record PASS without runtime evidence. Prove a new check can fail first —
  this session's first serve check passed under a wrong zone until it also
  asserted the angle.
- The reconstruction is for behaviour and numbers. Never copy its code, and never
  use the original's boards, art or sound.
- Verify that string-anchored edits actually applied.

## Blockers

- Publishing a GitHub release: this cloud session type is refused (HTTP 403);
  the owner pushes the tag and the release workflow does the rest. Builds: Windows, Linux and universal macOS export from
  Linux. Proper macOS signing and notarization would need an Apple Developer ID.

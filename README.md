# DX-Ball Godot: An Original Arcade Brick-Breaker

A modern, polished arcade brick-breaking game inspired by the nostalgia and gameplay experience of classic DX-Ball, built natively for Apple Silicon macOS using Godot 4.x.

## Mission

Create an **original, creatively independent** arcade experience that captures what made DX-Ball memorable—immediate control, satisfying destruction, compelling pacing—while presenting a distinct modern identity.

**Not a copy. Not a port. An homage.**

## Rule sets

The game plays by the **original DX-Ball 1.07 rules** by default (**Classic**).
Everything this project adds is an addon you can switch on from the title menu's
**Rules & Addons** screen, singly or through a preset: **Combo** (original rules
with the modern feel) or **All New** (every addon). See
[docs/RULESETS.md](docs/RULESETS.md).

## Project Status

**Version 1.0.5 — feature-complete port.** The original's rules (Classic), its
brick types, power-ups, scoring and anti-stall, a 50-board campaign with an
ending, high scores, saved progress, music, a power-up guide, a rules screen,
the board editor and the title's demo-scene dressing are all in, and every rule
is asserted by the test suite (319 checks). Builds export for Windows, Linux,
macOS and the web. See [SESSION_STATE.md](SESSION_STATE.md) and
[docs/FEATURE_PARITY.md](docs/FEATURE_PARITY.md).

**Get it:** downloads for Windows, macOS and Linux are on the
[Releases page](https://github.com/danielwjohnston/godotbreaker/releases), or
[play it in the browser](https://danielwjohnston.github.io/godotbreaker/).

## Playing

| Input | Does |
|---|---|
| Mouse | Moves the paddle (the cursor is hidden while you play, and kept in the window on desktop) |
| Click or Space | Serves, lets go of a grabbed ball, fires the guns |
| P or Esc | Pause (switching to another window pauses too) |
| F5 / F6 / F7 | Next tune / music off-on / sound effects off-on |
| R / Q | Restart / quit (no Q or Quit button in the browser: close the tab) |
| Ctrl-F1 at the title | Board editor (also on the title menu) |

The title menu also has **Rules & Addons** (Classic, Combo, All New, or your
own mix) and **Power-ups & Keys**, a guide to every capsule.

## Development Framework

This project follows the **ULTRA-GAUNTLET** methodology:

- **ULTRA discipline**: rigorous investigation, hypothesis testing, evidence-based iteration
- **GAUNTLET discipline**: independent criticism, fresh-context review, no self-certification

Every subsystem is verified before proceeding. Simulation is separated from presentation. Randomness is seeded and reproducible. Invariants are automated.

## Quick Links

- [Environment Documentation](docs/ENVIRONMENT.md) — verified platform capabilities
- [Session State](SESSION_STATE.md) — current work and blockers
- [Gauntlet Status](GAUNTLET_STATUS.md) — subsystem verification tracking
- [Master Prompt](https://github.com/anthropics/claude-code) — complete project methodology (121 sections)

## Development Stages

1. **Stage 0** — Environment Reconnaissance
2. **Stage 1** — Reference Research (DX-Ball analysis)
3. **Stage 2** — Behavioral Specification
4. **Stage 3** — Prototype Zero (core physics & feel)
5. **Stage 4** — Core Vertical Slice (one polished board)
6. **Stage 5** — Gameplay Architecture (simulation/presentation separation)
7. **Stage 6** — Power-Up Laboratory
8. **Stage 7** — Board System
9. **Stage 8** — Visual Identity
10. **Stage 9** — Full Campaign (50+ original boards)
11. **Stage 10** — UX, Persistence & Accessibility
12. **Stage 11** — Performance & Reliability
13. **Stage 12** — macOS Packaging
14. **Stage 13** — Full-Game Gauntlet
15. **Stage 14** — Release Candidate
16. **Stage 15** — Final Independent Audit

## Repository Structure

```
dx-ball-godot/
├── docs/                    # Authoritative project documentation
│   ├── ENVIRONMENT.md       # Platform capabilities (Stage 0)
│   ├── DXBALL_REFERENCE.md  # Reference research (Stage 1)
│   ├── NOSTALGIA_MODEL.md   # Hypothesis ranking (Stage 1)
│   ├── GAME_SPEC.md         # Behavioral spec (Stage 2)
│   ├── INVARIANTS.md        # Gameplay guarantees (Stage 2)
│   ├── ARCHITECTURE.md      # System design
│   ├── POWERUP_INTERACTIONS.md # Effect matrix
│   ├── DECISIONS.md         # Design decisions & rationale
│   ├── DEFECTS.md           # Bug tracker
│   └── TESTING.md           # Test strategy
├── scenes/                  # Godot scenes
├── scripts/                 # GDScript source
├── resources/               # Godot resources (themes, shaders, etc.)
├── assets/                  # Project assets (images, etc.)
├── audio/                   # Sound effects and music
├── ui/                      # UI scenes and scripts
├── boards/                  # Board data and layout definitions
├── tests/                   # Automated tests
├── tools/                   # Development utilities
├── evidence/                # Test results and verification artifacts
├── SESSION_STATE.md         # Current session state (for handoff)
├── GAUNTLET_STATUS.md       # Subsystem verification tracking
├── ATTRIBUTION.md           # Third-party asset attribution
└── README.md                # This file
```

## Requirements

- **macOS** 11.0 or later (native Apple Silicon support)
- **Godot 4.x** (ARM64 native build)
- **Git** 2.x

## Current Blockers

- **Godot 4.x not installed** — Download from https://godotengine.org/download
  - Select ARM64 macOS native build
  - Install before proceeding to Stage 1

## Building and testing

Needs Godot 4.7.2 and, for exports, its export templates.

```bash
godot -e                                             # open in the editor
godot --headless res://scenes/test_runner.tscn       # the suite: 319 checks
godot --headless --fixed-fps 60 --path . --script res://tools/soak.gd -- 40   # 40 min of bot play: leak watch
godot --headless --fixed-fps 60 --path . --script res://tools/soak.gd -- 30 classic from=37   # late boards, one rule set; counts engine errors
godot --headless --path . --export-release "macOS"   build/macOS/DX-Ball.zip
godot --headless --path . --export-release "Windows Desktop" build/Windows/DX-Ball.exe
godot --headless --path . --export-release "Linux"   build/Linux/DX-Ball.x86_64
godot --headless --path . --export-release "Web"     build/Web/index.html
python3 tools/gen_boards.py   # regenerate the campaign
python3 tools/gen_audio.py    # regenerate the sound effects
python3 tools/gen_music.py    # regenerate the music (numpy + ffmpeg)
```

CI also launches the exported Windows, macOS and Linux programs on GitHub's
Windows, macOS and Linux machines: `DX-Ball --headless -- --self-test` runs the
whole suite inside a shipped build (release builds accept no scene path), then
each program starts again with its renderer on and saves the frame it drew
(`-- --screenshot <path>`), uploaded as a CI artifact. The job fails if that
frame does not exactly fill the program's window.

Pushing a tag `v*` runs `.github/workflows/release.yml`: the suite, the four
exports, and a GitHub release with the archives and `SHA256SUMS.txt`. The same
workflow can be started by hand (Actions → Release → Run workflow) with a tag
name; it then tags the commit it built. A push to
`main` redeploys the browser build to GitHub Pages.

The macOS build is universal and ad-hoc signed, not notarized: open it the first
time with right-click → Open, or System Settings → Privacy & Security → Open
Anyway.

## Philosophy

> "Game feel is the highest priority. Correctness serves feel. Responsiveness serves feel. Readability serves feel. Everything else is secondary."

- Ball physics are hand-tuned, not realistic
- Input latency is ruthlessly minimized
- Visual feedback is immediate and clear
- Power-ups create meaningful decisions, not chaos
- Boards have compositional intent, not random layouts

## Creative Independence

This game contains:
- **Original** boards (no DX-Ball layouts)
- **Original** visual identity (retro-PC modern aesthetic)
- **Original** audio feedback and music
- The original's **rules** in Classic — behaviour and numbers read from the
  decompiled reconstruction, no code taken — and **original** remixed rules as
  addons

What it preserves from DX-Ball:
- Immediacy and responsiveness
- Satisfying collision physics
- Risk/reward power-up tension
- Rapid board progression
- Escalating challenge and chaos

## Success Criterion

> "This captures what I remember loving about DX-Ball, but it feels like a carefully made modern game rather than an old game running in an emulator."

## Development Attribution

🤖 Built with [Claude Code](https://claude.com/claude-code) using the ULTRA-GAUNTLET framework.

---

**Last Updated:** 2026-09-01  
**Current Stage:** Stage 0 — Environment Reconnaissance  
**Next Milestone:** Godot 4.x installation + Stage 1 research begins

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

**Stage 0 — Environment Reconnaissance** (IN PROGRESS)

See [SESSION_STATE.md](SESSION_STATE.md) for current progress and next actions.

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

## Getting Started (Once Godot is Installed)

```bash
# Clone/enter the repository
cd ~/Projects/dx-ball-godot

# Open project in Godot
godot -e

# Run tests (when available)
# (TBD)

# Build for macOS
# (TBD in Stage 12)
```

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

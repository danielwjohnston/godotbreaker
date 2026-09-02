# Stage 5: Campaign Structure - PLAN

## Objective

Build a progression system with multiple difficulty levels, themed boards, and campaign meta-progression.

## Architecture

### Campaign Levels (1-12)
Each level introduces new mechanics or increased difficulty:

**Difficulty Tiers:**
- Levels 1-3: EASY (basic, multi-hit, explosive)
- Levels 4-6: MEDIUM (faster bricks, tighter layouts)
- Levels 7-9: HARD (invulnerable bricks, complex patterns)
- Levels 10-12: EXTREME (all mechanics, brutal patterns)

### Board Factory
Generate boards programmatically based on difficulty:
- Brick type distribution
- Layout complexity
- Pacing/rhythm

### Campaign State Tracking
- Current level
- Attempts per level
- Best times
- Career high score

### Progression Mechanics
- Level completion → next level
- Game over → restart current level
- Stars/achievements for speed/no-deaths

## Implementation Phases

**Phase 1: Board Generator**
- Parameterized board creation
- Difficulty levels encoded in layout
- 12 distinct campaign boards

**Phase 2: Campaign Manager**
- Level tracking
- State persistence (campaign save)
- Progression unlocking

**Phase 3: UI Enhancements**
- Level select screen
- Campaign progress display
- Stats tracking

**Phase 4: Replayability**
- Leaderboards per level
- Challenge modes
- Speedrun timers

## Start: Board Generator Implementation

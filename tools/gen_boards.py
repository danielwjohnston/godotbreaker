#!/usr/bin/env python3
"""Compose the campaign board set into boards/campaign.txt.

Boards are built from named, intentional patterns rather than randomly, and the
brick palette ramps with level so mechanics are introduced before they are
combined. Reproducible: re-running produces byte-identical output.

Format (see BoardGenerator.load_boards):
    # <name>          -- board name, starts a new board
    <grid rows>       -- S standard, M multi-hit, E explosive, I invulnerable,
                         V invisible, R hardening, space or '.' empty
    blank line        -- ends the board

Legend deliberately matches the original's vocabulary of brick behaviours; no
original board layout is reproduced.
"""
import os

W = 12  # grid columns; 12 * 40px = 480px centred in a 640px playfield

def blank(rows):
    return [[" "] * W for _ in range(rows)]

def render(g):
    return ["".join(r).rstrip() or " " for r in g]

# ---------------------------------------------------------------- patterns

def p_solid(rows):
    return [[ "S" ]*W for _ in range(rows)]

def p_arch(rows):
    g = blank(rows)
    for y in range(rows):
        inset = max(0, rows - 1 - y)
        for x in range(inset, W - inset):
            g[y][x] = "S"
    return g

def p_inverted_arch(rows):
    return list(reversed(p_arch(rows)))

def p_checker(rows, off=0):
    g = blank(rows)
    for y in range(rows):
        for x in range(W):
            if (x + y + off) % 2 == 0:
                g[y][x] = "S"
    return g

def p_columns(rows, step=2):
    g = blank(rows)
    for y in range(rows):
        for x in range(0, W, step):
            g[y][x] = "S"
    return g

def p_diamond(rows):
    g = blank(rows)
    mid = rows // 2
    for y in range(rows):
        half = (mid - abs(y - mid)) + 1
        for x in range(W // 2 - half, W // 2 + half):
            if 0 <= x < W:
                g[y][x] = "S"
    return g

def p_fortress(rows):
    """Walled compound with a breach.

    A fully closed indestructible ring seals its interior: the ball can never
    reach the bricks inside and the board becomes unwinnable. The top wall is
    therefore opened, and the side walls are broken, so every interior brick is
    reachable from outside.
    """
    g = blank(rows)
    for y in range(rows):
        for x in range(W):
            edge = y in (0, rows - 1) or x in (0, W - 1)
            g[y][x] = "I" if edge else "S"
    # Breach the top wall in the middle.
    for x in range(W // 2 - 2, W // 2 + 2):
        g[0][x] = " "
    # And break both side walls so the interior is open from more than one line.
    mid = rows // 2
    g[mid][0] = " "
    g[mid][W - 1] = " "
    return g

def p_wings(rows):
    g = blank(rows)
    for y in range(rows):
        span = y + 2
        for x in range(0, min(span, W // 2)):
            g[y][x] = "S"
            g[y][W - 1 - x] = "S"
    return g

def p_tunnel(rows):
    g = blank(rows)
    for y in range(rows):
        for x in range(W):
            if not (W // 2 - 1 <= x <= W // 2):
                g[y][x] = "S"
    return g

def p_staircase(rows):
    g = blank(rows)
    for y in range(rows):
        for x in range(0, min(W, (y + 1) * 2)):
            g[y][x] = "S"
    return g

def p_cross(rows):
    g = blank(rows)
    mid = rows // 2
    for x in range(W):
        g[mid][x] = "S"
    for y in range(rows):
        g[y][W // 2 - 1] = "S"
        g[y][W // 2] = "S"
    return g

def p_zigzag(rows):
    g = blank(rows)
    for y in range(rows):
        start = (y * 3) % W
        for x in range(start, min(start + 6, W)):
            g[y][x] = "S"
    return g

def p_core(rows):
    g = blank(rows)
    mid_y, mid_x = rows // 2, W // 2
    for y in range(rows):
        for x in range(W):
            d = max(abs(y - mid_y), abs(x - mid_x) // 2)
            if d <= rows // 2:
                g[y][x] = "S"
    return g

def p_offset_wall(rows):
    g = blank(rows)
    for y in range(rows):
        for x in range(W):
            if not (y % 2 == 1 and x % 4 == 0):
                g[y][x] = "S"
    return g

def p_pillars(rows):
    g = blank(rows)
    for y in range(rows):
        for x in range(W):
            if x % 4 in (0, 1) or y == rows - 1:
                g[y][x] = "S"
    return g

PATTERNS = [
    ("Opening",      p_solid,         4),
    ("Archway",      p_arch,          5),
    ("Canopy",       p_inverted_arch, 5),
    ("Lattice",      p_checker,       5),
    ("Palisade",     p_columns,       5),
    ("Gemstone",     p_diamond,       6),
    ("Stronghold",   p_fortress,      5),
    ("Wingspan",     p_wings,         5),
    ("The Gap",      p_tunnel,        5),
    ("Ascent",       p_staircase,     6),
    ("Crossroads",   p_cross,         6),
    ("Switchback",   p_zigzag,        6),
    ("Reactor",      p_core,          6),
    ("Brickwork",    p_offset_wall,   5),
    ("Colonnade",    p_pillars,       6),
]

# --------------------------------------------------- difficulty progression

def apply_palette(g, level):
    """Substitute tougher brick types as levels advance.

    Mechanics are introduced one at a time: multi-hit from 6, explosive from 13,
    indestructible obstacles from 26, invisible bricks from 30, hardening bricks
    from 34, everything combined past 38. Invisible and hardening bricks only
    replace bricks still standard at that point, and hardening ones are sparse:
    once hit they are steel, and a cluster of them could wall bricks in.
    """
    rows = len(g)
    for y in range(rows):
        for x in range(W):
            if g[y][x] != "S":
                continue
            if level >= 6 and y == 0:
                g[y][x] = "M"
            if level >= 13 and (x + y) % 7 == 3:
                g[y][x] = "E"
            if level >= 26 and y == rows - 1 and x % 5 == 0:
                g[y][x] = "I"
            if level >= 38 and (x * y) % 11 == 4:
                g[y][x] = "M"
            if level >= 30 and g[y][x] == "S" and (x + 2 * y) % 9 == 5:
                g[y][x] = "V"
            if level >= 34 and g[y][x] == "S" and (3 * x + y) % 13 == 6:
                g[y][x] = "R"
    return g


def build(total=50):
    out = []
    for level in range(1, total + 1):
        name, fn, base_rows = PATTERNS[(level - 1) % len(PATTERNS)]
        # Grow the field as the campaign progresses, capped so the brick block
        # never reaches the paddle.
        rows = min(base_rows + (level - 1) // 10, 8)
        kwargs = {}
        g = fn(rows, **kwargs) if fn is not p_checker else fn(rows, off=level % 2)
        g = apply_palette(g, level)
        out.append(("%d. %s" % (level, name), render(g)))
    return out


if __name__ == "__main__":
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    path = os.path.join(root, "boards", "campaign.txt")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    boards = build()
    with open(path, "w") as f:
        f.write("# DX-Ball campaign board set\n")
        f.write("# Generated by tools/gen_boards.py -- edit that, or edit here directly.\n")
        f.write("# S standard  M multi-hit  E explosive  I indestructible\n")
        f.write("# V invisible  R hardening (turns indestructible when hit)  space empty\n\n")
        for name, rows in boards:
            f.write("# %s\n" % name)
            for r in rows:
                f.write(r + "\n")
            f.write("\n")
    counts = [sum(1 for r in rows for c in r if c in "SMEVR") for _, rows in boards]
    print("wrote %d boards -> %s" % (len(boards), path))
    print("destructible bricks: min %d  max %d  mean %.1f"
          % (min(counts), max(counts), sum(counts) / len(counts)))

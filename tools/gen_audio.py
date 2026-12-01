#!/usr/bin/env python3
"""Generate every sound effect in audio/ from code.

TONALITY: everything is pitched in G, an octave below where this started, and
built from sine/triangle rather than square/saw. The first pass was bright,
thin and MIDI-ish; this sits low and dark. Noise is low-passed hard and
envelopes release slowly, for a duller, more physical impact.

  G1  49.0   G2  98.0   Bb2 116.5   C3 130.8
  D3 146.8   F3 174.6   G3 196.0    Bb3 233.1

Originality note: DX-Ball's own .WAV files are copyrighted and are NOT used.
This synthesises all effects from primitives (sine/square/noise + envelopes)
with a fixed seed, so the audio is provably ours and reproducible:

    python3 tools/gen_audio.py && godot --headless --import

The EVENT SET is informed by observing which events the original gave distinct
sounds to (a behavioural fact); the waveforms are entirely our own.
"""
import math, os, random, struct, wave

SR = 22050
random.seed(20260902)
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "audio")


G1, G2, BB2, C3, D3, F3, G3, BB3, D4 = 49.0, 98.0, 116.5, 130.8, 146.8, 174.6, 196.0, 233.1, 293.7


def env(i, n, attack=0.01, release=0.6):
    a = max(1, int(n * attack))
    r = max(1, int(n * release))
    if i < a:
        return i / a
    if i > n - r:
        return max(0.0, (n - i) / r)
    return 1.0


def tone(freq0, freq1, dur, kind="sine", vol=0.5, attack=0.01, release=0.6):
    n = int(SR * dur)
    out = []
    phase = 0.0
    for i in range(n):
        f = freq0 + (freq1 - freq0) * (i / max(1, n - 1))
        phase += 2 * math.pi * f / SR
        if kind == "sine":
            s = math.sin(phase)
        elif kind == "square":
            s = 1.0 if math.sin(phase) >= 0 else -1.0
        elif kind == "saw":
            s = 2.0 * ((phase / (2 * math.pi)) % 1.0) - 1.0
        elif kind == "tri":
            frac = (phase / (2 * math.pi)) % 1.0
            s = 4.0 * abs(frac - 0.5) - 1.0
        else:  # noise
            s = random.uniform(-1.0, 1.0)
        out.append(s * vol * env(i, n, attack, release))
    return out


def noise(dur, vol=0.5, attack=0.005, release=0.9, lowpass=0.0):
    n = int(SR * dur)
    out, prev = [], 0.0
    for i in range(n):
        s = random.uniform(-1.0, 1.0)
        if lowpass > 0.0:
            s = prev + (s - prev) * (1.0 - lowpass)
            prev = s
        out.append(s * vol * env(i, n, attack, release))
    return out


def mix(*layers):
    n = max(len(l) for l in layers)
    out = [0.0] * n
    for l in layers:
        for i, s in enumerate(l):
            out[i] += s
    peak = max(1e-9, max(abs(s) for s in out))
    if peak > 0.95:
        out = [s * 0.95 / peak for s in out]
    return out


def seq(*layers):
    out = []
    for l in layers:
        out.extend(l)
    return out


def write(name, samples):
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "w") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(b"".join(
            struct.pack("<h", int(max(-1.0, min(1.0, s)) * 32767)) for s in samples))
    return path


SOUNDS = {
    # --- impacts: low, short, dull
    "paddle_hit":      lambda: mix(tone(G2, G2 * 1.18, 0.10, "tri", 0.42, 0.004, 0.85),
                                   tone(G1, G1, 0.10, "sine", 0.30, 0.004, 0.9)),
    "wall_hit":        lambda: mix(tone(G1 * 1.5, G1 * 1.34, 0.09, "tri", 0.30, 0.004, 0.9),
                                   noise(0.05, 0.05, 0.004, 0.95, 0.86)),
    "brick_hit":       lambda: mix(tone(C3, BB2, 0.08, "tri", 0.30, 0.003, 0.85),
                                   noise(0.05, 0.09, 0.003, 0.92, 0.80)),
    "brick_destroy":   lambda: mix(tone(G3, G2, 0.26, "tri", 0.34, 0.004, 0.8),
                                   tone(G2, G1, 0.26, "sine", 0.26, 0.004, 0.85),
                                   noise(0.20, 0.16, 0.003, 0.9, 0.74)),
    "explosion":       lambda: mix(noise(0.62, 0.46, 0.004, 0.96, 0.90),
                                   tone(G1, G1 * 0.62, 0.62, "sine", 0.52, 0.004, 0.95),
                                   tone(G2, G1, 0.34, "tri", 0.20, 0.004, 0.9)),
    # --- capsules: a soft G-minor rise; the catch resolves it
    "powerup_spawn":   lambda: seq(tone(G2, BB2, 0.09, "sine", 0.24, 0.03, 0.7),
                                   tone(BB2, D3, 0.10, "sine", 0.24, 0.03, 0.75)),
    "powerup_collect": lambda: seq(tone(G2, G2, 0.08, "tri", 0.28, 0.02, 0.5),
                                   tone(BB2, BB2, 0.08, "tri", 0.28, 0.02, 0.5),
                                   tone(D3, D3, 0.20, "tri", 0.30, 0.02, 0.8)),
    # --- loss: a slow fall to the sub
    "life_lost":       lambda: mix(tone(G2, G1, 0.85, "tri", 0.34, 0.02, 0.9),
                                   tone(G1, G1 * 0.75, 0.85, "sine", 0.24, 0.02, 0.95)),
    "board_complete":  lambda: seq(tone(G2, G2, 0.13, "tri", 0.28, 0.02, 0.5),
                                   tone(BB2, BB2, 0.13, "tri", 0.28, 0.02, 0.5),
                                   tone(D3, D3, 0.13, "tri", 0.28, 0.02, 0.5),
                                   tone(G3, G3, 0.42, "tri", 0.32, 0.02, 0.85)),
    "game_over":       lambda: seq(tone(D3, D3, 0.26, "tri", 0.30, 0.03, 0.5),
                                   tone(BB2, BB2, 0.26, "tri", 0.30, 0.03, 0.5),
                                   tone(G2, G1, 1.05, "tri", 0.34, 0.03, 0.92)),
    # --- weapons and hazards
    "gunfire":         lambda: mix(tone(D4, G2, 0.09, "tri", 0.24, 0.002, 0.9),
                                   noise(0.06, 0.08, 0.002, 0.94, 0.82)),
    "zap":             lambda: mix(tone(G1, G1, 0.40, "sine", 0.34, 0.004, 0.85),
                                   tone(G3, G2, 0.40, "tri", 0.20, 0.004, 0.9),
                                   noise(0.36, 0.14, 0.004, 0.9, 0.70)),
    "paddle_explode":  lambda: mix(noise(0.75, 0.44, 0.003, 0.97, 0.90),
                                   tone(G2, G1 * 0.62, 0.75, "sine", 0.50, 0.003, 0.96)),
    # --- the last-brick fuse: a looping electrical hum the game fades in.
    # Exactly one second, with whole cycles of every tone, so it loops without
    # a click; tones only (no noise), so the seeded RNG -- and with it every
    # other sound here -- is unchanged by its addition.
    "voltage":         lambda: mix(tone(49.0, 49.0, 1.0, "sine", 0.30, 0.0, 0.0),
                                   tone(98.0, 98.0, 1.0, "square", 0.07, 0.0, 0.0),
                                   tone(147.0, 147.0, 1.0, "tri", 0.12, 0.0, 0.0)),
}

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, fn in sorted(SOUNDS.items()):
        p = write(name, fn())
        print("  %-16s %6d bytes" % (name, os.path.getsize(p)))
    print("generated %d sounds into %s" % (len(SOUNDS), OUT))

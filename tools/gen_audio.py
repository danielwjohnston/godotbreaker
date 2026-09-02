#!/usr/bin/env python3
"""Generate every sound effect in audio/ from code.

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
    # --- existing event set
    "paddle_hit":      lambda: mix(tone(420, 620, 0.07, "square", 0.35, 0.005, 0.7)),
    "wall_hit":        lambda: mix(tone(260, 220, 0.05, "square", 0.25, 0.005, 0.8)),
    "brick_hit":       lambda: mix(tone(700, 520, 0.05, "square", 0.30, 0.004, 0.7),
                                   noise(0.04, 0.10, 0.004, 0.9, 0.5)),
    "brick_destroy":   lambda: mix(tone(880, 240, 0.16, "square", 0.32, 0.004, 0.6),
                                   noise(0.14, 0.22, 0.004, 0.85, 0.35)),
    "explosion":       lambda: mix(noise(0.42, 0.55, 0.004, 0.95, 0.72),
                                   tone(150, 45, 0.42, "sine", 0.42, 0.004, 0.9)),
    "powerup_spawn":   lambda: seq(tone(520, 660, 0.05, "sine", 0.22, 0.02, 0.5),
                                   tone(660, 880, 0.06, "sine", 0.22, 0.02, 0.6)),
    "powerup_collect": lambda: seq(tone(660, 660, 0.05, "square", 0.26, 0.01, 0.4),
                                   tone(880, 880, 0.05, "square", 0.26, 0.01, 0.4),
                                   tone(1320, 1320, 0.10, "square", 0.26, 0.01, 0.7)),
    "life_lost":       lambda: mix(tone(440, 90, 0.55, "saw", 0.34, 0.01, 0.8)),
    "board_complete":  lambda: seq(tone(523, 523, 0.10, "square", 0.26, 0.01, 0.4),
                                   tone(659, 659, 0.10, "square", 0.26, 0.01, 0.4),
                                   tone(784, 784, 0.10, "square", 0.26, 0.01, 0.4),
                                   tone(1047, 1047, 0.26, "square", 0.30, 0.01, 0.7)),
    "game_over":       lambda: seq(tone(392, 392, 0.18, "saw", 0.30, 0.02, 0.4),
                                   tone(330, 330, 0.18, "saw", 0.30, 0.02, 0.4),
                                   tone(262, 160, 0.60, "saw", 0.34, 0.02, 0.8)),
    # --- gaps found by comparing against the original's event vocabulary
    "gunfire":         lambda: mix(tone(1500, 420, 0.07, "square", 0.24, 0.002, 0.85),
                                   noise(0.05, 0.10, 0.002, 0.9, 0.3)),
    "zap":             lambda: mix(tone(120, 120, 0.28, "square", 0.20, 0.004, 0.6),
                                   tone(1900, 300, 0.28, "saw", 0.22, 0.004, 0.7),
                                   noise(0.26, 0.16, 0.004, 0.8, 0.15)),
    "paddle_explode":  lambda: mix(noise(0.50, 0.50, 0.003, 0.95, 0.65),
                                   tone(220, 40, 0.50, "saw", 0.40, 0.003, 0.9)),
}

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, fn in sorted(SOUNDS.items()):
        p = write(name, fn())
        print("  %-16s %6d bytes" % (name, os.path.getsize(p)))
    print("generated %d sounds into %s" % (len(SOUNDS), OUT))

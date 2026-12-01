#!/usr/bin/env python3
"""Compose the in-game music tracks into audio/music_*.ogg.

The original played its own MIDI tunes in game (F5 cycled them, F6 turned the
music off). Those tunes are copyrighted and are NOT used. These tracks are
composed here from code: chord progressions in G minor -- the key every sound
effect in audio/ is pitched in -- with melodies drawn from a seeded random
generator, so the output is ours and reproducible.

Each track is a seamless loop: every note's tail that runs past the end of the
loop is folded back onto its start.

Needs numpy and ffmpeg (with libvorbis):

    python3 tools/gen_music.py && godot --headless --import
"""
import os
import subprocess
import tempfile
import wave

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "audio")

# MIDI note numbers. G minor: G A Bb C D Eb F.
G_MINOR = [55, 57, 58, 60, 62, 63, 65]
# Triads (root, third, fifth) by scale degree name.
CHORDS = {
    "i":   [55, 58, 62],   # Gm
    "iv":  [60, 63, 67],   # Cm
    "v":   [62, 65, 69],   # Dm
    "V":   [62, 66, 69],   # D (harmonic minor's leading tone)
    "III": [58, 62, 65],   # Bb
    "VI":  [63, 67, 70],   # Eb
    "VII": [65, 69, 72],   # F
}


def hz(note):
    return 440.0 * 2.0 ** ((note - 69) / 12.0)


def envelope(n, attack, decay, sustain, release):
    """Attack/decay/sustain over the note, then a release tail (in seconds)."""
    a = max(1, int(attack * SR))
    d = max(1, int(decay * SR))
    r = max(1, int(release * SR))
    body = np.full(n, sustain, dtype=np.float64)
    body[:min(a, n)] = np.linspace(0.0, 1.0, a)[:min(a, n)]
    if n > a:
        k = min(d, n - a)
        body[a:a + k] = np.linspace(1.0, sustain, d)[:k]
    tail = np.linspace(body[-1] if n else 0.0, 0.0, r)
    return np.concatenate([body, tail])


def voice(note, dur, kind, vol, attack=0.005, decay=0.12, sustain=0.6, release=0.12):
    """One note, band-limited by building it from a few harmonics."""
    env = envelope(int(dur * SR), attack, decay, sustain, release)
    t = np.arange(env.size) / SR
    f = hz(note)
    if kind == "sine":
        wave_ = np.sin(2 * np.pi * f * t)
    elif kind == "tri":      # odd harmonics, alternating, 1/k^2
        wave_ = sum(((-1) ** ((k - 1) // 2)) * np.sin(2 * np.pi * f * k * t) / (k * k)
                    for k in (1, 3, 5, 7)) * (8 / np.pi ** 2)
    elif kind == "pulse":    # soft square: odd harmonics, 1/k, few of them
        wave_ = sum(np.sin(2 * np.pi * f * k * t) / k for k in (1, 3, 5)) * 0.8
    elif kind == "organ":
        wave_ = (np.sin(2 * np.pi * f * t) + 0.5 * np.sin(4 * np.pi * f * t)
                 + 0.25 * np.sin(6 * np.pi * f * t)) / 1.75
    else:
        raise ValueError(kind)
    return wave_ * env * vol


def kick(vol):
    n = int(0.28 * SR)
    t = np.arange(n) / SR
    freq = 45.0 + 75.0 * np.exp(-t * 30.0)
    phase = 2 * np.pi * np.cumsum(freq) / SR
    return np.sin(phase) * np.exp(-t * 9.0) * vol


def snare(vol, rng):
    n = int(0.20 * SR)
    t = np.arange(n) / SR
    noise = rng.standard_normal(n)
    smooth = np.convolve(noise, np.ones(6) / 6.0, mode="same")
    band = smooth - np.convolve(smooth, np.ones(40) / 40.0, mode="same")
    body = np.sin(2 * np.pi * 185.0 * t) * np.exp(-t * 22.0)
    return (band * 1.6 * np.exp(-t * 16.0) + body * 0.5) * vol


def hat(vol, rng):
    n = int(0.05 * SR)
    t = np.arange(n) / SR
    noise = rng.standard_normal(n)
    high = noise - np.convolve(noise, np.ones(4) / 4.0, mode="same")
    return high * np.exp(-t * 70.0) * vol


class Track:
    def __init__(self, bpm, bars):
        self.spb = 60.0 / bpm               # seconds per beat
        self.length = int(round(bars * 4 * self.spb * SR))
        self.buf = np.zeros(self.length + 4 * SR)

    def at(self, beat):
        return int(round(beat * self.spb * SR))

    def add(self, beat, samples):
        i = self.at(beat)
        self.buf[i:i + samples.size] += samples

    def note(self, beat, note, beats, kind, vol, **kw):
        self.add(beat, voice(note, beats * self.spb, kind, vol, **kw))

    def finish(self):
        """Fold the overhang onto the start so the loop is seamless, then
        normalise and soft-limit."""
        out = self.buf[:self.length].copy()
        over = self.buf[self.length:]
        out[:over.size] += over[:self.length]
        out = np.tanh(out * 1.2)
        peak = np.max(np.abs(out)) or 1.0
        return out / peak * 0.89


def melody_line(rng, progression, bars_per_chord, rhythm_bank, octave=12):
    """Melody notes from chord tones, with scale passing notes on weak beats."""
    line = []
    beat = 0.0
    prev = None
    for chord_name in progression:
        chord = CHORDS[chord_name]
        for _ in range(bars_per_chord):
            rhythm = rhythm_bank[rng.integers(len(rhythm_bank))]
            pos = 0.0
            for length in rhythm:
                strong = pos in (0.0, 2.0)
                if strong or rng.random() < 0.55:
                    pool = [n + octave for n in chord]
                else:
                    pool = [n + octave for n in G_MINOR]
                if prev is not None:
                    pool.sort(key=lambda n: abs(n - prev))
                    pick = pool[min(int(rng.integers(3)), len(pool) - 1)]
                else:
                    pick = pool[0]
                if rng.random() < 0.12 and not strong:
                    pick = None          # a rest keeps it breathing
                if pick is not None:
                    line.append((beat + pos, pick, length))
                    prev = pick
                pos += length
            beat += 4.0
    return line


def compose(seed, bpm, progression, bars_per_chord, style):
    rng = np.random.default_rng(seed)
    bars = len(progression) * bars_per_chord
    tr = Track(bpm, bars)

    for i, chord_name in enumerate(progression):
        chord = CHORDS[chord_name]
        for bar in range(bars_per_chord):
            b0 = (i * bars_per_chord + bar) * 4.0
            # Bass: root, an octave down.
            root = chord[0] - 24
            if style == "drive":
                for e in range(8):
                    n = root + (12 if e % 4 == 3 else 0)
                    tr.note(b0 + e * 0.5, n, 0.42, "tri", 0.42, decay=0.08, sustain=0.5)
            elif style == "swing":
                for pos, n in ((0.0, root), (1.5, root + 7), (2.0, root + 12), (3.0, root + 7)):
                    tr.note(b0 + pos, n, 0.9, "tri", 0.44, decay=0.15, sustain=0.45)
            else:  # "pulse"
                for e in range(4):
                    tr.note(b0 + e, root, 0.8, "tri", 0.46, decay=0.2, sustain=0.4)
            # Pad: the chord, soft, the whole bar.
            for n in chord:
                tr.note(b0, n, 3.9, "organ", 0.07, attack=0.25, decay=0.5, sustain=0.8,
                        release=0.4)
            # Arpeggio up and down the chord in sixteenths, quiet.
            arp = [chord[0], chord[1], chord[2], chord[1] + 12, chord[2], chord[1]]
            for s in range(16):
                if style == "pulse" and s % 2:
                    continue
                n = arp[s % len(arp)] + 12
                tr.note(b0 + s * 0.25, n, 0.2, "pulse", 0.05, decay=0.05, sustain=0.3,
                        release=0.05)
            # Drums.
            for beat in range(4):
                if beat in (0, 2) or (style == "drive" and beat in (1, 3)):
                    tr.add(b0 + beat, kick(0.55))
                if beat in (1, 3):
                    tr.add(b0 + beat, snare(0.32, rng))
                for half in (0.0, 0.5):
                    tr.add(b0 + beat + half, hat(0.12 if half else 0.18, rng))

    rhythms = {
        "drive": [[0.5, 0.5, 1.0, 0.5, 0.5, 1.0], [1.0, 0.5, 0.5, 1.0, 1.0],
                  [0.75, 0.75, 0.5, 1.0, 1.0]],
        "swing": [[1.5, 0.5, 1.0, 1.0], [1.0, 1.0, 1.5, 0.5], [0.5, 1.0, 0.5, 2.0]],
        "pulse": [[1.0, 1.0, 1.0, 1.0], [2.0, 1.0, 1.0], [1.0, 1.0, 2.0]],
    }[style]
    for beat, note, length in melody_line(rng, progression, bars_per_chord, rhythms):
        tr.note(beat, note, length * 0.92, "pulse" if style == "drive" else "tri", 0.16,
                attack=0.01, decay=0.1, sustain=0.65, release=0.08)
    return tr.finish()


TRACKS = [
    # name,          seed,  bpm, progression,                                  bars/chord, style
    ("music_1", 1996, 132, ["i", "VI", "III", "VII", "i", "iv", "VII", "V"], 2, "drive"),
    ("music_2", 1997, 116, ["i", "iv", "VII", "III", "VI", "iv", "V", "V"], 2, "swing"),
    ("music_3", 1998, 144, ["i", "VII", "VI", "VII", "i", "III", "iv", "V"], 2, "pulse"),
]


def write_ogg(name, samples):
    path = os.path.join(OUT, name + ".ogg")
    with tempfile.TemporaryDirectory() as tmp:
        wav_path = os.path.join(tmp, name + ".wav")
        with wave.open(wav_path, "w") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes((samples * 32767).astype("<i2").tobytes())
        subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", wav_path,
                        "-c:a", "libvorbis", "-q:a", "4", "-fflags", "+bitexact",
                        "-flags:a", "+bitexact", path], check=True)
    return path


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, seed, bpm, prog, bpc, style in TRACKS:
        samples = compose(seed, bpm, prog, bpc, style)
        p = write_ogg(name, samples)
        print("  %-8s %5.1f s  %7d bytes" % (name, samples.size / SR, os.path.getsize(p)))

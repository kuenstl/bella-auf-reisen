#!/usr/bin/env python3
"""Synthesise the sound effects, so there are no licences to track."""
import subprocess
from pathlib import Path
import numpy as np

OUT = Path(__file__).resolve().parent.parent / "assets/audio/sfx"
RATE = 44100


def tone(freq, length, decay=6.0, harmonics=(1, 0.35, 0.12)):
    t = np.arange(int(RATE * length)) / RATE
    wave = sum(a * np.sin(2 * np.pi * freq * (i + 1) * t) for i, a in enumerate(harmonics))
    return wave * np.exp(-decay * t) * np.minimum(1, t * 200)


def melody(notes, step, length):
    out = np.zeros(int(RATE * (step * len(notes) + length)))
    for i, f in enumerate(notes):
        n = tone(f, length)
        start = int(RATE * step * i)
        out[start:start + len(n)] += n
    return out


rng = np.random.default_rng(1)
click = lambda n: rng.normal(size=n) * np.exp(-np.linspace(0, 9, n))
shutter = np.concatenate([click(1800), np.zeros(2200), 0.7 * click(2600)])
SOUNDS = {
    "tap": tone(520, 0.12, 30),
    "shutter": shutter,
    "success": melody([523, 659, 784], 0.1, 0.6),
    "try_again": melody([392, 349], 0.16, 0.4),
    "stamp": np.concatenate([tone(95, 0.25, 18, (1, 0.6, 0.4)), tone(784, 0.5)]),
    "bell": tone(523.25, 1.8, 3.2, (1, 0.45, 0.12, 0.22, 0, 0.08)),
    "fanfare": melody([523, 523, 659, 784, 1047], 0.13, 0.9),
}
OUT.mkdir(parents=True, exist_ok=True)
for name, wave in SOUNDS.items():
    pcm = (wave / np.abs(wave).max() * 0.6 * 32767).astype("<i2").tobytes()
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(RATE), "-ac", "1", "-i", "-", str(OUT / f"{name}.ogg")], input=pcm, check=True)

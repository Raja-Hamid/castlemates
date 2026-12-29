"""Makes the sounds of the ceramic set and writes them to assets/sounds.

    python3 -m venv .venv && .venv/bin/pip install numpy
    .venv/bin/python tool/make_sounds.py

A struck object rings at a few pitches that are not in tune with each other
and die away at their own speed, the high ones first. Each sound is one or
more such strikes, plus the dull thump of the board under them.
"""
import pathlib
import wave

import numpy as np

RATE = 44100
OUT = pathlib.Path(__file__).parent.parent / "assets/sounds"
random = np.random.default_rng(8)


def strike(pitch, ring, length=0.4, bright=1.0, thump=0.6, thump_pitch=330):
    """A glazed piece of the given pitch in Hz, ringing for [ring] seconds."""
    t = np.arange(int(length * RATE)) / RATE
    sound = np.zeros_like(t)
    for ratio, level in [(1, 1), (1.58, 0.62), (2.41, 0.5), (3.37, 0.3), (4.62, 0.17)]:
        ratio *= 1 + random.uniform(-0.012, 0.012)
        level *= bright ** (ratio - 1)
        sound += level * np.sin(2 * np.pi * pitch * ratio * t) * np.exp(-t * ratio**0.8 / ring)
    # Glaze touching glaze: a rough contact of about two milliseconds.
    noise = np.convolve(random.normal(size=t.size), np.ones(5) / 5, "same")
    sound += 0.9 * bright * noise * np.exp(-t / 0.0016)
    # The board is heavy: low and short, falling in pitch, but not so low
    # that the speaker of a phone cannot play it.
    fall = thump_pitch * (t + 0.35 * 0.02 * (1 - np.exp(-t / 0.02)))
    sound += 1.1 * thump * np.sin(2 * np.pi * fall) * np.exp(-t / 0.018)
    return sound * np.minimum(1, t / 0.0007)


def mix(*parts, length):
    """Strikes as (seconds, loudness, sound)."""
    out = np.zeros(int(length * RATE))
    for at, level, sound in parts:
        start = int(at * RATE)
        sound = sound[: out.size - start]
        out[start : start + sound.size] += level * sound
    return out


def save(name, sound, peak):
    sound = np.tanh(1.3 * sound / np.abs(sound).max())
    sound *= peak / np.abs(sound).max()
    fade = int(0.02 * RATE)
    sound[-fade:] *= np.linspace(1, 0, fade)
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / f"{name}.wav"), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes((sound * 32767).astype("<i2").tobytes())


# A piece is set down: its base touches on one side, then all round.
for name, pitch, ring, thump in [
    ("land_light", 1750, 0.020, 0.55),
    ("land_medium", 1380, 0.024, 0.75),
    ("land_heavy", 1040, 0.030, 1.0),
]:
    save(
        name,
        mix(
            (0, 0.45, strike(pitch * 1.03, ring * 0.8, bright=0.7, thump=thump * 0.4)),
            (0.013, 1, strike(pitch, ring, bright=0.62, thump=thump)),
            length=0.26,
        ),
        0.5,
    )

# The captured piece is knocked away as the other one lands.
save(
    "capture",
    mix(
        (0, 1, strike(2350, 0.055, bright=0.85, thump=0.15)),
        (0.004, 0.6, strike(1610, 0.042, bright=0.8, thump=0.2)),
        (0.055, 0.8, strike(1240, 0.026, bright=0.62, thump=0.9)),
        length=0.42,
    ),
    0.62,
)

# Down beside the board, on the table: duller and quiet.
save("aside", strike(1500, 0.012, length=0.2, bright=0.45, thump=0.6, thump_pitch=290), 0.3)

# The king goes over: crown, body, then bounces that come ever faster.
hits, at, gap, level = [(0, 1, strike(1180, 0.075, 0.6, bright=0.8, thump=1.0))], 0, 0.125, 0.6
while gap > 0.018:
    at += gap
    pitch = 1180 * random.uniform(0.94, 1.32)
    hits.append((at, level, strike(pitch, 0.05, bright=0.75, thump=0.35)))
    gap *= 0.72
    level *= 0.74
save("topple", mix(*hits, length=1.0), 0.75)

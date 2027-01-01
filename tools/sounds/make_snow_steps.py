"""Makes the sound of steps in snow out of nothing but noise.

    pip install numpy
    python tools/sounds/make_snow_steps.py

Snow crunches because thousands of little crystals break one after another. So every
step here is many tiny clicks, close together while the heel lands and the toes push.
Writes assets/sounds/step_snow_1.ogg and so on.
"""

import subprocess
import wave
from pathlib import Path

import numpy as np

OUT = Path(__file__).parent.parent.parent / "assets" / "sounds"
RATE = 44100
STEPS = 4


def band(noise, low, high):
    """Keeps only the tones between two frequencies."""
    tones = np.fft.rfft(noise)
    pitch = np.fft.rfftfreq(len(noise), 1 / RATE)
    tones *= np.exp(-((np.log2(np.maximum(pitch, 1) / np.sqrt(low * high))) / np.log2(high / low)) ** 2 * 2)
    return np.fft.irfft(tones, len(noise))


def make_step(rng):
    length = int(RATE * 0.36)
    time = np.arange(length) / RATE
    # How hard the foot presses: first the heel, then the toes.
    heel, toes = rng.uniform(0.03, 0.05), rng.uniform(0.15, 0.19)
    press = np.exp(-((time - heel) / 0.03) ** 2) + 0.75 * np.exp(-((time - toes) / 0.05) ** 2)
    clicks = np.zeros(length)
    for start in rng.integers(0, length - 400, 900):
        if rng.random() < press[start]:
            size = rng.integers(40, 300)
            clicks[start:start + size] += rng.normal(size=size) * np.exp(-np.arange(size) / (size / 4)) * rng.uniform(0.2, 1.0)
    crunch = band(clicks, 1100, 5200)
    thud = band(rng.normal(size=length), 90, 260) * press
    sound = crunch / np.abs(crunch).max() + 0.35 * thud / np.abs(thud).max()
    sound *= np.minimum(1, (length - np.arange(length)) / 2000)
    return sound / np.abs(sound).max() * 0.6


rng = np.random.default_rng(7)
for number in range(1, STEPS + 1):
    raw = OUT / f"step_snow_{number}.wav"
    with wave.open(str(raw), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes((make_step(rng) * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", raw, "-c:a", "libvorbis", "-q:a", "4", raw.with_suffix(".ogg")], check=True)
    raw.unlink()

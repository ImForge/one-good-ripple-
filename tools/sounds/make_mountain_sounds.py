"""Makes the sounds of the mountain out of numbers, without recordings.

    python3 tools/sounds/make_mountain_sounds.py

Needs numpy and ffmpeg.
"""
import pathlib
import subprocess
import wave

import numpy as np

RATE = 44100
OUT = pathlib.Path(__file__).parents[2] / "assets" / "sounds"
dice = np.random.default_rng(5)


def noise(seconds, low, high):
    """Hiss that only contains pitches between low and high. It loops without a click."""
    count = int(seconds * RATE)
    waves = np.fft.rfft(dice.standard_normal(count))
    pitch = np.fft.rfftfreq(count, 1 / RATE)
    waves *= np.exp(-((np.log(np.maximum(pitch, 1)) - np.log(np.sqrt(low * high))) / np.log(high / low)) ** 2 * 2)
    sound = np.fft.irfft(waves, count)
    return sound / np.abs(sound).max()


def save(name, sound, peak=0.8):
    sound = sound / np.abs(sound).max() * peak
    path = OUT / (name + ".wav")
    with wave.open(str(path), "wb") as file:
        file.setnchannels(1)
        file.setsampwidth(2)
        file.setframerate(RATE)
        file.writeframes((sound * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", path, "-c:a", "libvorbis", "-q:a", "4", path.with_suffix(".ogg")], check=True)
    path.unlink()


def chuff():
    """Four puffs of steam, the first one louder. One turn of the big wheels."""
    seconds = 1.6
    time = np.arange(int(seconds * RATE)) / RATE
    loud = np.zeros_like(time)
    for i in range(4):
        since = (time - i * seconds / 4) % seconds
        loud += np.minimum(since / 0.02, 1) * np.exp(-since * 11) * (1.0 if i == 0 else 0.72)
    return noise(seconds, 150, 2600) * loud + noise(seconds, 40, 140) * loud * 0.8 + noise(seconds, 2000, 7000) * 0.04


def whistle():
    time = np.arange(int(2.4 * RATE)) / RATE
    loud = np.minimum(time / 0.12, 1) * np.clip((2.4 - time) / 0.7, 0, 1)
    bend = 1 - 0.05 * np.exp(-time * 9) - 0.04 * np.clip(time - 1.7, 0, 1)
    turn = 2 * np.pi * np.cumsum(bend) / RATE
    tone = sum(np.sin(turn * pitch) + 0.3 * np.sin(turn * pitch * 2) for pitch in (466, 554, 698))
    return (tone / 4 + noise(2.4, 900, 5000) * 0.25) * loud


def groan():
    """Old iron that bends, with a deep rumble under it."""
    seconds = 6.0
    time = np.arange(int(seconds * RATE)) / RATE
    sound = noise(seconds, 25, 110) * np.minimum(time / 0.5, 1) * np.exp(-np.maximum(time - 3.5, 0)) * 0.9
    for start, pitch, slide, strength in ((0.0, 92, 26, 0.7), (0.7, 138, -34, 0.6), (1.6, 71, 18, 0.8), (2.5, 205, -70, 0.35), (3.1, 110, -30, 0.6)):
        since = np.maximum(time - start, 0)
        bend = pitch + slide * np.sin(since * 1.7) + 3 * np.sin(since * 23)
        turn = 2 * np.pi * np.cumsum(bend) / RATE
        # Many overtones that are a bit out of tune sound like metal.
        metal = sum(np.sin(turn * over) / (1 + k) for k, over in enumerate((1, 2.01, 2.97, 4.21, 5.43, 6.8)))
        sound += metal * strength * 0.3 * np.minimum(since / 0.15, 1) * np.exp(-since * 1.1) * (time > start)
    return sound * np.clip((seconds - time) / 0.8, 0, 1)


if __name__ == "__main__":
    save("train_chuff", chuff(), 0.7)
    save("train_whistle", whistle(), 0.6)
    save("bridge_groan", groan(), 0.9)

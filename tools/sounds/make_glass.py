"""Makes the sound of breaking glass out of numbers, without recordings.

    python3 tools/sounds/make_glass.py

Glass rings at many high pitches at once. A window that breaks is one sharp crack, and
then dozens of small pieces that each ring for a moment when they land.
Needs numpy and ffmpeg.
"""
import numpy as np

from make_mountain_sounds import RATE, dice, noise, save


def shatter(seconds, pieces):
    count = int(seconds * RATE)
    time = np.arange(count) / RATE
    sound = noise(seconds, 1500, 12000) * np.exp(-time * 26) * 1.2
    for _ in range(pieces):
        start = int(min(dice.exponential(0.22), seconds - 0.1) * RATE)
        ring = time[: count - start]
        loud = dice.uniform(0.08, 0.4) * np.exp(-ring * dice.uniform(18, 60))
        for _ in range(3):
            sound[start:] += np.sin(2 * np.pi * dice.uniform(2200, 9500) * ring) * loud / 3
    return sound * np.minimum((seconds - time) / 0.1, 1)


if __name__ == "__main__":
    save("glass_1", shatter(1.3, 46))
    save("glass_2", shatter(1.1, 34))

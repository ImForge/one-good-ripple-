"""Makes the sounds of the lifts out of plain sine waves and noise.

    python tools/sounds/make_lift_sounds.py

Needs ffmpeg. Writes lift_ding_1.ogg, lift_door_1.ogg and lift_hum.ogg.
"""

import array
import math
import random
import subprocess
from pathlib import Path

OUT = Path(__file__).parent.parent.parent / "assets" / "sounds"
RATE = 44100


def save(name, samples, peak):
    loudest = max(abs(s) for s in samples)
    data = array.array("h", (int(s / loudest * peak * 32767) for s in samples)).tobytes()
    subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-f", "s16le", "-ar", str(RATE), "-ac", "1",
                    "-i", "-", "-c:a", "libvorbis", "-q:a", "4", str(OUT / f"{name}.ogg")], input=data, check=True)


def ding():
    """Two soft bells, the second one lower."""
    out = []
    for i in range(int(RATE * 1.5)):
        t = i / RATE
        value = 0.0
        for start, pitch in ((0.0, 988.0), (0.28, 784.0)):
            age = t - start
            if age > 0:
                attack = min(age / 0.004, 1.0)
                value += attack * sum(loud * math.exp(-age * fade) * math.sin(2 * math.pi * pitch * part * age)
                                      for part, loud, fade in ((1, 1.0, 4.0), (2.01, 0.35, 7.0), (3.9, 0.12, 14.0)))
        out.append(value * min((1.5 - t) / 0.1, 1.0))
    return out


def door():
    """A rolling rumble that swells and ends with a small bump."""
    rng = random.Random(3)
    out, slow, slower = [], 0.0, 0.0
    length = 0.95
    for i in range(int(RATE * length)):
        t = i / RATE
        slow += 0.10 * (rng.uniform(-1, 1) - slow)
        slower += 0.02 * (slow - slower)
        swell = math.sin(math.pi * min(t / 0.85, 1.0)) ** 0.6 if t < 0.85 else 0.0
        bump = math.exp(-(t - 0.82) * 40) * math.sin(2 * math.pi * 85 * (t - 0.82)) * 0.35 if t > 0.82 else 0.0
        out.append((slow - slower) * swell + bump)
    return out


def hum():
    """A motor. Every wave fits a whole number of times into 2 seconds, so it loops."""
    parts = ((55, 1.0), (110, 0.55), (165, 0.22), (220, 0.14), (331, 0.05))
    return [sum(loud * math.sin(2 * math.pi * pitch * i / RATE + pitch) for pitch, loud in parts)
            * (1 + 0.12 * math.sin(2 * math.pi * 3 * i / RATE)) for i in range(RATE * 2)]


save("lift_ding_1", ding(), 0.7)
save("lift_door_1", door(), 0.7)
save("lift_hum", hum(), 0.5)

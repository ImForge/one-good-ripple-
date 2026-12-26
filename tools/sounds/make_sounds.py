"""Makes sounds out of pure math: noise, sine waves and envelopes.

    pip install numpy imageio-ffmpeg
    python3 tools/sounds/make_sounds.py

Everything here is our own, so there is no license to worry about.
"""
import subprocess
from pathlib import Path

import imageio_ffmpeg
import numpy as np

RATE = 44100
OUT = Path(__file__).parent.parent.parent / "assets" / "sounds"
rng = np.random.default_rng(4)


def clock(seconds):
    return np.arange(int(RATE * seconds)) / RATE


def noise(seconds, low, high, slope=0.0):
    """Hiss between two pitches. A slope below 0 makes the low part stronger."""
    count = int(RATE * seconds)
    spectrum = np.fft.rfft(rng.standard_normal(count))
    pitch = np.fft.rfftfreq(count, 1 / RATE)
    shape = 1 / (1 + (low / np.maximum(pitch, 1)) ** 6) / (1 + (pitch / high) ** 6)
    sound = np.fft.irfft(spectrum * shape * np.maximum(pitch, 20) ** slope, count)
    return sound / np.abs(sound).max()


def tone(seconds, start, end=None, fall=8.0):
    t = clock(seconds)
    pitch = start if end is None else end + (start - end) * np.exp(-t * fall)
    return np.sin(2 * np.pi * np.cumsum(np.broadcast_to(pitch, t.shape)) / RATE)


def fade(sound, attack, decay):
    t = np.arange(len(sound)) / RATE
    return sound * np.minimum(t / attack, 1) * np.exp(-t / decay)


def mix(seconds, *parts):
    """Adds up (when, how loud, sound)."""
    total = np.zeros(int(RATE * seconds))
    for start, volume, sound in parts:
        at = int(start * RATE)
        sound = sound[: len(total) - at]
        total[at : at + len(sound)] += sound * volume
    return total


def loop(sound, seconds=1.0):
    """The end melts into the start, so it can go on forever."""
    size = int(seconds * RATE)
    ramp = np.sin(np.linspace(0, np.pi / 2, size))
    head = sound[:size] * ramp + sound[-size:] * ramp[::-1]
    return np.concatenate([head, sound[size:-size]])


def save(name, sound, peak=0.8):
    sound = np.tanh(sound / np.abs(sound).max() * 1.2)
    data = (sound / np.abs(sound).max() * peak * 32767).astype("<i2").tobytes()
    subprocess.run([imageio_ffmpeg.get_ffmpeg_exe(), "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(RATE), "-ac", "1",
                    "-i", "-", "-c:a", "libvorbis", "-q:a", "4", str(OUT / f"{name}.ogg")], input=data, check=True)
    print(name)


for i, pitch in enumerate([95, 80, 110], 1):  # A thud, a smack and a bit of jacket.
    save(f"punch_{i}", mix(0.35, (0, 1.0, fade(tone(0.3, pitch * 2.2, pitch * 0.6, 30), 0.002, 0.06)),
                           (0, 0.7, fade(noise(0.2, 300, 2600, -0.4), 0.001, 0.022)), (0.012, 0.25, fade(noise(0.2, 1500, 6000), 0.004, 0.04))))
for i, length in enumerate([0.24, 0.30], 1):
    t = clock(length)
    save(f"whoosh_{i}", noise(length, 350, 1900 + 500 * i, -0.3) * np.sin(np.pi * t / length) ** 3, 0.6)
for i in range(1, 3):  # A ball through a net.
    save(f"swish_{i}", mix(0.45, (0, 1, fade(noise(0.4, 1800, 7500, -0.2), 0.05, 0.09)), (0.07, 0.5, fade(noise(0.3, 700, 3000), 0.03, 0.06))), 0.55)
save("rim_1", mix(0.9, *[(0, v, fade(tone(0.9, f), 0.001, d)) for f, v, d in [(318, 1, 0.22), (742, 0.6, 0.16), (1290, 0.4, 0.09), (2110, 0.3, 0.05)]],
                  (0, 0.5, fade(noise(0.1, 200, 1200), 0.001, 0.02))), 0.6)
save("cash_1", mix(1.2, (0, 0.6, fade(noise(0.1, 800, 5000), 0.001, 0.015)), (0.06, 0.6, fade(noise(0.1, 500, 4000), 0.001, 0.02)),
                   *[(0.13, v, fade(tone(1.0, f), 0.001, d)) for f, v, d in [(2093, 0.8, 0.30), (4186, 0.35, 0.18), (3136, 0.5, 0.25), (6272, 0.15, 0.1)]],
                   (0.20, 0.5, fade(noise(0.4, 150, 1500, -0.5), 0.05, 0.08))), 0.6)
save("beep_1", mix(0.14, (0, 1, tone(0.09, 2050) * np.hanning(int(RATE * 0.09)) ** 0.2)), 0.35)
save("click_1", mix(0.06, (0, 1, fade(noise(0.05, 1500, 7000), 0.0005, 0.004)), (0.004, 0.6, fade(tone(0.05, 900), 0.001, 0.006))), 0.4)
save("coins_1", mix(0.7, *[(rng.uniform(0, 0.35), rng.uniform(0.3, 1), fade(tone(0.3, rng.uniform(3800, 7200)), 0.001, 0.05)) for _ in range(9)]), 0.45)
save("bite_1", mix(0.7, *[(0.02 + k * 0.17 + rng.uniform(0, 0.03), 0.9 - k * 0.15, fade(noise(0.12, 500, 5200, -0.3), 0.004, 0.028)) for k in range(4)]), 0.5)
save("gulp_1", mix(0.8, *[(0.03 + k * 0.33, 1, fade(tone(0.16, 210, 480 + 60 * k, 14) * 0.8, 0.02, 0.045)) for k in range(2)]), 0.5)
save("shelf_1", mix(0.4, (0, 1, fade(noise(0.25, 180, 1400, -0.4), 0.004, 0.035)), (0.12, 0.6, fade(noise(0.25, 250, 2600, -0.3), 0.004, 0.03))), 0.45)

save("fuel", loop(mix(5.0, (0, 0.5, tone(5.0, 98) + 0.5 * tone(5.0, 196) + 0.25 * tone(5.0, 294)),
                      (0, 0.8, noise(5.0, 250, 2200, -0.5) * (1 + 0.25 * np.sin(2 * np.pi * 7 * clock(5.0)))))), 0.45)
drops = np.zeros(RATE * 11)
for _ in range(5200):
    at = rng.integers(0, len(drops) - 900)
    drops[at : at + 700] += fade(tone(700 / RATE, rng.uniform(1400, 5200), rng.uniform(900, 1800), 60), 0.0006, rng.uniform(0.0015, 0.005)) * rng.uniform(0.05, 1) ** 2.5
save("rain", loop(noise(11.0, 700, 9500, -0.35) * 0.55 + drops * 0.9, 1.5), 0.5)
save("wind", loop(noise(12.0, 90, 700, -0.8) * (0.55 + 0.45 * np.sin(2 * np.pi * clock(12.0) / 6.0 + 1) ** 2), 2.0), 0.5)
for i in range(1, 3):
    size = 7.0
    t = clock(size)
    rumble = noise(size, 28, 190, -0.9) * np.exp(-t / 2.1) * (0.6 + 0.4 * np.abs(np.interp(t, np.linspace(0, size, 30), rng.uniform(-1, 1, 30))))
    crack = mix(size, (0.02, 1, fade(noise(1.0, 200, 4500, -0.5), 0.004, 0.13)), (0.18, 0.6, fade(noise(1.0, 120, 2500, -0.5), 0.01, 0.2)))
    save(f"thunder_{i}", rumble * 1.4 + crack * (0.35 if i == 1 else 0.12), 0.85)
save("shop_radio", loop(sum(
    mix(16.0, *[(bar * 2.0 + beat, 0.5, fade(tone(1.4, f) + 0.35 * tone(1.4, 2 * f) * 0.6, 0.01, 0.45))
                for bar, chord in enumerate([(220, 277, 330), (196, 247, 294), (175, 220, 262), (196, 247, 330)] * 2)
                for f in chord for beat in (0.0, 0.75, 1.5)],
        *[(bar * 2.0 + beat, 0.9, fade(tone(0.6, f), 0.008, 0.2)) for bar, f in enumerate([110, 98, 87, 98] * 2) for beat in (0.0, 1.0, 1.5)],
        *[(k * 0.5 + 0.25, 0.12, fade(noise(0.08, 5000, 11000), 0.001, 0.02)) for k in range(32)],
        *[(k * 0.5, 0.5, fade(tone(0.5, f), 0.01, 0.16)) for k, f in enumerate([440, 0, 554, 659, 0, 554, 494, 0, 440, 0, 392, 494, 0, 392, 330, 0,
                                                                                 349, 0, 440, 523, 0, 440, 392, 0, 494, 0, 587, 494, 0, 440, 392, 0]) if f])
    for _ in range(1)), 0.02), 0.4)

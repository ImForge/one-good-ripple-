"""Makes the street guitarist's two songs and the pop of a soap bubble, from nothing.

    pip install numpy
    python tools/sounds/make_guitar.py

A plucked string is easier to copy than it sounds. Start with a short burst of noise, one
wave long, and play it over and over, each time a little smoother than before. The noise
turns into a clear tone that fades away. This is the Karplus-Strong method, from 1983.

Writes assets/sounds/guitar_slow.ogg, guitar_fast.ogg, pop_1.ogg and pop_2.ogg
"""

import subprocess
from pathlib import Path

import numpy as np

OUT = Path(__file__).parent.parent.parent / "assets" / "sounds"
RATE = 44100
rng = np.random.default_rng(7)

# The six strings, from low to high, as MIDI note numbers. None is not played.
CHORDS = {
    "C": [None, 48, 52, 55, 60, 64], "G": [43, 47, 50, 55, 59, 67], "Am": [None, 45, 52, 57, 60, 64],
    "F": [41, 48, 53, 57, 60, 65], "Em": [40, 47, 52, 55, 59, 64], "D": [None, 45, 50, 57, 62, 66],
}


def pluck(note, seconds, bright=0.5):
    """One string. "bright" is how close to the bridge the finger is."""
    length = RATE / (440 * 2 ** ((note - 69) / 12))
    period = int(length)
    wave = rng.uniform(-1, 1, period)
    for _ in range(int(6 - 5 * bright)):  # A soft finger makes a round tone.
        wave = (wave + np.roll(wave, 1)) / 2
    wave -= wave.mean()
    total = int(seconds * RATE)
    out = np.empty(total + period)
    at = 0
    keep = 0.9985 - 0.0000035 * (note - 40) * period / 4
    while at < total:
        out[at:at + period] = wave
        wave = (wave * 0.5 + np.roll(wave, 1) * 0.5) * keep
        at += period
    out = out[:total]
    # A whole number of samples is slightly out of tune, so stretch it to fit. Smoothing
    # makes every round half a sample longer as well.
    speed = (period + 0.5) / length
    out = np.interp(np.arange(total) * speed, np.arange(total), out)
    fade = min(total, 2000)
    out[-fade:] *= np.linspace(1, 0, fade)
    return out / (np.abs(out).max() + 1e-9)


def add(song, at, sound, volume):
    """Notes that ring past the end go on at the start, so the loop has no seam."""
    spots = (int(at * RATE) + np.arange(len(sound))) % len(song)
    np.add.at(song, spots, sound * volume)


def body(song):
    """The wooden box: it carries low tones, and the sound bounces around in it."""
    spectrum = np.fft.rfft(song)
    f = np.fft.rfftfreq(len(song), 1 / RATE)
    shape = 1 + 1.1 * np.exp(-((f - 110) / 45) ** 2) + 0.8 * np.exp(-((f - 215) / 60) ** 2)
    shape *= 1 / (1 + (f / 5200) ** 2) * (f > 60)
    out = np.fft.irfft(spectrum * shape, len(song))
    for delay, volume in [(0.013, 0.22), (0.029, 0.15), (0.047, 0.10), (0.071, 0.06)]:
        out += np.roll(out, int(delay * RATE)) * volume
    return out


def slow():
    """Single strings, one after the other, with a small tune on top."""
    beat = 60 / 84
    bars = ["C", "G", "Am", "F", "C", "G", "F", "G", "Am", "Em", "F", "C"]
    tune = [(0, 72), (2, 71), (4, 71), (6, 74), (8, 72), (10, 69), (11, 67), (12, 69), (14, 72), (16, 76), (18, 74),
            (20, 74), (22, 71), (24, 72), (26, 69), (28, 71), (32, 72), (34, 76), (36, 79), (38, 76), (40, 77), (42, 72), (44, 72)]
    song = np.zeros(int(len(bars) * 4 * beat * RATE))
    for bar, name in enumerate(bars):
        strings = CHORDS[name]
        bass = next(n for n in strings if n is not None)
        for step, string in enumerate([None, 3, 4, 5, 4, 3, 4, 3]):
            note = bass if string is None else strings[string]
            late = rng.normal(0, 0.006)
            add(song, max(bar * 4 * beat + step * beat / 2 + late, 0), pluck(note, 2.4, 0.3), 0.55 if string is None else 0.34)
    for at, note in tune:
        add(song, at * beat, pluck(note, 2.0, 0.6), 0.50)
    return body(song)


def fast():
    """Whole chords, down and up, the way people clap along to."""
    beat = 60 / 126
    bars = ["G", "D", "Em", "C"] * 4 + ["C", "D", "G", "G"]
    strum = [(0, 1, 0.9), (1, 1, 0.6), (1.5, -1, 0.45), (2.5, -1, 0.5), (3, 1, 0.7), (3.5, -1, 0.45)]
    song = np.zeros(int(len(bars) * 4 * beat * RATE))
    for bar, name in enumerate(bars):
        for at, way, volume in strum:
            strings = [n for n in CHORDS[name] if n is not None]
            strings = strings if way > 0 else strings[:2:-1]
            for i, note in enumerate(strings):
                add(song, (bar * 4 + at) * beat + i * 0.011, pluck(note, 0.9, 0.75), volume * 0.30)
    return body(song)


def pop(pitch):
    t = np.arange(int(0.07 * RATE)) / RATE
    return np.sin(2 * np.pi * (pitch * t + 5200 * t ** 2)) * np.exp(-t * 75) + rng.normal(0, 0.25, len(t)) * np.exp(-t * 400)


def save(name, sound, peak):
    data = (sound / np.abs(sound).max() * peak * 32767).astype("<i2").tobytes()
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(RATE), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "4", str(OUT / f"{name}.ogg")], input=data, check=True)


if __name__ == "__main__":
    save("guitar_slow", slow(), 0.8)
    save("guitar_fast", fast(), 0.8)
    save("pop_1", pop(520), 0.7)
    save("pop_2", pop(680), 0.7)

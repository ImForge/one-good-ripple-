"""Writes and plays the music of the trailer: 66 seconds at 120 beats a minute.

One beat is half a second and one bar is two seconds, so edit.py can cut exactly on the music.
    0 to 12 s   piano and strings
    12 to 36 s  the beat
    36 to 56 s  the big part, with brass and large drums
    56 to 66 s  the piano alone, and one long note

Needs: apt install fluidsynth fluid-soundfont-gm, pip install mido numpy scipy
Run:   python3 tools/trailer/make_music.py /tmp/music.wav
"""
import os
import subprocess
import sys
import tempfile
import warnings

import mido
import numpy as np
from scipy.io import wavfile
from scipy.signal import butter, sosfilt

warnings.simplefilter("ignore", wavfile.WavFileWarning)

RATE = 48000
FONT = "/usr/share/sounds/sf2/FluidR3_GM.sf2"
LENGTH = 66.0
rng = np.random.default_rng(4)

# Four chords, one per bar: D, A with C# in the bass, B minor, G.
CHORDS = [(38, [62, 66, 69]), (37, [61, 64, 69]), (35, [62, 66, 71]), (31, [62, 67, 71])]
# The tune, two bars at a time: [beat, note, beats it lasts]. It goes up like a ripple and comes back.
TUNE = [
    [(0, 78, 1), (1, 76, .5), (1.5, 74, 1.5), (3, 69, 1), (4, 76, 1), (5, 74, .5), (5.5, 73, 1.5), (7, 69, 1)],
    [(0, 78, 1), (1, 81, .5), (1.5, 83, 1.5), (3, 81, 1), (4, 79, 1), (5, 78, .5), (5.5, 74, 2.5)],
]


class Part:
    """One instrument, played into its own sound so that it can be mixed."""

    def __init__(self, program, drums=False):
        self.program, self.drums, self.notes = program, drums, []

    def note(self, beat, pitch, beats, loud):
        early = 0 if self.drums else rng.normal(0, 0.006)
        self.notes.append((max(0, beat + early), pitch, beats, int(np.clip(loud + rng.normal(0, 3), 1, 127))))

    def play(self):
        channel = 9 if self.drums else 0
        events = []
        for beat, pitch, beats, loud in self.notes:
            events.append((beat, 1, pitch, loud))
            events.append((beat + beats * 0.97, 0, pitch, 0))
        events.sort(key=lambda event: (event[0], event[1]))
        track = mido.MidiTrack([mido.MetaMessage("set_tempo", tempo=500000)])
        if not self.drums:
            track.append(mido.Message("program_change", program=self.program, channel=channel))
        now = 0
        for beat, is_on, pitch, loud in events:
            tick = int(beat * 480)
            track.append(mido.Message("note_on" if is_on else "note_off", note=pitch, velocity=loud, time=tick - now, channel=channel))
            now = tick
        song = mido.MidiFile(ticks_per_beat=480)
        song.tracks.append(track)
        with tempfile.TemporaryDirectory() as folder:
            song.save(folder + "/a.mid")
            subprocess.run(["fluidsynth", "-ni", "-g", "0.7", "-r", str(RATE), "-R", "0", "-C", "0", "-O", "float", "-T", "wav",
                            "-F", folder + "/a.wav", FONT, folder + "/a.mid"], check=True, capture_output=True)
            sound = wavfile.read(folder + "/a.wav")[1].astype(np.float64)
        whole = np.zeros((int(LENGTH * RATE), 2))
        count = min(len(whole), len(sound))
        whole[:count] = sound[:count]
        return whole


def only(sound, kind, hertz):
    return sosfilt(butter(2, hertz, kind, fs=RATE, output="sos"), sound, axis=0)


def room(sound, seconds, amount):
    """A hall: the sound folded with noise that dies away."""
    length = int(seconds * RATE * 1.5)
    tail = rng.normal(0, 1, (length, 2)) * np.exp(-np.arange(length) / RATE * 6.9 / seconds)[:, None]
    tail = only(only(tail, "lowpass", 5200), "highpass", 220)
    tail /= np.sqrt((tail ** 2).sum(axis=0))
    size = 1 << (len(sound) + length).bit_length()
    wet = np.fft.irfft(np.fft.rfft(sound, size, axis=0) * np.fft.rfft(tail, size, axis=0), size, axis=0)[:len(sound)]
    return sound + wet * amount


def sweep(start, seconds, rising=True):
    """Noise that rises into a beat, or a boom that follows one."""
    sound = np.zeros((int(LENGTH * RATE), 2))
    count = int(seconds * RATE)
    at = np.arange(count) / RATE
    if rising:
        noise = only(rng.normal(0, 1, (count, 2)), "highpass", 1500) * ((at / seconds) ** 3)[:, None] * 0.16
    else:
        fall = np.sin(2 * np.pi * np.cumsum(32 + 60 * np.exp(-at * 7)) / RATE) * np.exp(-at * 2.2)
        noise = np.stack([fall, fall], axis=1) * 0.55
        noise += only(rng.normal(0, 1, (count, 2)), "highpass", 3000) * np.exp(-at * 3.5)[:, None] * 0.10
    first = int(start * RATE)
    count = min(count, len(sound) - first)
    sound[first:first + count] = noise[:count]
    return sound


piano, strings, low = Part(0), Part(48), Part(43)
bass, guitar, lead, bells = Part(38), Part(28), Part(80), Part(9)
brass, horn, choir, big = Part(61), Part(60), Part(52), Part(47)
drums, heavy = Part(0, True), Part(0, True)

# ---------- 0 to 12 s ----------
for bar in range(6):
    root, chord = CHORDS[bar % 4]
    beat = bar * 4
    piano.note(beat, root + 12, 4, 52)
    for i, pitch in enumerate([0, 1, 2, 1, 0, 1, 2, 1]):
        piano.note(beat + i * 0.5, chord[pitch], 0.9, 46 + (4 if i % 4 == 0 else 0) + bar)
    if bar % 2 == 0:
        for at, pitch, beats in TUNE[(bar // 2) % 2]:
            piano.note(beat + at, pitch, beats, 66 + bar * 2)
    if bar >= 2:
        for pitch in chord:
            strings.note(beat, pitch, 4, 30 + bar * 8)
        low.note(beat, root, 4, 30 + bar * 7)
for i in range(8): # Into the beat.
    drums.note(22 + i * 0.25, 38, 0.2, 30 + i * 11)

# ---------- 12 to 36 s ----------
for bar in range(6, 18):
    root, chord = CHORDS[(bar - 6) % 4]
    beat = bar * 4
    part = (bar - 6) // 4
    for at in (0, 1.5, 2.5) if bar % 2 == 0 else (0, 1.5, 2.25, 3.5):
        drums.note(beat + at, 36, 0.3, 118)
    for at in (1, 3):
        drums.note(beat + at, 38, 0.3, 108)
        drums.note(beat + at, 39, 0.3, 96)
    for i in range(16):
        if i % 2 == 0 or i in (7, 15):
            drums.note(beat + i * 0.25, 46 if i == 14 else 42, 0.15, 84 if i % 4 == 0 else 60)
    if bar % 4 == 3:
        for i, pitch in enumerate([50, 50, 48, 45]):
            drums.note(beat + 3 + i * 0.25, pitch, 0.2, 100)
    if bar % 4 == 2:
        drums.note(beat, 49, 1, 96)
    for at, up, beats in [(0, 0, .7), (.75, 0, .2), (1.5, 12, .4), (2.5, 0, .4), (3, 7, .4), (3.5, 12, .25)]:
        bass.note(beat + at, root + up + (12 if root < 34 else 0), beats, 104)
    for at in (0.5, 1.25, 1.75, 2.5, 3.25, 3.75):
        for pitch in chord:
            guitar.note(beat + at, pitch, 0.16, 74)
    for pitch in chord:
        strings.note(beat, pitch + (12 if part == 2 else 0), 4, 50 + part * 10)
    if bar % 2 == 0 and part >= 1 or bar in (6, 8):
        for at, pitch, beats in TUNE[(bar // 2) % 2 if part else 0]:
            (lead if part else bells).note(beat + at, pitch, beats * 0.9, 82)
            bells.note(beat + at, pitch + 12, beats, 54)
for i in range(16):
    drums.note(68 + i * 0.25, 38, 0.2, 30 + i * 6)

# ---------- 36 to 56 s ----------
for bar in range(18, 28):
    root, chord = CHORDS[(bar - 18) % 4]
    beat = bar * 4
    for at, loud in [(0, 122), (.75, 90), (1.5, 108), (2, 118), (2.75, 92), (3.25, 100), (3.5, 108)]:
        big.note(beat + at, 38 if at in (0, 2) else 41, 0.6, loud)
        heavy.note(beat + at, 41 if at in (0, 2) else 45, 0.4, loud - 6)
    heavy.note(beat, 36, 0.5, 124)
    heavy.note(beat + 2, 36, 0.5, 116)
    for at in (1, 3):
        heavy.note(beat + at, 38, 0.3, 112)
    for i in range(8):
        heavy.note(beat + i * 0.5, 42, 0.2, 70)
    if bar % 2 == 0:
        heavy.note(beat, 49, 2, 112)
    for i in range(16): # The strings never stand still.
        strings.note(beat + i * 0.25, chord[[0, 1, 2, 1][i % 4]] + 12, 0.22, 96 if i % 4 == 0 else 76)
    low.note(beat, root, 4, 112)
    bass.note(beat, root + (12 if root < 34 else 0), 1.9, 104)
    bass.note(beat + 2, root + (12 if root < 34 else 0), 1.9, 100)
    for pitch in chord:
        choir.note(beat, pitch + 12, 4, 84)
        brass.note(beat, pitch - 12, 1.4, 104)
        brass.note(beat + 2.5, pitch - 12, 1.3, 96)
    if bar % 2 == 0:
        for at, pitch, beats in TUNE[((bar - 18) // 2) % 2]:
            horn.note(beat + at, pitch - 12, beats, 116)
            lead.note(beat + at, pitch, beats * 0.9, 62)

# ---------- 56 to 66 s ----------
for bar in range(28, 31):
    root, chord = CHORDS[[0, 2, 3][bar - 28]]
    beat = bar * 4
    piano.note(beat, root + 12, 4, 54)
    for i, pitch in enumerate([0, 1, 2, 1, 0, 1, 2, 1]):
        piano.note(beat + i * 0.5, chord[pitch], 0.9, 46)
    for pitch in chord:
        strings.note(beat, pitch, 4, 40)
for at, pitch, beats in TUNE[0]:
    piano.note(112 + at, pitch, beats, 68)
for at, pitch, beats in [(0, 74, 1), (1, 76, 1), (2, 78, 2)]:
    piano.note(120 + at, pitch, beats, 64)
for pitch in (38, 50, 57, 62, 66, 69, 74, 86):
    piano.note(124, pitch, 8, 62)
for pitch in (50, 57, 62, 66, 74):
    strings.note(124, pitch, 7, 44)

# ---------- The mix ----------
time = np.arange(int(LENGTH * RATE)) / RATE
# Everything steps back a little for every kick drum. This is what makes it pump.
duck = np.ones(len(time))
for beat, pitch, _beats, _loud in drums.notes + heavy.notes:
    if pitch == 36:
        first = int(beat * 0.5 * RATE)
        count = min(int(0.28 * RATE), len(time) - first)
        duck[first:first + count] = np.minimum(duck[first:first + count], 0.45 + 0.55 * np.linspace(0, 1, count) ** 0.7)
duck = duck[:, None]
mix = room(piano.play(), 2.6, 0.30) * 1.5
mix += room(strings.play(), 2.8, 0.45) * 0.8 * duck
mix += room(low.play(), 2.2, 0.3) * 0.7 * duck
mix += np.tanh(only(bass.play(), "lowpass", 2400) * 3.0) * 0.30 * duck
mix += room(only(guitar.play(), "highpass", 300), 0.8, 0.15) * 0.8 * duck
mix += room(only(lead.play(), "lowpass", 4200), 1.8, 0.35) * 0.45 * duck
mix += room(bells.play(), 2.4, 0.5) * 0.35
mix += room(brass.play(), 2.4, 0.4) * 0.75 * duck
mix += room(horn.play(), 2.4, 0.45) * 1.1
mix += room(choir.play(), 3.0, 0.5) * 0.5 * duck
mix += room(big.play(), 2.2, 0.5) * 1.2
mix += room(drums.play(), 0.7, 0.12) * 1.25
mix += room(heavy.play(), 1.6, 0.30) * 1.25
for moment in (12.0, 36.0):
    mix += sweep(moment - 2.0, 2.0) + sweep(moment, 2.5, False)
mix += sweep(56.0, 3.5, False) * 0.9
mix = only(mix, "highpass", 28)
mix /= np.percentile(np.abs(mix), 99.7)
# The quiet parts must not disappear next to the loud one.
mix *= np.interp(time, [0, 11.9, 12, 35.9, 36, 56, 57, 66], [1.6, 1.6, 1.45, 1.45, 0.8, 0.8, 1.9, 1.9])[:, None]
mix = np.tanh(mix * 0.95) * 0.89
mix[-int(1.5 * RATE):] *= np.linspace(1, 0, int(1.5 * RATE))[:, None]
wavfile.write(sys.argv[1] if len(sys.argv) > 1 else "music.wav", RATE, (mix * 32767).astype(np.int16))

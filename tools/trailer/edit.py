"""Cuts the trailer: takes the films of the shots, puts them on the beat of the music, and adds
words, the title and the sound of the game.

Needs: ffmpeg, pip install numpy pillow mido scipy, and the Inter font (apt install fonts-inter)
Run:   python3 tools/trailer/make_music.py /tmp/music.wav
       python3 tools/trailer/edit.py /tmp/film /tmp/music.wav /tmp/trailer.mp4
/tmp/film holds arch.avi and what Godot wrote while filming it, arch.log, and so on for every shot.
"""
import math
import re
import subprocess
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

FPS, RATE, WIDTH, HEIGHT = 24, 48000, 1280, 720
FONTS = "/usr/share/fonts/opentype/inter/"

# The shot, the part of it, how long it is seen, how many seconds of it to skip, how loud the game is.
CUTS = [
    ("arch", "arch", 4, 0, 1.0), ("walk", "walk", 3, 0, 1.0), ("door", "door", 3, 0, 1.0), ("roof", "roof", 2, 0, 1.0),
    ("drive", "drive", 3, 0, 1.0), ("front", "front", 2, 0, 1.0), ("cabin", "cabin", 2, 0, 1.0),
    ("avenue", "avenue", 3, 0, 1.0),
    ("supercar", "supercar", 3, 0, 1.0), ("shop", "shop", 2, 0, 1.0), ("clothes", "clothes", 3, 0, 1.0), ("fight", "fight", 3, 0, 1.0),
    ("smoke", "smoke", 3, 0, 1.0), ("crash", "crash", 3, 0, 3.0), ("wreck", "wreck", 2, 0.4, 2.0),
    ("seasons", "seasons_spring", 1, 0, 1.0), ("seasons", "seasons_summer", 1, 0, 1.0), ("seasons", "seasons_autumn", 1, 0, 1.0),
    ("seasons", "seasons_winter", 1, 0, 1.0), ("pass_drive", "pass_drive", 3, 0, 1.0), ("pass_train", "pass_train", 3, 0, 2.5),
    ("pass_bridge", "pass_bridge", 5, 0, 1.0), ("rink", "rink", 3, 0, 1.0), ("night", "night", 7, 0, 1.0),
]
# From, until, the words.
WORDS = [
    (0.8, 3.7, "A WHOLE NEIGHBORHOOD"), (7.3, 9.8, "YELLOW DOORS OPEN"), (12.3, 14.8, "TAKE ANY CAR"),
    (27.2, 29.8, "DRESS UP"), (30.2, 32.8, "THROW A PUNCH"), (36.2, 40.8, "EVERY CRASH LEAVES A MARK"),
    (41.0, 42.0, "SPRING"), (42.0, 43.0, "SUMMER"), (43.0, 44.0, "AUTUMN"), (44.0, 45.0, "WINTER"), (45.3, 47.8, "RIPPLE PASS"),
]
TITLE = 60.0
FLASHES = (12.0, 36.0)         # A blink of white where the music drops.


def spaced(draw, middle, text, font, gap, fill):
    """Writes with extra room between the letters, around a middle."""
    wide = sum(draw.textlength(letter, font=font) + gap for letter in text) - gap
    x = middle[0] - wide / 2
    for letter in text:
        draw.text((x, middle[1]), letter, font=font, fill=fill, anchor="ls")
        x += draw.textlength(letter, font=font) + gap


def write_words(text):
    image = Image.new("RGBA", (WIDTH, HEIGHT))
    draw = ImageDraw.Draw(image)
    # Darker at the bottom, so that white letters can be read on snow too.
    shade = np.zeros((HEIGHT, WIDTH, 4), np.uint8)
    shade[..., 3] = (np.clip((np.arange(HEIGHT) - 500) / 220, 0, 1) ** 1.3 * 165)[:, None]
    image.alpha_composite(Image.fromarray(shade))
    spaced(draw, (WIDTH / 2, 655), text, ImageFont.truetype(FONTS + "InterDisplay-ExtraBold.otf", 44), 7, (255, 255, 255, 255))
    return split(image)


def write_title(seconds):
    """The name of the game, and rings that run away from it like on water."""
    image = Image.new("RGBA", (WIDTH * 2, HEIGHT * 2), (0, 0, 0, 0))
    draw = ImageDraw.Draw(image)
    for i in range(6):
        age = seconds - 0.2 - i * 0.9
        if age > 0:
            size = 120 + age * 330
            seen = max(0.0, 1 - age / 3.6) * min(1, age * 4)
            draw.ellipse((WIDTH - size * 1.9, HEIGHT - size * 0.62, WIDTH + size * 1.9, HEIGHT + size * 0.62),
                         outline=(255, 226, 170, int(190 * seen)), width=max(2, int(7 * seen)))
    image = image.resize((WIDTH, HEIGHT), Image.LANCZOS)
    words = Image.new("RGBA", (WIDTH, HEIGHT))
    draw = ImageDraw.Draw(words)
    spaced(draw, (WIDTH / 2, 388), "ONE GOOD RIPPLE", ImageFont.truetype(FONTS + "InterDisplay-Black.otf", 98), 4, (255, 255, 255, 255))
    spaced(draw, (WIDTH / 2, 446), "A GAME BY FORGE", ImageFont.truetype(FONTS + "InterDisplay-SemiBold.otf", 25), 9, (255, 226, 170, 255))
    alpha = np.array(words)
    alpha[..., 3] = (alpha[..., 3] * min(1.0, seconds / 0.9)).astype(np.uint8)
    image.alpha_composite(Image.fromarray(alpha))
    return split(image)


def split(image):
    pixels = np.array(image).astype(np.float32)
    return pixels[..., :3], pixels[..., 3:] / 255


def find_part(folder, shot, part):
    for line in open(f"{folder}/{shot}.log", errors="ignore"):
        found = re.match(rf"CUT {part} (\d+) (\d+)", line)
        if found:
            return int(found[1]), int(found[2])
    sys.exit(f"{part} was not filmed")


def read_pictures(folder, shot, first, count):
    run = subprocess.run(["ffmpeg", "-v", "error", "-i", f"{folder}/{shot}.avi", "-vf", f"trim=start_frame={first}:end_frame={first + count},setpts=PTS-STARTPTS",
                          "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], capture_output=True, check=True)
    pictures = np.frombuffer(run.stdout, np.uint8).reshape(-1, HEIGHT, WIDTH, 3)
    assert len(pictures) == count, (shot, len(pictures), count)
    return pictures


def read_sound(path, start=0.0, seconds=None):
    command = ["ffmpeg", "-v", "error", "-i", path, "-ss", str(start)] + (["-t", str(seconds)] if seconds else [])
    run = subprocess.run(command + ["-f", "f32le", "-ac", "2", "-ar", str(RATE), "-"], capture_output=True, check=True)
    return np.frombuffer(run.stdout, np.float32).reshape(-1, 2).copy()


def main():
    folder, music_file, out = sys.argv[1:4]
    length = sum(cut[2] for cut in CUTS)
    words = [(start, end, write_words(text)) for start, end, text in WORDS]
    # A gentle darkening of the corners.
    y, x = np.mgrid[-1:1:HEIGHT * 1j, -1:1:WIDTH * 1j]
    corners = (1 - 0.20 * np.clip((x ** 2 + y ** 2) - 0.55, 0, 1.45) / 1.45)[..., None].astype(np.float32)
    game = np.zeros((length * RATE, 2), np.float32)
    silent = out + ".silent.mp4"
    film = subprocess.Popen(["ffmpeg", "-y", "-v", "error", "-f", "rawvideo", "-pix_fmt", "rgb24", "-s", f"{WIDTH}x{HEIGHT}", "-r", str(FPS), "-i", "-",
                             "-c:v", "libx264", "-preset", "slow", "-crf", "20", "-pix_fmt", "yuv420p", silent], stdin=subprocess.PIPE)
    number = 0
    for shot, part, seconds, skip, loud in CUTS:
        first, last = find_part(folder, shot, part)
        first += 2 + round(skip * FPS) # The film is a picture or two behind the numbers.
        count = seconds * FPS
        assert first + count <= last + 2, f"{part} is too short"
        sound = read_sound(f"{folder}/{shot}.avi", first / FPS, seconds)[:seconds * RATE] * loud
        edge = np.minimum(1, np.minimum(np.arange(len(sound)), np.arange(len(sound))[::-1]) / (0.03 * RATE))
        at = number * RATE // FPS
        game[at:at + len(sound)] = sound * edge[:, None]
        for picture in read_pictures(folder, shot, first, count):
            now = number / FPS
            shown = picture.astype(np.float32) * corners
            for start, end, (color, alpha) in words:
                if start <= now < end:
                    seen = min(1, (now - start) / 0.2 + 0.2, (end - now) / 0.2)
                    shown = shown * (1 - alpha * seen) + color * alpha * seen
            if now >= TITLE:
                shown *= 1 - 0.35 * min(1, (now - TITLE) / 0.8)
                color, alpha = write_title(now - TITLE)
                shown = shown * (1 - alpha) + color * alpha
            for flash in FLASHES:
                if flash <= now < flash + 0.25:
                    shown += (255 - shown) * 0.55 * (1 - (now - flash) / 0.25) ** 2
            shown *= min(1, now / 0.8, (length - now) / 1.2)
            film.stdin.write(np.clip(shown, 0, 255).astype(np.uint8).tobytes())
            number += 1
        print(part, "loudness of the game: %.1f dB" % (20 * math.log10(np.sqrt((sound ** 2).mean()) + 1e-6)), flush=True)
    film.stdin.close()
    film.wait()
    music = read_sound(music_file)[:len(game)]
    mix = game * 0.9
    mix[:len(music)] += music * 0.72
    fade = np.minimum(1, np.arange(len(mix))[::-1] / (1.2 * RATE))
    mix = np.tanh(mix * fade[:, None] * 1.05)
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", silent, "-f", "f32le", "-ar", str(RATE), "-ac", "2", "-i", "-", "-c:v", "copy",
                    "-af", "loudnorm=I=-14:TP=-2:LRA=14,alimiter=limit=0.75:level=false", "-ar", str(RATE), "-c:a", "aac", "-b:a", "192k", "-movflags", "+faststart", out],
                   input=mix.astype(np.float32).tobytes(), check=True)
    subprocess.run(["rm", silent])
    # A small one of about 15 MB, for messengers that refuse big files.
    small, log = out.replace(".mp4", "-small.mp4"), out + ".log"
    for turn in (1, 2):
        subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", out, "-c:v", "libx264", "-preset", "slow", "-b:v", "1650k", "-pass", str(turn), "-passlogfile", log,
                        "-pix_fmt", "yuv420p"] + (["-an", "-f", "null", "-"] if turn == 1 else ["-c:a", "aac", "-b:a", "128k", "-movflags", "+faststart", small]), check=True)
    subprocess.run(["rm", "-f", log + "-0.log", log + "-0.log.mbtree"])


if __name__ == "__main__":
    main()

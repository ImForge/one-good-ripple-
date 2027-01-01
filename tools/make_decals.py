"""Draws every sign, poster, manhole cover and scribble in the game into one picture.

Run:  pip install numpy pillow
      python make_decals.py

One picture with 32 squares is much faster for the graphics card than 32 pictures.
The order here must match CELLS in scripts/city/detail_shapes.gd. Every name, band
and shop in it is made up.
"""

import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

CELL, COLUMNS, ROWS = 256, 8, 4
BIG = 4  # Drawn four times larger and then shrunk, so the edges are smooth.
S = CELL * BIG
OUT = Path(__file__).parent.parent / "assets" / "textures" / "decals.png"
FONTS = Path("/usr/share/fonts/truetype")
rng = random.Random(12)


def font(size, name="liberation/LiberationSans-Bold.ttf"):
    return ImageFont.truetype(str(FONTS / name), int(size * BIG))


SERIF = "dejavu/DejaVuSerif-Bold.ttf"


def cell(color=(0, 0, 0, 0)):
    image = Image.new("RGBA", (S, S), color)
    return image, ImageDraw.Draw(image)


def box(draw, x0, y0, x1, y1, fill, r=0, outline=None, width=0):
    draw.rounded_rectangle([x0 * BIG, y0 * BIG, x1 * BIG, y1 * BIG], r * BIG, fill, outline, width * BIG)


def disc(draw, x, y, r, fill, outline=None, width=0):
    draw.ellipse([(x - r) * BIG, (y - r) * BIG, (x + r) * BIG, (y + r) * BIG], fill, outline, int(width * BIG))


def text(draw, x, y, words, size, fill, name="liberation/LiberationSans-Bold.ttf"):
    draw.text((x * BIG, y * BIG), words, fill, font(size, name), anchor="mm", align="center")


def line(draw, points, fill, width):
    draw.line([(x * BIG, y * BIG) for x, y in points], fill, int(width * BIG), joint="curve")
    for x, y in points:
        disc(draw, x, y, width / 2, fill)


def blob(draw, points, fill):
    draw.polygon([(x * BIG, y * BIG) for x, y in points], fill)


# ---------- Ground ----------

def manhole():
    i, d = cell()
    disc(d, 128, 128, 126, (40, 39, 38, 255))
    disc(d, 128, 128, 112, (84, 80, 76, 255), (52, 50, 48, 255), 5)
    for ring, count in ((92, 24), (70, 18), (48, 12), (27, 7)):
        for k in range(count):
            a = math.tau * k / count
            disc(d, 128 + math.cos(a) * ring, 128 + math.sin(a) * ring, 7, (122, 117, 110, 255), (46, 44, 42, 255), 2)
    box(d, 60, 112, 196, 144, (84, 80, 76, 255), 3)
    text(d, 128, 129, "RIPPLE CITY SEWER", 13.5, (136, 130, 122, 255))
    return i


def drain():
    i, d = cell((70, 68, 66, 255))
    box(d, 6, 6, 250, 250, (92, 88, 84, 255), 4)
    for row in range(3):
        for k in range(9):
            box(d, 18 + k * 25, 20 + row * 76, 31 + k * 25, 84 + row * 76, (9, 9, 10, 255), 4)
    return i


def hatch():
    """Steel cellar doors, with a pattern that keeps feet from slipping."""
    i, d = cell((104, 106, 108, 255))
    for y in range(16):
        for x in range(16):
            cx, cy = x * 16 + 8, y * 16 + 8
            t = 1 if (x + y) % 2 else -1
            line(d, [(cx - 4, cy - 4 * t), (cx + 4, cy + 4 * t)], (146, 148, 150, 255), 2.6)
    for a, b in ((0, 127), (129, 256)):
        d.rectangle([a * BIG, 0, b * BIG - 1, S - 1], None, (58, 60, 62, 255), 6 * BIG)
    for x in (104, 152):
        box(d, x - 9, 116, x + 9, 140, (54, 55, 57, 255), 3)
    return i


def domes():
    """The bumpy yellow plates that tell blind people where the street begins."""
    i, d = cell((196, 146, 34, 255))
    for y in range(8):
        for x in range(8):
            disc(d, x * 32 + 17, y * 32 + 18, 9.5, (134, 96, 20, 255))
            disc(d, x * 32 + 15.5, y * 32 + 15, 8.5, (228, 178, 58, 255))
    d.rectangle([0, 0, S - 1, S - 1], None, (120, 88, 26, 255), 3 * BIG)
    return i


def paper():
    i, d = cell()
    blob(d, [(40, 60), (150, 34), (214, 78), (222, 180), (120, 222), (48, 170)], (226, 222, 210, 255))
    blob(d, [(40, 60), (150, 34), (122, 120)], (204, 200, 188, 255))
    blob(d, [(222, 180), (120, 222), (122, 120)], (190, 186, 174, 255))
    for k in range(6):
        line(d, [(72, 148 + k * 9), (108, 142 + k * 9)], (120, 118, 112, 255), 2)
    return i


def leaves():
    i, d = cell()
    for _ in range(26):
        x, y = rng.gauss(128, 44), rng.gauss(128, 44)
        a, r = rng.random() * math.tau, rng.uniform(15, 25)
        shade = rng.choice([(122, 96, 40), (146, 108, 42), (100, 104, 44), (112, 74, 34), (84, 98, 40)])
        shape = []
        for k in range(14):
            t = math.tau * k / 14
            u, v = math.cos(t) * r, math.sin(t) * r * 0.45 * (1.25 if k % 2 else 0.85)
            shape.append((x + u * math.cos(a) - v * math.sin(a), y + u * math.sin(a) + v * math.cos(a)))
        blob(d, shape, shade + (255,))
        line(d, [shape[0], shape[7]], tuple(int(c * 0.7) for c in shade) + (255,), 1.6)
    return i


def spray():
    """The colored marks that workers leave where pipes are."""
    i, d = cell()
    c = (222, 84, 30, 255)
    line(d, [(30, 128), (226, 128)], c, 9)
    line(d, [(30, 128), (54, 108)], c, 9)
    line(d, [(30, 128), (54, 148)], c, 9)
    text(d, 130, 84, "GAS 4'", 46, c)
    text(d, 130, 178, "OK 11/3", 38, c)
    return i


def arrow():
    """A worn white arrow, painted on the road."""
    i, d = cell()
    c = (214, 214, 208, 255)
    box(d, 112, 84, 144, 250, c)
    blob(d, [(128, 4), (184, 96), (72, 96)], c)
    for _ in range(240):
        disc(d, rng.uniform(60, 196), rng.uniform(0, 256), rng.uniform(0.6, 3.4), (0, 0, 0, 0))
    return i


# ---------- Graffiti ----------

def tag(words, fill, edge, slant, name, size):
    i, d = cell()
    d.text((S / 2, S / 2), words, fill, font(size, name), anchor="mm", stroke_width=9 * BIG, stroke_fill=edge)
    for _ in range(9):  # Paint that ran down.
        x, y = rng.uniform(50, 206), 150
        line(d, [(x, y), (x, y + rng.uniform(12, 44))], edge, 2.4)
    for _ in range(50):
        disc(d, rng.gauss(128, 62), rng.gauss(128, 36), rng.uniform(0.5, 1.8), edge)
    return i.transform((S, S), Image.AFFINE, (1, slant, -slant * S / 2, slant * 0.4, 1, -slant * 0.2 * S), Image.BICUBIC)


def scribble(c):
    i, d = cell()
    x, y, points = 34, 140, []
    for k in range(60):
        t = k / 59
        points.append((x + t * 180 + math.sin(k * 0.9) * 20, y - math.sin(k * 1.35) * 42 * (1 - t * 0.5) + math.cos(k * 0.5) * 12))
    line(d, points, c, 6)
    line(d, [(40, 206), (220, 184), (190, 200)], c, 6)
    return i


def heart():
    i, d = cell()
    shape = [(128 + 5.4 * 16 * math.sin(t) ** 3, 118 - 5.4 * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)))
             for t in (math.tau * k / 60 for k in range(61))]
    blob(d, shape, (196, 34, 58, 255))
    line(d, shape, (28, 20, 24, 255), 7)
    text(d, 128, 112, "be kind", 32, (250, 240, 230, 255), SERIF)
    return i


# ---------- Posters: 2 wide, 3 high, in the middle of their square ----------

L, R = 43, 213


def poster(color):
    i, d = cell()
    box(d, L, 0, R, 256, color)
    return i, d


def lost_cat():
    i, d = poster((238, 234, 222, 255))
    text(d, 128, 30, "LOST CAT", 30, (190, 30, 26, 255))
    box(d, 62, 54, 194, 168, (168, 184, 176, 255))
    fur = (70, 62, 58, 255)
    disc(d, 128, 126, 34, fur)
    blob(d, [(97, 116), (98, 72), (124, 96)], fur)
    blob(d, [(159, 116), (158, 72), (132, 96)], fur)
    for x in (115, 141):
        disc(d, x, 120, 7, (198, 214, 90, 255))
        disc(d, x, 120, 2.6, (10, 10, 10, 255))
    blob(d, [(123, 134), (133, 134), (128, 140)], (214, 140, 140, 255))
    text(d, 128, 188, "“WAFFLES”", 22, (30, 30, 30, 255))
    text(d, 128, 212, "Very shy. Likes tuna.", 13, (60, 60, 60, 255))
    text(d, 128, 234, "ask at the bakery", 14, (30, 60, 150, 255))
    return i


def gig():
    i, d = poster((26, 22, 48, 255))
    for k in range(9):
        disc(d, 128, 104, 82 - k * 9, [(236, 92, 64, 255), (250, 190, 74, 255), (60, 50, 110, 255)][k % 3])
    text(d, 128, 104, "THE\nMANHOLES", 24, (20, 16, 40, 255))
    text(d, 128, 206, "LIVE IN THE BASEMENT", 13, (250, 190, 74, 255))
    text(d, 128, 230, "FRIDAY 9 PM", 20, (255, 250, 236, 255))
    return i


def theater():
    i, d = poster((120, 18, 28, 255))
    box(d, L + 8, 8, R - 8, 248, None, 0, (230, 190, 100, 255), 2)
    blob(d, [(128, 46), (176, 78), (160, 146), (128, 166), (96, 146), (80, 78)], (240, 226, 196, 255))
    for x in (110, 146):
        disc(d, x, 98, 8, (40, 10, 14, 255))
    d.arc([106 * BIG, 108 * BIG, 150 * BIG, 148 * BIG], 10, 170, (40, 10, 14, 255), 6 * BIG)
    text(d, 128, 192, "A Small\nKindness", 24, (240, 210, 130, 255), SERIF)
    text(d, 128, 232, "a play in two acts", 12, (240, 226, 196, 255), SERIF)
    return i


def garage_sale():
    i, d = poster((250, 214, 62, 255))
    text(d, 128, 60, "STOOP\nSALE", 44, (20, 20, 20, 255))
    text(d, 128, 140, "SATURDAY\n10 to 4", 24, (180, 30, 30, 255))
    text(d, 128, 194, "books  lamps\none good chair", 17, (20, 20, 20, 255))
    line(d, [(70, 232), (186, 232), (170, 222)], (20, 20, 20, 255), 5)
    return i


# ---------- Signs ----------

def parking(words, color, top):
    """A tall parking sign. It fills the middle of its square."""
    i, d = cell()
    box(d, 64, 4, 192, 252, (238, 238, 234, 255), 10, color, 4)
    text(d, 128, 50, top, 46 if len(top) < 4 else 28, color)
    text(d, 128, 136, words, 18, color)
    line(d, [(88, 222), (168, 222)], color, 7)
    blob(d, [(74, 222), (94, 209), (94, 235)], color)
    blob(d, [(182, 222), (162, 209), (162, 235)], color)
    return i


def banner():
    i, d = cell()
    box(d, 64, 0, 192, 256, (46, 34, 92, 255))
    box(d, 64, 0, 192, 40, (226, 168, 52, 255))
    for k in range(3):
        d.arc([(128 - 20 - k * 15) * BIG, (106 - 20 - k * 15) * BIG, (128 + 20 + k * 15) * BIG, (106 + 20 + k * 15) * BIG], 0, 360, (226, 168, 52, 255), 5 * BIG)
    disc(d, 128, 106, 7, (250, 244, 230, 255))
    text(d, 128, 182, "OUR", 24, (250, 244, 230, 255), SERIF)
    text(d, 128, 210, "VILLAGE", 24, (250, 244, 230, 255), SERIF)
    return i


def flag():
    i, d = cell()
    for k in range(13):
        d.rectangle([0, S * k / 13, S, S * (k + 1) / 13], (172, 28, 42, 255) if k % 2 == 0 else (240, 238, 232, 255))
    d.rectangle([0, 0, S * 0.42, S * 7 / 13], (34, 42, 92, 255))
    for row in range(9):
        for k in range(6 if row % 2 == 0 else 5):
            disc(d, 9 + k * 18 + (0 if row % 2 == 0 else 9), 9 + row * 15, 4.2, (240, 238, 232, 255))
    return i


def news():
    """The front of a newspaper box: a window with the paper in it."""
    i, d = cell((240, 240, 240, 255))
    box(d, 22, 20, 234, 180, (28, 32, 36, 255), 6)
    box(d, 38, 34, 218, 180, (232, 228, 216, 255))
    text(d, 128, 52, "THE DAILY RIPPLE", 14.5, (20, 20, 20, 255), SERIF)
    line(d, [(46, 66), (210, 66)], (60, 60, 60, 255), 1.5)
    text(d, 128, 84, "STRANGER HELPS\nSTRANGER", 14, (20, 20, 20, 255), SERIF)
    box(d, 48, 106, 124, 168, (150, 156, 160, 255))
    for k in range(7):
        line(d, [(134, 110 + k * 9), (208 - (k % 3) * 12, 110 + k * 9)], (110, 108, 104, 255), 2)
    text(d, 128, 214, "FREE", 34, (30, 30, 34, 255))
    return i


def kiosk():
    """The glowing side of a street kiosk."""
    i, d = cell((18, 84, 120, 255))
    for k in range(64):
        d.rectangle([0, S * k / 64, S, S * (k + 1) / 64], (18 + k, 84 + k, 132 + k, 255))
    for k in range(5):
        d.ellipse([(128 - 22 - k * 20) * BIG, (168 - 8 - k * 7) * BIG, (128 + 22 + k * 20) * BIG, (168 + 8 + k * 7) * BIG], None, (230, 244, 250, 255), int(2.5 * BIG))
    disc(d, 128, 120, 15, (240, 250, 252, 255))
    blob(d, [(115, 113), (141, 113), (128, 82)], (240, 250, 252, 255))
    text(d, 128, 42, "ONE GOOD\nDEED TODAY?", 27, (255, 255, 255, 255))
    text(d, 128, 232, "free calls  ·  maps  ·  wifi", 15, (230, 244, 250, 255))
    return i


def menu():
    i, d = cell()
    box(d, 52, 0, 204, 256, (118, 78, 44, 255), 4)
    box(d, 62, 10, 194, 246, (34, 38, 36, 255))
    c = (236, 232, 220, 255)
    text(d, 128, 40, "TODAY", 28, (246, 204, 96, 255), SERIF)
    for k, words in enumerate(("soup", "fresh bread", "iced tea", "pie!")):
        text(d, 128, 84 + k * 30, words, 19, c, SERIF)
    text(d, 128, 220, "come in", 20, (240, 150, 130, 255), SERIF)
    return i


# ---------- The pictures on round shop signs, in the order of SHOPS ----------

def icon(color, draw_it):
    i, d = cell()
    disc(d, 128, 128, 126, (232, 222, 196, 255))
    disc(d, 128, 128, 114, color)
    draw_it(d, (244, 236, 214, 255), color)
    return i


def icon_cup(d, c, back):
    box(d, 78, 112, 158, 178, c, 14)
    disc(d, 162, 138, 21, None, c, 9)
    line(d, [(66, 190), (174, 190)], c, 8)
    for x in (100, 120, 140):
        line(d, [(x, 98), (x + 7, 86), (x, 74), (x + 7, 62)], c, 5)


def icon_book(d, c, back):
    blob(d, [(128, 92), (62, 76), (62, 168), (128, 184)], c)
    blob(d, [(128, 92), (194, 76), (194, 168), (128, 184)], c)
    line(d, [(128, 92), (128, 184)], back, 5)
    for k in range(3):
        line(d, [(76, 102 + k * 20), (114, 111 + k * 20)], back, 4)
        line(d, [(180, 102 + k * 20), (142, 111 + k * 20)], back, 4)


def icon_shirt(d, c, back):
    blob(d, [(98, 70), (158, 70), (202, 104), (180, 132), (164, 120), (164, 190), (92, 190), (92, 120), (76, 132), (54, 104)], c)
    disc(d, 128, 68, 16, back)


def icon_apple(d, c, back):
    disc(d, 108, 138, 41, c)
    disc(d, 148, 138, 41, c)
    line(d, [(128, 104), (134, 72)], c, 7)
    blob(d, [(136, 84), (172, 62), (166, 90)], c)


def icon_cross(d, c, back):
    box(d, 108, 64, 148, 192, c, 4)
    box(d, 64, 108, 192, 148, c, 4)


def icon_flower(d, c, back):
    for k in range(6):
        a = math.tau * k / 6
        disc(d, 128 + math.cos(a) * 34, 106 + math.sin(a) * 34, 21, c)
    disc(d, 128, 106, 15, back)
    line(d, [(128, 148), (128, 204)], c, 8)


def icon_pizza(d, c, back):
    blob(d, [(66, 86), (190, 86), (128, 200)], c)
    line(d, [(62, 80), (194, 80)], c, 16)
    for x, y in ((106, 110), (146, 112), (126, 144)):
        disc(d, x, y, 11, back)


CELLS = [
    manhole(), drain(), hatch(), domes(), paper(), leaves(), spray(), arrow(),
    tag("RIPL", (244, 196, 40, 255), (30, 24, 70, 255), 0.18, SERIF, 82),
    tag("NOVA7", (90, 206, 196, 255), (150, 28, 92, 255), -0.14, "dejavu/DejaVuSans-Bold.ttf", 62),
    scribble((24, 24, 28, 255)), scribble((206, 206, 210, 255)), heart(), lost_cat(), gig(), theater(),
    garage_sale(), parking("STANDING\nANYTIME", (184, 26, 30, 255), "NO"), parking("PARKING\n9AM - 7PM", (24, 110, 58, 255), "2 HR"),
    parking("PARKING\nTUES & FRI\n8 - 9:30AM", (184, 26, 30, 255), "NO"), banner(), flag(), news(), kiosk(),
    menu(), icon((96, 54, 30, 255), icon_cup), icon((28, 52, 92, 255), icon_book), icon((92, 34, 72, 255), icon_shirt),
    icon((34, 92, 46, 255), icon_apple), icon((20, 112, 108, 255), icon_cross), icon((168, 62, 92, 255), icon_flower), icon((170, 44, 28, 255), icon_pizza),
]

if __name__ == "__main__":
    assert len(CELLS) == COLUMNS * ROWS
    sheet = Image.new("RGBA", (CELL * COLUMNS, CELL * ROWS), (0, 0, 0, 0))
    for number, image in enumerate(CELLS):
        small = image.resize((CELL, CELL), Image.LANCZOS)
        # See-through places keep the color of what is next to them, or edges turn gray.
        solid = small.copy()
        for _ in range(4):
            spread = solid.filter(ImageFilter.GaussianBlur(5))
            alpha = spread.getchannel("A").point(lambda a: 255 if a > 2 else 0)
            solid = Image.composite(solid, Image.merge("RGBA", (*spread.split()[:3], alpha)), solid.getchannel("A").point(lambda a: 255 if a > 30 else 0))
        small = Image.merge("RGBA", (*solid.split()[:3], small.getchannel("A")))
        sheet.paste(small, (number % COLUMNS * CELL, number // COLUMNS * CELL))
    sheet.save(OUT, optimize=True)
    print("decals")

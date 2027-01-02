"""Gives the player sharper pictures, an outfit, and cloth and skin that shine right.

    pip install numpy pillow
    python3 tools/people/dress_player.py

Run it after sculpt_player.py, and again whenever you change a color below. It downloads
the big original pictures, changes them and puts them into assets/people/player.glb:

  color   2048 dots wide, in new colors, with shadow in every fold and under the hood
  normal  the folds, plus a fine weave, so cloth looks like cloth up close
  rough   made from the original shine: dull cloth, smoother skin, shiny zipper
"""
import io
import pathlib
import urllib.request

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

from glb import Glb

SOURCE = ("https://raw.githubusercontent.com/microsoft/Microsoft-Rocketbox/"
          "0943055db6ec570bcef9f2c8b41c9e5467c808f9/Assets/Avatars/Adults/%s_%s.tga")
BODY, FACE = "Male_Adult_17/Textures/m022", "Male_Adult_08/Textures/m014"
GLB = pathlib.Path(__file__).parents[2] / "assets/people/player.glb"
CACHE = pathlib.Path(".textures")

HOODIE = (232, 211, 174)    # Cream.
LOGO = (112, 84, 62)        # The ripple on the back and on the heart: warm brown.
PANTS = (50, 50, 54)        # Washed black.
LEATHER = (240, 238, 232)   # The sneakers: white, with red and black pieces.
RED = (158, 26, 30)
BLACK = (24, 24, 27)
FACE_TINT = (1.03, 1.06, 1.08)
MAKEUP = 0.52                # How dark the painted shadow under his jaw and cheekbones is.
SKIN = np.array((0.80, 0.60, 0.50), np.float32)   # His cheek, to give his hands the same color.
BODY_PART = 0.80            # As in sculpt_player.py: the shoes are painted below this line.


def load(name, who=BODY):
    file = CACHE / f"{who[-4:]}_{name}.tga"
    if not file.exists():
        CACHE.mkdir(exist_ok=True)
        (CACHE / ".gdignore").touch()
        urllib.request.urlretrieve(SOURCE % (who, name), file)
    return np.asarray(Image.open(file).convert("RGB")).astype(np.float32) / 255.0


def blur(values, radius):
    image = Image.fromarray((np.clip(values, 0, 1) * 255).astype(np.uint8))
    return np.asarray(image.filter(ImageFilter.GaussianBlur(radius))).astype(np.float32) / 255.0


def find_folds(normal):
    """Below 0 in a fold and above 0 on a ridge: how the surface bends from dot to dot."""
    x, y = normal[..., 0] - 0.5, normal[..., 1] - 0.5
    bend = np.zeros_like(x)
    for step, weight in ((2, 0.5), (6, 0.3), (14, 0.2)):
        bend += weight * ((np.roll(x, -step, 1) - np.roll(x, step, 1)) - (np.roll(y, -step, 0) - np.roll(y, step, 0)))
    return np.clip(bend * 1.1, -1, 1)


def get_sky(name, size, strength):
    """How much sky every spot sees, from sculpt_player.py. 1 is all of it."""
    image = Image.open(CACHE / f"{name}_sky.png").convert("L").resize((size, size), Image.BICUBIC)
    sky = np.asarray(image).astype(np.float32) / 255.0
    return 1 - strength * (1 - np.clip(sky * 1.25, 0, 1))


def draw_logo(size, middle, width, with_words, upside_down=False):
    """Rings in the water, seen from the side, and the name of the game."""
    big = Image.new("L", (1200, 1200), 0)
    pen = ImageDraw.Draw(big)
    for radius, line in ((70, 30), (190, 20), (330, 15), (490, 10)):
        pen.ellipse((600 - radius, 480 - radius * 0.34, 600 + radius, 480 + radius * 0.34), outline=255, width=line)
    if with_words:
        font = ImageFont.load_default(132)
        pen.text((600, 790), "ONE GOOD RIPPLE", 255, font, "mm", stroke_width=5)
    if upside_down:
        big = big.rotate(180)
    dots = int(width * size)
    small = np.asarray(big.resize((dots, dots), Image.LANCZOS)).astype(np.float32) / 255.0
    whole = np.zeros((size, size), np.float32)
    top, left = int(middle[1] * size - dots / 2), int(middle[0] * size - dots / 2)
    whole[top:top + dots, left:left + dots] = small
    return whole


def draw_pocket(size):
    """One big pocket over the belly: two lines of stitches, with a shadow along the openings."""
    image = Image.new("L", (size, size), 0)
    pen = ImageDraw.Draw(image)
    spots = [(0.452, 0.655), (0.541, 0.655), (0.590, 0.715), (0.590, 0.758), (0.403, 0.758), (0.403, 0.715)]
    spots = [(x * size, y * size) for x, y in spots]
    for a, b in ((1, 2), (5, 0)):
        pen.line([spots[a], spots[b]], fill=230, width=9)
    soft = np.asarray(image.filter(ImageFilter.GaussianBlur(5))).astype(np.float32)
    pen.line(spots + spots[:1], fill=150, width=3)
    middle = np.mean(spots, axis=0)
    inner = [tuple(middle + (np.array(p) - middle) * 0.95) for p in spots]
    pen.line(inner + inner[:1], fill=90, width=2)
    return np.maximum(np.asarray(image).astype(np.float32), soft) / 255.0


def dress_body():
    color, normal, shine = load("body_color"), load("body_normal"), load("body_specular").max(axis=2)
    size = color.shape[0]
    v, u = np.mgrid[0:size, 0:size] / size
    is_pants = (v < 0.432) & ((u < 0.315) | (u > 0.685))
    is_skin = (v > 0.835) & ((u < 0.24) | (u > 0.76))
    is_top = ~is_pants & ~is_skin
    # The zipper goes, so this is a hoodie you pull over your head. A pocket comes instead.
    zipper = blur(((np.abs(u - 0.4965) < 0.011) & (v > 0.41) & (v < 0.80)).astype(np.float32), 4)[..., None]
    normal = normal * (1 - zipper) + np.array((0.5, 0.5, 1.0), np.float32) * zipper
    pocket = draw_pocket(size)
    # One clean color everywhere. Of the old cloth, only the soft light and shadow stays.
    # Each old color was differently bright, so compare every dot with the dots around it.
    light = color.max(axis=2)
    near = blur(light, 14)
    shade = np.clip((light + 0.04) / (near + 0.04), 0.80, 1.15)
    shade = blur(shade / 1.2, 1.5) * 1.2
    shade = np.where(zipper[..., 0] > 0.05, 1.0, shade)
    shade = np.where(np.abs(blur(light, 3) - near) > 0.02, 1.0, 1 + (shade - 1) * 0.6)
    plain = lambda target: shade[..., None] * np.array(target, np.float32) / 255.0
    color = np.where(is_top[..., None], plain(HOODIE), color)
    color = np.where(is_pants[..., None], plain(PANTS), color)
    # His hands get the skin of his face.
    hand = np.median(color[is_skin & (light > 0.35)], axis=0)
    color = np.where(is_skin[..., None], np.clip(color * (SKIN / hand), 0, 1), color)
    logo = np.maximum(draw_logo(size, (0.5, 0.225), 0.165, True, True), draw_logo(size, (0.566, 0.500), 0.075, False))
    color = color * (1 - logo[..., None] * 0.94) + np.array(LOGO, np.float32) / 255.0 * logo[..., None] * 0.94
    color *= (1 - pocket * 0.45)[..., None]
    color *= (1 + find_folds(normal) * np.where(is_pants, 0.40, 0.45))[..., None]
    sky = get_sky("body", size, 0.75)
    sky = np.where(is_top, np.maximum(sky, 0.55), sky)     # Cream never gets as dark as the pants.
    # Light bounces around inside folds of bright cloth, so shadows on cream are warm.
    color *= np.where(is_top[..., None], sky[..., None] ** np.array((0.70, 0.80, 0.92), np.float32), sky[..., None])

    # A weave: threads over and under each other.
    weave = np.sin(u * size * 1.05) * np.sin(v * size * 1.05) * ~is_skin
    normal = normal.copy()
    normal[..., 0] += weave * 0.030
    normal[..., 1] += np.roll(weave, 2, 0) * 0.030
    color *= (1 + weave * 0.035)[..., None]
    rough = np.where(is_skin, 0.62 - shine * 0.6, np.where(is_pants, 0.84, 0.92))

    # The shoes come below the body.
    below = round(size / BODY_PART) - size
    shoe = draw_shoe(size, below)
    flat = np.broadcast_to(np.array((0.5, 0.5, 1.0), np.float32), shoe.shape)
    join = lambda image, more: np.concatenate([image, more], axis=0)
    return (join(color, shoe), join(normal, flat), join(rough, np.full(shoe.shape[:2], 0.42, np.float32)),
            np.zeros((size + below, size), np.float32))


def draw_shoe(wide, tall):
    """The sneaker, unrolled: the heel is left and the toes are right. The bottom of the sole is
    at both edges, and the laces are in the middle. We draw one half and mirror it."""
    half = tall // 2 * 2                                 # Twice as tall, so lines stay smooth.
    image = Image.new("RGB", (wide, half), LEATHER)
    pen = ImageDraw.Draw(image)
    x = lambda s: (0.02 + 0.96 * s) * wide
    edge = 3 / 16                                    # Here the sole ends and the leather starts.
    y = lambda up: (edge + (1 - edge) * up) * half       # 0 is at the sole, and 1 at the laces.
    seam = tuple(int(c * 0.55) for c in LEATHER)

    def piece(corners, color, line=(70, 12, 14)):
        spots = [(x(s), y(up)) for s, up in corners]
        pen.polygon(spots, fill=color)
        pen.line(spots + spots[:1], fill=line, width=5)
        middle = np.mean(spots, axis=0)
        inner = [tuple(middle + (np.array(p) - middle) * 0.94) for p in spots]
        for a, b in zip(inner, inner[1:] + inner[:1]):   # Stitches.
            steps = int(np.hypot(b[0] - a[0], b[1] - a[1]) / 9)
            for i in range(0, steps, 2):
                p = [(a[0] + (b[0] - a[0]) * (i + k) / steps, a[1] + (b[1] - a[1]) * (i + k) / steps) for k in (0, 1)]
                pen.line(p, fill=tuple(min(255, c + 60) for c in color), width=2)

    piece([(0.0, 0.62), (0.40, 0.62), (0.44, 0.96), (0.40, 1.1), (0.0, 1.1)], RED)                     # Around the ankle.
    piece([(0.0, 0.0), (0.24, 0.0), (0.20, 0.28), (0.13, 0.52), (0.0, 0.60)], RED)                     # Heel.
    piece([(0.40, 0.70), (0.72, 0.66), (0.72, 0.84), (0.44, 0.88)], RED)                                # Where the laces go through.
    piece([(0.56, 0.0), (1.01, 0.0), (1.01, 0.42), (0.90, 0.26), (0.78, 0.30), (0.70, 0.52), (0.62, 0.40)], RED)   # Around the toes.
    piece([(0.13, 0.40), (0.20, 0.24), (0.29, 0.17), (0.40, 0.22), (0.52, 0.40), (0.62, 0.64), (0.54, 0.62), (0.45, 0.44), (0.36, 0.34), (0.26, 0.33)], BLACK, BLACK) # A wave on the side.
    pen.polygon([(x(0.40), y(0.90)), (x(0.72), y(0.86)), (x(0.72), half), (x(0.40), half)], fill=BLACK)  # Tongue.
    for i in range(7):                                   # Laces.
        s = 0.43 + i * 0.043
        pen.line([(x(s), y(0.77)), (x(s + 0.014), half)], fill=LEATHER, width=17)
        pen.ellipse((x(s) - 9, y(0.77) - 9, x(s) + 9, y(0.77) + 9), fill=BLACK)
    for i in range(6):                                   # Small holes on top of the toes.
        for k in range(3):
            pen.ellipse((x(0.79 + i * 0.022) - 4, y(0.70 + k * 0.11) - 4, x(0.79 + i * 0.022) + 4, y(0.70 + k * 0.11) + 4), fill=(60, 58, 56))
    pen.rectangle((0, 0, wide, edge * half * 0.34), fill=RED)                                           # Under the sole.
    pen.rectangle((0, edge * half * 0.34, wide, edge * half), fill=LEATHER)
    pen.line([(0, edge * half), (wide, edge * half)], fill=seam, width=5)
    pen.line([(0, edge * half * 0.86), (wide, edge * half * 0.86)], fill=seam, width=2)
    one = np.asarray(image.resize((wide, tall // 2), Image.LANCZOS)).astype(np.float32) / 255.0
    shoe = np.concatenate([one, one[::-1]], axis=0)
    return np.concatenate([shoe, np.repeat(shoe[-1:], tall - len(shoe), axis=0)], axis=0)


def dress_head():
    color, normal, shine = load("head_color", FACE), load("head_normal", FACE), load("head_specular", FACE).max(axis=2)
    size = color.shape[0]
    v, u = np.mgrid[0:size, 0:size] / size
    is_eye = np.hypot(u - 0.263, v - 0.932) < 0.085
    is_face = (v < 0.75) & ~((u < 0.2) & (v > 0.58))
    # Healthy skin: a little less red, and even.
    even = blur(color, 10) * 0.35 + color * 0.65
    smooth_skin = is_face & (np.abs(color - blur(color, 6)).max(axis=2) < 0.05)
    color = np.where(blur(smooth_skin.astype(np.float32), 2)[..., None] > 0.5, even, color)
    color = np.where(is_face[..., None], color * np.array(FACE_TINT, np.float32), color)
    color *= (1 + find_folds(normal) * 0.25)[..., None]
    # The white of an eye is never really white.
    color = np.where((is_eye & (color.min(axis=2) > 0.35))[..., None], color * np.array((0.84, 0.82, 0.80), np.float32), color)
    # The skin under his hair is dark, and gets lighter toward the hairline.
    face_map = np.asarray(Image.open(CACHE / "face_map.png").resize((size, size), Image.BICUBIC)).astype(np.float32) / 255.0
    # Makeup first: shadow under the jaw and the cheekbones, and light on top of them.
    makeup = blur(np.where(is_face, face_map[..., 1] * 2 - 1, 0), 8)[..., None]
    color = np.where(makeup < 0, color * (1 + makeup * MAKEUP * np.array((0.8, 1.0, 1.05), np.float32)), color * (1 + makeup * MAKEUP * 0.35))
    inside = (face_map[..., 0] - 0.5) * 0.04
    cover = np.clip((inside - 0.005) / 0.014, 0, 1) * is_face * 0.9
    color = color * (1 - cover[..., None]) + np.array((0.085, 0.052, 0.034), np.float32) * cover[..., None]
    color *= np.where(is_eye, 1, get_sky("head", size, 0.40))[..., None]
    rough = np.clip(0.66 - shine * 0.5, 0.48, 0.8)
    rough = np.where(cover > 0.3, 1.0, rough)
    rough = np.where(is_eye, 0.12, rough)
    return np.clip(color, 0, 1), normal, rough, np.zeros_like(rough)


def to_jpeg(values, wide, quality):
    image = Image.fromarray((np.clip(values, 0, 1) * 255).astype(np.uint8)).resize((wide, wide * values.shape[0] // values.shape[1]), Image.LANCZOS)
    out = io.BytesIO()
    image.save(out, "JPEG", quality=quality, subsampling=0)
    return out.getvalue()


def main():
    glb = Glb(GLB.read_bytes())
    for part, (color, normal, rough, metal) in (("body", dress_body()), ("head", dress_head())):
        glb.put_picture(part + "_color", to_jpeg(color, 2048, 90))
        glb.put_picture(part + "_normal", to_jpeg(normal, 2048 if part == "body" else 1024, 92))
        # glTF keeps roughness in green and metal in blue.
        surface = glb.put_picture(part + "_rough", to_jpeg(np.dstack([np.ones_like(rough), rough, metal]), 1024, 90))
        material = next(m for m in glb.facts["materials"] if m["name"] == part)
        material["pbrMetallicRoughness"].update(metallicFactor=1, roughnessFactor=1, metallicRoughnessTexture={"index": surface})
    GLB.write_bytes(glb.pack())
    print(GLB, round(GLB.stat().st_size / 1e6, 1), "MB")


main()

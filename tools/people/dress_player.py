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
          "0943055db6ec570bcef9f2c8b41c9e5467c808f9/Assets/Avatars/Adults/Male_Adult_17/Textures/m022_%s.tga")
GLB = pathlib.Path(__file__).parents[2] / "assets/people/player.glb"
CACHE = pathlib.Path(".textures")

MAIN = (43, 44, 47)        # Sleeves, shoulders and hood: charcoal.
PANEL = (74, 75, 79)       # Chest and back: the same, but lighter.
LOGO = (226, 220, 206)     # The ripple on the back and on the heart: bone white.
JEANS = (0.92, 1.00, 1.22) # How much of each color the jeans keep.
HAIR = (17, 12, 10)        # The skin under the hair, so nothing shines through.


def load(name):
    file = CACHE / f"{name}.tga"
    if not file.exists():
        CACHE.mkdir(exist_ok=True)
        (CACHE / ".gdignore").touch()
        urllib.request.urlretrieve(SOURCE % name, file)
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


def recolor(color, mask, target, contrast=1.0):
    """Keeps light and shadow, and changes only the color."""
    light = color.max(axis=2)
    usual = np.median(light[mask > 0.5])
    shade = np.clip(light / usual, 0.25, 1.9) ** contrast
    new = shade[..., None] * np.array(target, np.float32) / 255.0
    return color * (1 - mask[..., None]) + new * mask[..., None]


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


def dress_body():
    color, normal, shine = load("body_color"), load("body_normal"), load("body_specular").max(axis=2)
    size = color.shape[0]
    v, u = np.mgrid[0:size, 0:size] / size
    high, low = color.max(axis=2), color.min(axis=2)
    vivid = (high - low) / np.maximum(high, 0.01)
    # The jacket lies in the middle of the picture, the sleeves left and right of it.
    jacket = (u > 0.32) & (u < 0.68) & (v < 0.80)
    zipper = (np.abs(u - 0.4965) < 0.0045) & (v > 0.41) & (v < 0.80)
    is_blue = (color[..., 2] > color[..., 0] * 1.9) & (vivid > 0.35) & ((v > 0.43) | jacket)
    is_gray = jacket & (vivid < 0.25) & (high > 0.36) & ~zipper
    is_stripe = jacket & (high < 0.24) & (((v > 0.20) & (v < 0.33)) | ((v > 0.47) & (v < 0.61)))
    is_jeans = (v < 0.432) & ((u < 0.315) | (u > 0.685))
    # Old logos, and whatever stays blue at the edges, become plain first.
    is_top = ~is_jeans & (v < 0.84) & ~((v > 0.70) & (((u > 0.20) & (u < 0.33)) | ((u > 0.67) & (u < 0.79)))) & ~zipper
    is_logo = (u > 0.51) & (u < 0.585) & (v > 0.48) & (v < 0.525)
    plain = np.median(high[is_stripe]) * 0.9 + high * 0.1
    color = np.where(is_logo[..., None], plain[..., None], color)
    is_stripe |= is_logo
    gray = color.mean(axis=2, keepdims=True) * np.array((0.86, 0.95, 1.13), np.float32)
    plain_top = np.where(is_top[..., None], gray, color)
    for mask, target, contrast in ((is_blue, MAIN, 0.8), (is_gray, PANEL, 1.15), (is_stripe, MAIN, 0.3)):
        color = recolor(color, blur(mask.astype(np.float32), 1.0), target, contrast)
    soft = blur((is_blue | is_gray | is_stripe | ~is_top).astype(np.float32), 1.0)[..., None]
    color = color * soft + plain_top * 0.8 * (1 - soft)
    logo = np.maximum(draw_logo(size, (0.5, 0.225), 0.165, True, True), draw_logo(size, (0.562, 0.500), 0.060, False))
    color = np.where(is_jeans[..., None], color * np.array(JEANS, np.float32), color)

    is_skin = (v > 0.835) & ((u < 0.24) | (u > 0.76))
    is_shoe = (v > 0.70) & (((u > 0.20) & (u < 0.38)) | ((u > 0.62) & (u < 0.79))) & ~is_blue
    is_cloth = ~is_skin & ~is_shoe & ~zipper
    color = color * (1 - logo[..., None] * 0.94) + np.array(LOGO, np.float32) / 255.0 * logo[..., None] * 0.94
    color *= (1 + find_folds(normal) * 0.55)[..., None]
    color *= get_sky("body", size, 0.75)[..., None]

    # A weave: threads over and under each other. Denim runs diagonally.
    threads = np.sin(u * size * 1.05) * np.sin(v * size * 1.05)
    denim = np.sin((u + v) * size * 0.9)
    weave = np.where(is_jeans, denim, threads) * is_cloth
    normal = normal.copy()
    normal[..., 0] += weave * 0.030
    normal[..., 1] += np.roll(weave, 2, 0) * 0.030
    color *= (1 + weave * 0.05)[..., None]

    rough = np.where(is_jeans, 0.82, 0.90) - shine * 0.9
    rough = np.where(logo > 0.5, 0.60, rough)
    rough = np.where(is_skin, 0.62 - shine * 0.7, rough)
    rough = np.where(is_shoe, 0.55 - shine * 0.5, rough)
    rough = np.where(zipper, 0.32, rough)
    return color, normal, rough, zipper * 0.9


def dress_head():
    color, normal, shine = load("head_color"), load("head_normal"), load("head_specular").max(axis=2)
    size = color.shape[0]
    v, u = np.mgrid[0:size, 0:size] / size
    is_eye = np.hypot(u - 0.19, (v - 0.715)) < 0.075
    is_scalp = (v > 0.68) & (u > 0.2) & ~is_eye
    color *= (1 + find_folds(normal) * 0.30)[..., None]
    # The white of an eye is never really white.
    color = np.where((is_eye & (color.min(axis=2) > 0.35))[..., None], color * np.array((0.80, 0.77, 0.75), np.float32), color)
    color = np.where(is_scalp[..., None], np.array(HAIR, np.float32) / 255.0, color)
    # Short hairs, denser the farther you get from the hairline.
    line = Image.open(CACHE / "hairline.png").resize((size, size), Image.BICUBIC)
    inside = (np.asarray(line).astype(np.float32) / 255.0 - 0.5) * 0.04
    hairs = blur(np.random.default_rng(3).random((size, size)).astype(np.float32), 1.2)
    hairs = (hairs - hairs.mean()) / hairs.std()
    is_face = (v < 0.60) & ~((np.abs(np.abs(u - 0.5) - 0.255) < 0.045) & (np.abs(v - 0.36) < 0.065))
    cover = np.clip((inside + 0.008 + hairs * 0.0030) / 0.009, 0, 1) * is_face * 0.95
    color = color * (1 - cover[..., None]) + np.array(HAIR, np.float32) / 255.0 * cover[..., None]
    color *= np.where(is_eye, 1, get_sky("head", size, 0.60))[..., None]
    normal = np.where(is_scalp[..., None], np.array((0.5, 0.5, 1.0), np.float32), normal)
    rough = np.clip(0.66 - shine * 0.75, 0.34, 0.8)
    rough = np.where(is_scalp, 0.88, rough)
    rough = np.where(is_eye, 0.12, rough)
    return color, normal, rough, np.zeros_like(rough)


def to_jpeg(values, size, quality):
    image = Image.fromarray((np.clip(values, 0, 1) * 255).astype(np.uint8)).resize((size, size), Image.LANCZOS)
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

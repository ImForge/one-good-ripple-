"""Gives the player sharper pictures, a new outfit, and cloth and skin that shine right.

    pip install numpy pillow
    python3 tools/people/dress_player.py

Run it after "npm run build", which makes assets/people/player.glb with small, plain
pictures. This downloads the big originals again and puts these into that file:

  color   2048 dots wide, in new colors, with a little more shadow in every fold
  normal  the folds, plus a fine weave, so cloth looks like cloth up close
  rough   made from the original shine: dull cloth, smoother skin, shiny zipper

A .glb file is a list of facts (JSON) and one long block of bytes. Every picture is a
piece of that block, so new pictures mean writing the block again.
"""
import io
import json
import pathlib
import struct
import urllib.request

import numpy as np
from PIL import Image, ImageFilter

SOURCE = ("https://raw.githubusercontent.com/microsoft/Microsoft-Rocketbox/"
          "0943055db6ec570bcef9f2c8b41c9e5467c808f9/Assets/Avatars/Adults/Male_Adult_17/Textures/m022_%s.tga")
GLB = pathlib.Path(__file__).parents[2] / "assets/people/player.glb"
CACHE = pathlib.Path(".textures")

MAIN = (33, 36, 44)        # Sleeves, shoulders and hood: nearly black, a little blue.
PANEL = (92, 96, 104)      # Chest and back: gray.
STRIPE = (142, 36, 18)     # The stripe across: burnt orange.
JEANS = (0.60, 0.62, 0.74) # How much of each color the jeans keep.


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


def dress_body():
    color, normal, shine = load("body_color"), load("body_normal"), load("body_specular").max(axis=2)
    size = color.shape[0]
    v, u = np.mgrid[0:size, 0:size] / size
    high, low = color.max(axis=2), color.min(axis=2)
    vivid = (high - low) / np.maximum(high, 0.01)
    # The jacket lies in the middle of the picture, the sleeves left and right of it.
    jacket = (u > 0.32) & (u < 0.68) & (v < 0.80)
    zipper = (np.abs(u - 0.497) < 0.008) & (v > 0.41) & (v < 0.80)
    is_blue = (color[..., 2] > color[..., 0] * 1.9) & (vivid > 0.45) & ((v > 0.43) | jacket)
    is_gray = jacket & (vivid < 0.25) & (high > 0.36) & ~zipper
    is_stripe = jacket & (high < 0.24) & (((v > 0.20) & (v < 0.33)) | ((v > 0.47) & (v < 0.61)))
    is_jeans = (v < 0.455) & ((u < 0.315) | (u > 0.685))
    for mask, target, contrast in ((is_blue, MAIN, 0.8), (is_gray, PANEL, 1.15), (is_stripe, STRIPE, 0.5)):
        color = recolor(color, blur(mask.astype(np.float32), 1.0), target, contrast)
    color = np.where(is_jeans[..., None], color * np.array(JEANS, np.float32), color)

    is_skin = (v > 0.835) & ((u < 0.24) | (u > 0.76))
    is_shoe = (v > 0.70) & (((u > 0.20) & (u < 0.38)) | ((u > 0.62) & (u < 0.79))) & ~is_blue
    is_cloth = ~is_skin & ~is_shoe & ~zipper
    color *= (1 + find_folds(normal) * 0.55)[..., None]

    # A weave: threads over and under each other. Denim runs diagonally.
    threads = np.sin(u * size * 1.05) * np.sin(v * size * 1.05)
    denim = np.sin((u + v) * size * 0.9)
    weave = np.where(is_jeans, denim, threads) * is_cloth
    normal = normal.copy()
    normal[..., 0] += weave * 0.030
    normal[..., 1] += np.roll(weave, 2, 0) * 0.030
    color *= (1 + weave * 0.05)[..., None]

    rough = np.where(is_jeans, 0.82, 0.90) - shine * 0.9
    rough = np.where(is_stripe, 0.62, rough)
    rough = np.where(is_skin, 0.62 - shine * 0.7, rough)
    rough = np.where(is_shoe, 0.55 - shine * 0.5, rough)
    rough = np.where(zipper, 0.32, rough)
    return color, normal, rough, zipper * 0.9


def dress_head():
    color, normal, shine = load("head_color"), load("head_normal"), load("head_specular").max(axis=2)
    size = color.shape[0]
    v, u = np.mgrid[0:size, 0:size] / size
    is_eye = np.hypot(u - 0.19, (v - 0.715)) < 0.075
    is_cap = (v < 0.28) & ((u < 0.31) | (u > 0.67)) | (v > 0.68) & (u > 0.2) & ~is_eye
    color *= (1 + find_folds(normal) * 0.30)[..., None]
    # The white of an eye is never really white.
    color = np.where((is_eye & (color.min(axis=2) > 0.35))[..., None], color * np.array((0.80, 0.77, 0.75), np.float32), color)
    weave = np.sin(u * size * 1.05) * np.sin(v * size * 1.05) * is_cap
    normal = normal.copy()
    normal[..., 0] += weave * 0.03
    rough = np.clip(0.66 - shine * 0.75, 0.34, 0.8)
    rough = np.where(is_cap, 0.88, rough)
    rough = np.where(is_eye, 0.12, rough)
    return color, normal, rough, np.zeros_like(rough)


def to_jpeg(values, size, quality):
    image = Image.fromarray((np.clip(values, 0, 1) * 255).astype(np.uint8)).resize((size, size), Image.LANCZOS)
    out = io.BytesIO()
    image.save(out, "JPEG", quality=quality, subsampling=0)
    return out.getvalue()


def main():
    data = GLB.read_bytes()
    length = struct.unpack("<I", data[12:16])[0]
    facts = json.loads(data[20:20 + length])
    block = data[28 + length:]
    pieces = []
    for view in facts["bufferViews"]:
        start = view.get("byteOffset", 0)
        pieces.append(block[start:start + view["byteLength"]])
    numbers = {image["name"]: i for i, image in enumerate(facts["images"])}

    def put(name, picture):
        if name not in numbers:
            numbers[name] = len(facts["images"])
            facts["images"].append({"name": name, "mimeType": "image/jpeg", "bufferView": len(pieces)})
            facts["bufferViews"].append({"buffer": 0})
            pieces.append(b"")
            facts["textures"].append({"source": numbers[name]})
        pieces[facts["images"][numbers[name]]["bufferView"]] = picture
        return next(i for i, texture in enumerate(facts["textures"]) if texture["source"] == numbers[name])

    for part, (color, normal, rough, metal) in (("body", dress_body()), ("head", dress_head())):
        put(part + "_color", to_jpeg(color, 2048, 90))
        put(part + "_normal", to_jpeg(normal, 2048 if part == "body" else 1024, 92))
        # glTF keeps roughness in green and metal in blue.
        surface = put(part + "_rough", to_jpeg(np.dstack([np.ones_like(rough), rough, metal]), 1024, 90))
        material = next(m for m in facts["materials"] if m["name"] == part)
        material["pbrMetallicRoughness"].update(metallicFactor=1, roughnessFactor=1, metallicRoughnessTexture={"index": surface})

    block = b""
    for view, piece in zip(facts["bufferViews"], pieces):
        block += b"\0" * (-len(block) % 4)
        view["byteOffset"], view["byteLength"] = len(block), len(piece)
        block += piece
    block += b"\0" * (-len(block) % 4)
    facts["buffers"][0]["byteLength"] = len(block)
    text = json.dumps(facts, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    GLB.write_bytes(struct.pack("<4sII", b"glTF", 2, 28 + len(text) + len(block))
                    + struct.pack("<I4s", len(text), b"JSON") + text
                    + struct.pack("<I4s", len(block), b"BIN\0") + block)
    print(GLB, round(GLB.stat().st_size / 1e6, 1), "MB")


main()

"""Draws every surface texture in the game, using only math.

Run:  pip install numpy pillow
      python make_textures.py

Each surface gets two images that repeat without a visible seam:
    name_color.png    the color, with roughness (how dull it is) stored as transparency
    name_normal.png   the bumps, stored as directions, so light reacts to them
"""

from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

SIZE = 1024
OUT = Path(__file__).parent.parent / "assets" / "textures"
rng = np.random.default_rng(7)
Y, X = np.mgrid[0:SIZE, 0:SIZE] / SIZE


def noise(scale, sharpness=2.0):
    """Cloudy noise from 0 to 1 that wraps around at the edges.

    A bigger scale gives finer detail. Building it from waves is what makes it wrap.
    """
    f = np.fft.fftfreq(SIZE) * SIZE
    radius = np.hypot(*np.meshgrid(f, f))
    strength = np.where(radius > 0, 1.0 / (1.0 + (radius / scale) ** sharpness), 0)
    waves = np.fft.fft2(rng.standard_normal((SIZE, SIZE))) * strength
    n = np.real(np.fft.ifft2(waves))
    low, high = np.percentile(n, [0.5, 99.5])
    return np.clip((n - low) / (high - low), 0, 1)


def step(low, high, v):
    t = np.clip((v - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    a, b = np.asarray(a, float), np.asarray(b, float)
    t = t[..., None] if np.ndim(t) == 2 else t
    return a * (1 - t) + b * t


def grid(columns, rows, shift=0.0, gap=0.02, bevel=0.03):
    """A wall of blocks. Returns how solid each pixel is (0 in the gaps) and a random value per block."""
    v = Y * rows
    row = np.floor(v).astype(int)
    u = X * columns + (row % 2) * shift
    column = np.floor(u).astype(int) % columns
    fu, fv = u % 1, v % 1
    # Distance to the block's edge, in units of block height, so gaps are even.
    aspect = rows / columns
    edge = np.minimum(np.minimum(fu, 1 - fu) * aspect, np.minimum(fv, 1 - fv))
    value = rng.random((rows, columns))[row % rows, column]
    return step(gap, gap + bevel, edge), value


def save(name, color, height, rough, strength):
    """Writes both images. "strength" is how deep the bumps look."""
    color = np.clip(color, 0, 1)
    if np.ndim(rough) == 0:
        rough = np.full((SIZE, SIZE), rough)
    rgba = np.dstack([color, np.clip(rough, 0.02, 1)])
    Image.fromarray((rgba * 255).astype(np.uint8), "RGBA").save(OUT / f"{name}_color.png", optimize=True)
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    n = np.dstack([-dx, dy, np.ones_like(dx)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8)).save(OUT / f"{name}_normal.png", optimize=True)
    print(name)


def brick():
    # Kept nearly gray: the game multiplies in each building's own color.
    solid, value = grid(8, 24, 0.5, 0.05, 0.10)
    fine, broad = noise(180, 1.4), noise(6)
    tone = 0.72 + 0.34 * (value - 0.5) + 0.22 * (fine - 0.5) + 0.12 * (broad - 0.5)
    color = mix(np.full((SIZE, SIZE, 3), 0.62) * (0.85 + 0.3 * fine[..., None]), np.dstack([tone] * 3), solid)
    save("brick", color, solid * (0.8 + 0.2 * value) + 0.18 * fine, 0.88 - 0.08 * solid, 5)


def stone():
    solid, value = grid(4, 8, 0.5, 0.012, 0.025)
    fine, broad = noise(150, 1.3), noise(5)
    tone = 0.86 + 0.08 * (value - 0.5) + 0.12 * (fine - 0.5) + 0.12 * (broad - 0.5)
    tone *= 0.75 + 0.25 * solid
    save("stone", np.dstack([tone] * 3), solid + 0.10 * fine, 0.85, 4)


def pavement():
    solid, value = grid(2, 2, 0.0, 0.006, 0.006)
    fine, broad, speck = noise(260, 1.0), noise(5), noise(400, 0.6)
    tone = 0.56 + 0.07 * (value - 0.5) + 0.14 * (fine - 0.5) + 0.14 * (broad - 0.5) - 0.10 * step(0.8, 0.95, speck)
    gum = np.zeros((SIZE, SIZE))
    for _ in range(26):  # Old chewing gum, on every New York sidewalk.
        x, y, r = rng.random(), rng.random(), rng.uniform(0.004, 0.009)
        gum = np.maximum(gum, step(r, r * 0.6, np.hypot((X - x + .5) % 1 - .5, (Y - y + .5) % 1 - .5)))
    tone = tone * (0.55 + 0.45 * solid) * (1 - 0.35 * gum)
    save("pavement", np.dstack([tone, tone * 0.985, tone * 0.95]), solid + 0.10 * fine, 0.9 - 0.15 * gum, 3)


def pavers():
    """Six-sided paving stones, as in New York's parks."""
    columns, rows = 8, 14
    best, second, who = np.full((SIZE, SIZE), 9.0), np.full((SIZE, SIZE), 9.0), np.zeros((SIZE, SIZE))
    values = rng.random((rows, columns))
    for r in range(rows):
        for c in range(columns):
            cx, cy = (c + (r % 2) * 0.5 + 0.25) / columns, (r + 0.5) / rows
            dx, dy = ((X - cx + .5) % 1 - .5) * columns, ((Y - cy + .5) % 1 - .5) * rows * 0.866
            d = np.maximum(np.abs(dx), np.abs(dx) * 0.5 + np.abs(dy) * 0.866)
            closer = d < best
            second = np.where(closer, best, np.minimum(second, d))
            who = np.where(closer, values[r, c], who)
            best = np.where(closer, d, best)
    solid = step(0.0, 0.05, second - best - 0.02)
    fine, broad = noise(220, 1.1), noise(5)
    tone = 0.50 + 0.10 * (who - 0.5) + 0.14 * (fine - 0.5) + 0.12 * (broad - 0.5)
    tone *= 0.6 + 0.4 * solid
    save("pavers", np.dstack([tone, tone * 0.97, tone * 0.91]), solid + 0.12 * fine, 0.9, 4)


def asphalt():
    grit, fine, broad = noise(500, 0.4), noise(200, 1.0), noise(4)
    tone = 0.20 + 0.16 * (grit - 0.5) + 0.05 * (fine - 0.5) + 0.07 * (broad - 0.5)
    # Thin cracks: where two noise fields cross their middle value.
    bend = noise(9)
    crack = step(0.006, 0.001, np.abs(bend - 0.5)) * step(0.55, 0.7, noise(5))
    tone *= 1 - 0.55 * crack
    save("asphalt", np.dstack([tone, tone, tone * 1.04]), grit * 0.5 - crack, 0.88 - 0.1 * step(0.6, 0.9, broad), 3)


def grass():
    blades, fine, broad = noise(330, 0.8), noise(90, 1.2), noise(5)
    t = 0.5 * blades + 0.3 * fine + 0.2 * broad
    color = mix((0.10, 0.17, 0.05), (0.36, 0.47, 0.17), t)
    color = mix(color, (0.42, 0.38, 0.22), 0.45 * step(0.62, 0.9, broad))
    save("grass", color, blades, 0.95, 5)


def roof():
    solid, value = grid(1, 4, 0.0, 0.004, 0.01)
    fine, broad = noise(350, 0.7), noise(5)
    tone = 0.34 + 0.05 * (value - 0.5) + 0.12 * (fine - 0.5) + 0.14 * (broad - 0.5)
    save("roof", np.dstack([tone] * 3) * (0.8 + 0.2 * solid)[..., None], solid + fine * 0.3, 0.92, 2)


def wood():
    boards = 8
    row = np.floor(Y * boards).astype(int)
    offset = rng.random(boards)[row]
    solid = step(0.0, 0.02, np.minimum(Y * boards % 1, 1 - Y * boards % 1))
    along = (X + offset) % 1
    ends = step(0.0, 0.0025, np.minimum(along, 1 - along))
    solid = solid * ends
    # Wood grain is noise stretched along the board.
    f = np.fft.fftfreq(SIZE) * SIZE
    fx, fy = np.meshgrid(f, f)
    waves = np.fft.fft2(rng.standard_normal((SIZE, SIZE))) / (1 + (np.hypot(fx * 14, fy) / 60) ** 1.8)
    grain = np.real(np.fft.ifft2(waves))
    grain = np.clip((grain - grain.min()) / np.ptp(grain), 0, 1)
    tone = 0.55 + 0.35 * (rng.random(boards)[row] - 0.5) + 1.1 * (grain - 0.5)
    color = mix((0.20, 0.10, 0.05), (0.60, 0.38, 0.20), np.clip(tone, 0, 1)) * (0.5 + 0.5 * solid)[..., None]
    save("wood", color, solid + 0.2 * grain, 0.42 + 0.2 * grain, 2)


def plaster():
    fine, broad = noise(120, 1.2), noise(5)
    tone = 0.93 + 0.03 * (fine - 0.5) + 0.05 * (broad - 0.5)
    save("plaster", np.dstack([tone] * 3), fine, 0.9, 0.5)


def tile():
    """Small black and white floor tiles, as in old apartment lobbies."""
    solid, value = grid(16, 16, 0.0, 0.04, 0.05)
    dark = ((np.floor(X * 16) % 4 == 1) & (np.floor(Y * 16) % 4 == 1)).astype(float)
    broad = noise(6)
    tone = (0.84 - 0.70 * dark) * (0.93 + 0.1 * value) * (0.9 + 0.12 * broad)
    color = mix(np.full((SIZE, SIZE, 3), 0.42), np.dstack([tone, tone * 0.98, tone * 0.93]), solid)
    save("tile", color, solid, 0.85 - 0.6 * solid, 3)


def bark():
    f = np.fft.fftfreq(SIZE) * SIZE
    fx, fy = np.meshgrid(f, f)
    waves = np.fft.fft2(rng.standard_normal((SIZE, SIZE))) / (1 + (np.hypot(fx, fy * 5) / 30) ** 1.8)
    ridge = np.real(np.fft.ifft2(waves))
    ridge = 1 - np.abs((ridge - ridge.mean()) / ridge.std()).clip(0, 2) / 2
    color = mix((0.36, 0.31, 0.26), (0.13, 0.10, 0.08), ridge ** 2)
    save("bark", color, 1 - ridge, 0.95, 5)


def leaves():
    """A clump of leaves on a see-through background, for the tree cards."""
    big = Image.new("RGBA", (SIZE * 2, SIZE * 2), (70, 98, 36, 0))
    draw = ImageDraw.Draw(big)
    for i in range(430):
        r = SIZE * 0.86 * rng.random() ** 0.6
        a = rng.random() * 6.283
        cx, cy = SIZE + np.cos(a) * r, SIZE + np.sin(a) * r
        length, turn = rng.uniform(75, 125), rng.random() * 6.283
        light = 0.45 + 0.55 * i / 430 * rng.uniform(0.8, 1.1)
        shade = tuple(int(c * light) for c in (118 + rng.integers(-14, 20), 158, 58)) + (255,)
        t = np.linspace(0, np.pi, 9)
        outline = np.concatenate([
            np.stack([np.cos(t) * length / 2, np.sin(t) ** 1.4 * length * 0.27], 1),
            np.stack([-np.cos(t) * length / 2, -np.sin(t) ** 1.4 * length * 0.27], 1)])
        c, s = np.cos(turn), np.sin(turn)
        points = [(cx + x * c - y * s, cy + x * s + y * c) for x, y in outline]
        draw.polygon(points, fill=shade)
        vein = tuple(int(v * 1.18) if v < 210 else v for v in shade[:3]) + (255,)
        draw.line([points[0], points[len(points) // 2]], fill=vein, width=4)
    big.resize((SIZE // 2, SIZE // 2), Image.LANCZOS).save(OUT / "leaves.png", optimize=True)
    print("leaves")


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for make in (brick, stone, pavement, pavers, asphalt, grass, roof, wood, plaster, tile, bark, leaves):
        make()

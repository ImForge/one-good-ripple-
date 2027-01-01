"""Paints the bare rock of Ripple Pass: one picture for its color, one for its bumps.

    python3 tools/mountain/make_rock.py

Needs numpy and Pillow. Both pictures repeat without a visible edge.
"""
import pathlib

import numpy as np
from PIL import Image

SIZE = 1024
OUT = pathlib.Path(__file__).parents[2] / "assets" / "textures"
dice = np.random.default_rng(12)
fy, fx = np.meshgrid(np.fft.fftfreq(SIZE) * SIZE, np.fft.fftfreq(SIZE) * SIZE, indexing="ij")


def clouds(scale, rough, stretch=1.0):
    """Soft random hills. They are made of waves that fit the picture, so it repeats."""
    far = np.sqrt((fx * stretch) ** 2 + (fy / stretch) ** 2)
    power = np.where(far > 0, 1 / (1 + (far / scale) ** 2) ** rough, 0)
    hills = np.fft.ifft2(np.fft.fft2(dice.standard_normal((SIZE, SIZE))) * power).real
    return hills / hills.std()


# Folding the hills at zero makes sharp cracks and ridges.
cracks = -np.abs(clouds(5, 1.15, 1.25)) * 0.9 - np.abs(clouds(13, 1.1)) * 0.45
ledges = clouds(7, 1.3, 0.55)
ledges = np.round(ledges * 2.5) / 2.5 * 0.35 + ledges * 0.25
height = cracks + ledges + clouds(60, 0.9) * 0.10
height = (height - height.mean()) / height.std()

slope_x = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 3.2
slope_y = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 3.2
normal = np.dstack([-slope_x, slope_y, np.ones_like(height)])
normal /= np.linalg.norm(normal, axis=2, keepdims=True)
Image.fromarray(((normal * 0.5 + 0.5) * 255).astype("uint8")).save(OUT / "rock_normal.png", optimize=True)

light = np.clip(0.60 + 0.13 * height + 0.05 * clouds(40, 0.8), 0.12, 1)[..., None]
warm = np.clip(0.5 + 0.22 * clouds(4, 1.4), 0, 1)[..., None]
color = light * (np.array([0.94, 0.97, 1.0]) * (1 - warm) + np.array([1.0, 0.95, 0.88]) * warm)
rough = np.clip(0.88 - 0.05 * height, 0.6, 1)[..., None]
Image.fromarray((np.dstack([color, rough]) * 255).astype("uint8")).save(OUT / "rock_color.png", optimize=True)

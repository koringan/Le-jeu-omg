"""Génère les textures d'effets de SISYPHUS (PNG RGBA).

Usage : python3 tools/generate_effect_textures.py SISYPHUS_V9_2/assets/textures
- fx_dust.png : planche 2 × 2 de volutes de poussière (blanc cassé, alpha doux).
"""
import os
import sys

import numpy as np
from PIL import Image


def noise(size, cells, rng):
    grid = rng.random((cells + 1, cells + 1)).astype(np.float32)
    p = np.linspace(0, cells, size, endpoint=False, dtype=np.float32)
    i = p.astype(int)
    f = p - i
    f = f * f * (3 - 2 * f)
    top = grid[i][:, i] * (1 - f) + grid[i][:, i + 1] * f
    low = grid[i + 1][:, i] * (1 - f) + grid[i + 1][:, i + 1] * f
    return top * (1 - f[:, None]) + low * f[:, None]


def fbm(size, cells, rng):
    return sum(noise(size, cells * 2 ** k, rng) * 0.5 ** (k + 1) for k in range(5)) / 0.97


def puff(size, rng):
    y, x = np.mgrid[0:size, 0:size].astype(np.float32) / size * 2 - 1
    # Contour gonflé par le bruit : une volute, pas un disque.
    r = np.sqrt(x * x + y * y) + (fbm(size, 4, rng) - 0.5) * 0.75
    body = np.clip((0.78 - r) / 0.62, 0, 1)
    body = body * body * (3 - 2 * body)
    alpha = body * np.clip(0.35 + 1.1 * fbm(size, 5, rng), 0, 1)
    alpha *= np.clip((1 - np.maximum(abs(x), abs(y))) * 8, 0, 1)
    # Dessus plus clair que le dessous.
    tone = np.clip(0.86 - 0.14 * y + (fbm(size, 6, rng) - 0.5) * 0.3, 0, 1)
    out = np.empty((size, size, 4), np.uint8)
    out[..., :3] = (tone * 255)[..., None]
    out[..., 3] = alpha * 255
    return out


if __name__ == "__main__":
    rng = np.random.default_rng(16)
    cells = [puff(256, rng) for _ in range(4)]
    sheet = np.vstack([np.hstack(cells[:2]), np.hstack(cells[2:])])
    Image.fromarray(sheet, "RGBA").save(os.path.join(sys.argv[1], "fx_dust.png"))
    print("ok")

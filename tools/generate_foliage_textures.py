"""Génère les textures de végétation de SISYPHUS (PNG RGBA, alpha découpé).

Usage : python3 tools/generate_foliage_textures.py SISYPHUS_V9_2/assets/textures

- foliage_olive_leaves.png : planche 2 × 2 de rameaux, tiges en bas, pointes en haut :
  olivier, olivier touffu / cyprès, lentisque (voir les cases dans scripts/vegetation.gd).
- foliage_grass_tuft.png : planche 4 × 2 de touffes : trois herbes sèches, folle avoine /
  coquelicots, thym, asphodèle, camomille (cases choisies dans shaders/foliage.gdshader).

Tout est dessiné en grand puis réduit : les feuilles gardent des bords nets, et la
teinte par biome est appliquée dans le shader.
"""
import math
import os
import random
import sys

from PIL import Image, ImageDraw

SCALE = 3  # suréchantillonnage


def shade(color, k):
    return tuple(max(0, min(255, int(c * k))) for c in color) + (255,)


def leaf(d, x, y, angle, length, width, color, rib=None):
    """Feuille lancéolée qui part de (x, y) dans la direction angle (0 = vers le haut)."""
    dx, dy = math.sin(angle), -math.cos(angle)
    nx, ny = -dy, dx
    left, right = [], []
    for i in range(9):
        t = i / 8
        w = width * 0.5 * math.sin(math.pi * min(1.0, t * 0.94 + 0.03)) ** 0.8
        px, py = x + dx * length * t, y + dy * length * t
        left.append((px + nx * w, py + ny * w))
        right.append((px - nx * w, py - ny * w))
    d.polygon(left + right[::-1], fill=color)
    if rib:
        d.line([(x, y), (x + dx * length * 0.9, y + dy * length * 0.9)], fill=rib, width=max(1, int(width * 0.12)))


def stem(d, x, y, angle, length, bend, width, color, steps=14):
    """Tige courbe ; renvoie les points (x, y, angle, t)."""
    points = [(x, y, angle, 0.0)]
    for i in range(steps):
        t = (i + 1) / steps
        a = angle + bend * t
        nx, ny = x + math.sin(a) * length / steps, y - math.cos(a) * length / steps
        d.line([(x, y), (nx, ny)], fill=color, width=max(1, int(width * (1 - 0.7 * t))))
        x, y = nx, ny
        points.append((x, y, a, t))
    return points


def olive(d, s, rnd, twigs, density):
    base = (s * 0.5, s * 0.97)
    order = list(range(twigs))
    rnd.shuffle(order)
    for k in order:
        spread = (k / max(1, twigs - 1) - 0.5) * 2.0
        length = s * rnd.uniform(0.66, 0.86) * (1 - 0.22 * abs(spread))
        depth = rnd.uniform(0.62, 1.0)
        pts = stem(d, base[0] + spread * s * 0.05, base[1], spread * 0.72, length, rnd.uniform(-0.3, 0.3) + spread * 0.25, s * 0.012, shade((104, 92, 74), depth), density)
        for (x, y, a, t) in pts[2:]:
            for side in (-1, 1):
                ang = a + side * rnd.uniform(0.45, 0.95)
                size = s * rnd.uniform(0.085, 0.125) * (1 - 0.35 * t)
                # Dessus vert sourd, revers argenté : ce qui fait scintiller l'olivier.
                color = (172, 182, 158) if rnd.random() < 0.32 else (112, 126, 88)
                k2 = depth * rnd.uniform(0.82, 1.12)
                leaf(d, x, y, ang, size, size * rnd.uniform(0.2, 0.27), shade(color, k2), shade(color, k2 * 1.14))
        x, y, a, _ = pts[-1]
        leaf(d, x, y, a, s * 0.1, s * 0.022, shade((136, 150, 108), depth))


def cypress(d, s, rnd):
    base = (s * 0.5, s * 0.98)
    for k in range(24):
        spread = rnd.uniform(-1, 1)
        depth = rnd.uniform(0.68, 1.05)
        length = s * rnd.uniform(0.6, 0.92) * (1 - 0.25 * abs(spread))
        pts = stem(d, base[0] + spread * s * 0.24, base[1], spread * 0.42, length, -spread * 0.34, s * 0.014, shade((58, 70, 44), depth), 20)
        for (x, y, a, t) in pts[1:]:
            for side in (-1, 1):
                size = s * rnd.uniform(0.07, 0.115) * (1 - 0.5 * t)
                color = shade((96, 114, 76), depth * rnd.uniform(0.8, 1.2))
                leaf(d, x, y, a + side * rnd.uniform(0.25, 0.6), size, size * 0.34, color)


def lentisk(d, s, rnd):
    base = (s * 0.5, s * 0.97)
    for k in range(20):
        spread = rnd.uniform(-1, 1)
        depth = rnd.uniform(0.58, 1.05)
        length = s * rnd.uniform(0.55, 0.86) * (1 - 0.2 * abs(spread))
        pts = stem(d, base[0], base[1], spread * 0.95, length, spread * 0.1, s * 0.011, shade((96, 74, 56), depth), 11)
        for (x, y, a, t) in pts[2:]:
            for side in (-1, 1):
                size = s * rnd.uniform(0.075, 0.11)
                color = (146, 150, 98) if rnd.random() < 0.25 else (104, 118, 78)
                k2 = depth * rnd.uniform(0.85, 1.15)
                leaf(d, x, y, a + side * rnd.uniform(0.6, 1.1), size, size * 0.42, shade(color, k2), shade(color, k2 * 1.16))


def blade(d, x, base, height, bend, width, dark, light):
    """Brin en fuseau, plus sombre au pied, clair à la pointe."""
    prev = (x, base)
    for i in range(1, 15):
        t = i / 14
        p = (x + bend * t * t, base - height * (t - 0.12 * abs(bend) / max(height, 1) * t * t))
        c = tuple(int(dark[j] + (light[j] - dark[j]) * min(1.0, t * 1.35)) for j in range(3)) + (255,)
        d.line([prev, p], fill=c, width=max(2, int(width * (1 - t * 0.8))))
        prev = p
    return prev


DARK, STRAW, GREEN = (128, 116, 80), (222, 208, 168), (160, 160, 104)


def grass(d, s, rnd, count, tall, seeds):
    for _ in range(count):
        off = rnd.gauss(0, 0.13)
        x = s * (0.5 + max(-0.3, min(0.3, off)))
        k = rnd.uniform(0.75, 1.06)
        tip = GREEN if rnd.random() < 0.18 else STRAW
        end = blade(d, x, s * 0.99, s * rnd.uniform(0.35, tall), off * s * rnd.uniform(0.6, 1.9), s * rnd.uniform(0.014, 0.024), shade(DARK, k)[:3], shade(tip, k)[:3])
        if rnd.random() < seeds:
            for j in range(7):
                leaf(d, end[0] - off * j * s * 0.02, end[1] + j * s * 0.017, (0.45 if j % 2 else -0.45) + off, s * 0.045, s * 0.013, shade((206, 184, 134), k))


STALK_D, STALK_L = (74, 88, 48), (128, 142, 84)


def flowers(d, s, rnd, kind):
    if kind == "thyme":
        for _ in range(46):
            off = rnd.uniform(-1, 1)
            h = s * rnd.uniform(0.3, 0.6) * (1 - 0.35 * abs(off))
            x0 = s * (0.5 + off * 0.17)
            end = blade(d, x0, s * 0.99, h, off * s * 0.2, s * 0.012, STALK_D, (112, 120, 88))
            for j in range(11):
                c = (150, 116, 168) if rnd.random() < 0.6 else (182, 150, 194)
                x, y = end[0] + rnd.uniform(-1, 1) * s * 0.022, end[1] + j * s * 0.014
                r = s * rnd.uniform(0.008, 0.014)
                d.ellipse([x - r, y - r, x + r, y + r], fill=shade(c, rnd.uniform(0.75, 1.1)))
        return
    for _ in range(26):
        off = rnd.gauss(0, 0.14)
        blade(d, s * (0.5 + off * 0.8), s * 0.99, s * rnd.uniform(0.2, 0.42), off * s * 1.2, s * 0.018, STALK_D, STALK_L)
    count = {"poppy": 7, "asphodel": 4, "daisy": 15}[kind]
    for i in range(count):
        off = ((i + 0.5) / count - 0.5) * 2 + rnd.uniform(-0.1, 0.1)
        h = s * (rnd.uniform(0.72, 0.92) if kind == "asphodel" else rnd.uniform(0.42, 0.8))
        x, y = blade(d, s * (0.5 + off * 0.12), s * 0.99, h, off * s * 0.27, s * 0.018, STALK_D, STALK_L)
        if kind == "poppy":
            r = s * rnd.uniform(0.024, 0.038)
            k = rnd.uniform(0.85, 1.1)
            for px, py, m in ((-0.5, 0.1, 0.82), (0.5, 0.1, 0.9), (0, -0.35, 1.0), (0, 0.4, 1.08)):
                d.ellipse([x + (px - 0.8) * r, y + (py - 0.65) * r, x + (px + 0.8) * r, y + (py + 0.65) * r], fill=shade((182, 58, 40), k * m))
            d.ellipse([x - r * 0.24, y - r * 0.2, x + r * 0.24, y + r * 0.2], fill=(44, 30, 34, 255))
        elif kind == "asphodel":
            for j in range(22):
                a = rnd.uniform(-1.2, 1.2)
                yy = y + j * s * 0.0135
                leaf(d, x, yy, a, s * rnd.uniform(0.03, 0.05), s * 0.018, shade((236, 226, 214), rnd.uniform(0.82, 1.05)))
        else:
            r = s * rnd.uniform(0.026, 0.036)
            for j in range(10):
                leaf(d, x, y, j * math.tau / 10, r, r * 0.55, shade((240, 236, 220), rnd.uniform(0.88, 1.03)))
            d.ellipse([x - r * 0.4, y - r * 0.4, x + r * 0.4, y + r * 0.4], fill=(214, 168, 56, 255))


def sheet(path, cell, cols, painters, seed):
    rows = (len(painters) + cols - 1) // cols
    out = Image.new("RGBA", (cell * cols, cell * rows), (0, 0, 0, 0))
    pad = cell // 32  # marge transparente : les mipmaps ne débordent pas d'une case à l'autre
    inner = cell - 2 * pad
    for i, paint in enumerate(painters):
        big = Image.new("RGBA", (inner * SCALE, inner * SCALE), (0, 0, 0, 0))
        paint(ImageDraw.Draw(big), inner * SCALE, random.Random(seed + i))
        # Réduction en alpha prémultiplié : pas de liseré noir au bord des feuilles.
        small = big.convert("RGBa").resize((inner, inner), Image.LANCZOS).convert("RGBA")
        out.paste(small, ((i % cols) * cell + pad, (i // cols) * cell + pad))
    out.save(path)


if __name__ == "__main__":
    target = sys.argv[1]
    os.makedirs(target, exist_ok=True)
    sheet(os.path.join(target, "foliage_olive_leaves.png"), 512, 2, [
        lambda d, s, r: olive(d, s, r, 9, 17),
        lambda d, s, r: olive(d, s, r, 14, 18),
        cypress,
        lentisk,
    ], 7)
    sheet(os.path.join(target, "foliage_grass_tuft.png"), 256, 4, [
        lambda d, s, r: grass(d, s, r, 70, 0.9, 0.0),
        lambda d, s, r: grass(d, s, r, 85, 0.75, 0.05),
        lambda d, s, r: grass(d, s, r, 55, 0.95, 0.12),
        lambda d, s, r: grass(d, s, r, 42, 0.92, 0.6),
        lambda d, s, r: flowers(d, s, r, "poppy"),
        lambda d, s, r: flowers(d, s, r, "thyme"),
        lambda d, s, r: flowers(d, s, r, "asphodel"),
        lambda d, s, r: flowers(d, s, r, "daisy"),
    ], 21)
    print("ok")

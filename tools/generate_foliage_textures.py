"""Génère les textures de végétation de SISYPHUS (PNG RGBA, alpha découpé).

Usage : python3 tools/generate_foliage_textures.py SISYPHUS_V9_2/assets/textures
- foliage_olive_leaves.png : bouquet de feuilles lancéolées d'olivier (vert sombre / revers argenté).
- foliage_grass_tuft.png  : touffe d'herbes sèches, brins fins et courbés.
Les couleurs sont proches du blanc-gris pour être teintées par biome dans le shader.
"""
import math, random, sys, os
from PIL import Image, ImageDraw, ImageFilter

def leaves(path, size=512, count=1100, seed=7):
    rnd = random.Random(seed)
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    cx = cy = size / 2
    for _ in range(count):
        # Répartition en dôme : plus dense au centre, bord irrégulier.
        r = (rnd.random() ** 0.7) * size * 0.46
        a = rnd.random() * math.tau
        x = cx + math.cos(a) * r
        y = cy + math.sin(a) * r * 0.85
        length = rnd.uniform(22, 40)
        width = length * rnd.uniform(0.16, 0.24)
        ang = rnd.random() * math.tau
        silver = rnd.random() < 0.35
        base = rnd.uniform(0.55, 0.85)
        if silver:
            col = (int(205 * base + 30), int(215 * base + 30), int(195 * base + 25), 255)
        else:
            col = (int(150 * base), int(175 * base), int(120 * base), 255)
        pts = []
        for i in range(14):
            t = i / 13 * math.tau
            px = math.cos(t) * length / 2
            py = math.sin(t) * width / 2 * (1 - 0.35 * math.cos(t))
            pts.append((x + px * math.cos(ang) - py * math.sin(ang), y + px * math.sin(ang) + py * math.cos(ang)))
        d.polygon(pts, fill=col)
    # Petites tiges sombres pour structurer le bouquet.
    for _ in range(14):
        a = rnd.random() * math.tau
        r = rnd.uniform(0.08, 0.2) * size
        d.line([(cx, cy + size * 0.05), (cx + math.cos(a) * r, cy + math.sin(a) * r * 0.8)], fill=(70, 62, 50, 255), width=2)
    img.save(path)

def grass(path, w=256, h=256, count=110, seed=11):
    rnd = random.Random(seed)
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    for _ in range(count):
        x0 = rnd.uniform(w * 0.2, w * 0.8)
        height = rnd.uniform(0.45, 0.97) * h
        bend = rnd.uniform(-0.35, 0.35) * w
        width = rnd.uniform(2.0, 4.5)
        tone = rnd.uniform(0.6, 1.0)
        col = (int(225 * tone), int(215 * tone), int(170 * tone), 255)
        segs = 12
        prev = (x0, h - 1)
        for i in range(1, segs + 1):
            t = i / segs
            x = x0 + bend * t * t
            y = h - 1 - height * t
            d.line([prev, (x, y)], fill=col, width=max(1, int(round(width * (1 - t * 0.85)))))
            prev = (x, y)
    img.save(path)

if __name__ == "__main__":
    out = sys.argv[1]
    os.makedirs(out, exist_ok=True)
    leaves(os.path.join(out, "foliage_olive_leaves.png"))
    grass(os.path.join(out, "foliage_grass_tuft.png"))
    print("ok")

"""Sphère céleste d'Atlas : bronze bleui, constellations d'or, cercles du ciel (équateur, tropiques, zodiaque)."""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
import sdf

# Ascension droite (heures), déclinaison (degrés) : étoiles brillantes, à peu près à leur vraie place.
FIGURES = {
    "Orion": ([(5.92, 7.4), (5.42, 6.3), (5.53, -0.3), (5.60, -1.2), (5.68, -1.9), (5.80, -9.7), (5.24, -8.2)],
              [(0, 1), (0, 4), (1, 2), (2, 3), (3, 4), (4, 5), (2, 6), (5, 6)]),
    "Grande Ourse": ([(11.06, 61.8), (11.03, 56.4), (11.90, 53.7), (12.26, 57.0), (12.90, 56.0), (13.40, 54.9), (13.79, 49.3)],
                     [(0, 1), (1, 2), (2, 3), (3, 0), (3, 4), (4, 5), (5, 6)]),
    "Cassiopee": ([(0.15, 59.1), (0.68, 56.5), (0.95, 60.7), (1.43, 60.2), (1.91, 63.7)], [(0, 1), (1, 2), (2, 3), (3, 4)]),
    "Lion": ([(10.14, 12.0), (10.12, 16.8), (10.33, 19.8), (10.28, 23.4), (9.76, 23.8), (11.24, 20.5), (11.82, 14.6), (11.24, 15.4)],
             [(0, 1), (1, 2), (2, 3), (3, 4), (2, 5), (5, 6), (6, 7), (7, 0)]),
    "Scorpion": ([(16.09, -19.8), (16.00, -22.6), (15.98, -26.1), (16.35, -25.6), (16.49, -26.4), (16.60, -28.2), (16.84, -34.3), (16.90, -42.4),
                  (17.20, -43.2), (17.62, -43.0), (17.56, -37.1)], [(0, 1), (1, 2), (1, 3), (3, 4), (4, 5), (5, 6), (6, 7), (7, 8), (8, 9), (9, 10)]),
    "Taureau": ([(4.60, 16.5), (4.48, 15.9), (4.33, 15.6), (4.38, 17.5), (4.48, 19.2), (5.44, 28.6), (5.63, 21.1), (3.79, 24.1)],
                [(0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (0, 6), (2, 7)]),
    "Gemeaux": ([(7.58, 31.9), (7.76, 28.0), (6.73, 25.1), (6.38, 22.5), (6.63, 16.4), (7.34, 22.0)], [(0, 1), (0, 2), (2, 3), (1, 5), (5, 4)]),
    "Cygne": ([(20.69, 45.3), (20.37, 40.3), (19.94, 35.1), (19.51, 28.0), (20.77, 34.0), (19.75, 45.1)], [(0, 1), (1, 2), (2, 3), (1, 4), (1, 5)]),
    "Lyre": ([(18.62, 38.8), (18.75, 37.6), (18.83, 33.4), (18.98, 32.7), (18.91, 36.9)], [(0, 1), (1, 2), (2, 3), (3, 4), (4, 1)]),
    "Pegase": ([(23.08, 15.2), (23.06, 28.1), (0.14, 29.1), (0.22, 15.2), (21.74, 9.9)], [(0, 1), (0, 4)]),
    "Aigle": ([(19.85, 8.9), (19.77, 10.6), (19.92, 6.4), (19.42, 3.1), (19.09, 13.9)], [(0, 1), (0, 2), (0, 3), (1, 4)]),
    "Centaure": ([(14.66, -60.8), (14.06, -60.4), (13.66, -53.5), (12.69, -49.0), (13.93, -47.3), (14.11, -36.4)], [(0, 1), (1, 2), (2, 3), (2, 4), (4, 5)]),
    "Navire": ([(6.40, -52.7), (8.16, -47.3), (8.75, -54.7), (9.22, -69.7), (8.06, -40.0), (9.13, -43.4)], [(0, 1), (1, 2), (2, 3), (1, 4), (4, 5)]),
    "Grand Chien": ([(6.75, -16.7), (6.38, -18.0), (6.98, -29.0), (7.14, -26.4), (7.40, -29.3)], [(0, 1), (0, 3), (3, 2), (3, 4)]),
    "Sagittaire": ([(18.40, -34.4), (18.35, -29.8), (18.47, -25.4), (18.92, -26.3), (19.04, -29.9), (18.76, -27.0)], [(0, 1), (1, 2), (2, 5), (5, 3), (3, 4), (4, 0), (5, 1)]),
    "Verseau": ([(22.10, -0.3), (21.53, -5.6), (22.36, -1.4), (22.88, -7.6), (22.91, -15.8), (20.79, -9.5)], [(0, 1), (1, 5), (0, 2), (2, 3), (3, 4)]),
}


def cartes(w=2048):
    h = w // 2
    e = 2
    im = Image.new("L", (w * e, h * e), 0)     # or en relief
    d = ImageDraw.Draw(im)

    def xy(ra, dec):
        return ((1 - ra / 24) * w * e % (w * e), (0.5 - dec / 180) * h * e)

    def ligne(pts, ep):
        for (x0, y0), (x1, y1) in zip(pts[:-1], pts[1:]):
            if abs(x1 - x0) > w * e / 2:
                x1 += w * e if x1 < x0 else -w * e
                d.line([(x0 + (w * e if x1 > w * e else -w * e), y0), (x1 + (-w * e if x1 > w * e else w * e), y1)], fill=255, width=ep)
            d.line([(x0, y0), (x1, y1)], fill=255, width=ep)
    # Cercles : équateur, tropiques, cercles polaires, colures.
    for dec, ep in ((0, 9), (23.4, 5), (-23.4, 5), (66.6, 5), (-66.6, 5)):
        ligne([xy(k * 0.24, dec) for k in range(100)], ep * e)
    for ra in (0, 6, 12, 18):
        ligne([xy(ra + 0.001, x) for x in range(-90, 91, 10)], 4 * e)
    # Zodiaque : ruban incliné, douze maisons.
    for larg in (-7, 7):
        ligne([xy(k * 0.12, np.degrees(np.arctan(np.tan(np.radians(23.4)) * np.sin(k * 0.12 / 24 * 2 * np.pi))) + larg) for k in range(200)], 5 * e)
    for m in range(12):
        ra = m * 2 + 0.6
        c = np.degrees(np.arctan(np.tan(np.radians(23.4)) * np.sin(ra / 24 * 2 * np.pi)))
        ligne([xy(ra, c - 7), xy(ra, c + 7)], 4 * e)
    rng = np.random.RandomState(4)

    def etoile(x, y, r, etir):
        p = []
        for k in range(10):
            a = np.pi * k / 5 - np.pi / 2
            q = r if k % 2 == 0 else r * 0.42
            p.append((x + np.cos(a) * q * etir, y + np.sin(a) * q))
        for dx in (0, -w * e, w * e):
            d.polygon([(a + dx, b) for a, b in p], fill=255)
    for _ in range(420):
        ra, z = rng.rand() * 24, rng.rand() * 2 - 1
        dec = np.degrees(np.arcsin(z))
        if abs(dec) < 80:
            x, y = xy(ra, dec)
            etoile(x, y, rng.uniform(3.5, 7) * e, 1 / np.cos(np.radians(dec)))
    for pts, liens in FIGURES.values():
        P = [xy(*p) for p in pts]
        for a, b in liens:
            ligne([P[a], P[b]], 4 * e)
        for (x, y), (_, dec) in zip(P, pts):
            etoile(x, y, 17 * e, 1 / max(0.25, np.cos(np.radians(dec))))
    masque = np.asarray(im.resize((w, h), Image.LANCZOS), np.float32) / 255
    relief = np.asarray(im.filter(ImageFilter.GaussianBlur(3)).resize((w, h), Image.LANCZOS), np.float32) / 255
    lon, lat = np.meshgrid(np.linspace(0, 2 * np.pi, w), np.linspace(np.pi / 2, -np.pi / 2, h))
    pos = np.stack([np.cos(lat) * np.cos(lon), np.cos(lat) * np.sin(lon), np.sin(lat)], -1).astype(np.float32)
    n1, n2 = sdf.fbm(pos, 0.7, 5, 2), sdf.fbm(pos, 0.15, 4, 8)
    haut = relief * 5.0 + 0.5 * n2
    gx = np.gradient(np.pad(haut, ((0, 0), (1, 1)), mode="wrap"), axis=1)[:, 1:-1]
    gy = np.gradient(haut, axis=0)
    n = np.stack([-gx, gy, np.ones_like(gx)], -1)
    n = n / np.linalg.norm(n, axis=-1, keepdims=True) * 0.5 + 0.5
    from patine import mel, pas, c
    fond = mel(c("1f3a5c"), c("3f7285"), 0.5 + 0.8 * n1)
    fond = mel(fond, c("74a89c"), pas(0.25, 0.8, n2 + 0.4 * n1) * 0.55)
    bord = pas(0.0, 0.35, relief) * (1 - masque)
    fond = mel(fond, c("0d1420"), bord * 0.7)
    k = mel(fond, mel(c("d9a44c"), c("f3cf83"), 0.5 + n2), masque)
    orm = np.stack([np.ones_like(masque), 0.62 - 0.32 * masque + 0.1 * n2, 0.35 + 0.6 * masque], -1)
    emis = masque[..., None] * c("ffcf7a")
    return k, n, orm, emis

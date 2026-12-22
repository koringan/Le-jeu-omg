"""Socle commun : deux degrés, dé mouluré et corniche en calcaire usé ; frise de méandres et noms grecs dorés."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from commun import *
import patine
import sdf

T = 2048
# Le dessus est à z = 0 ; le pied s'enfonce dans la pente. (demi-largeur, bas, haut)
ASSISES = [(1.25, -0.16, 0.0), (1.17, -0.24, -0.15), (1.10, -0.80, -0.22), (1.20, -0.90, -0.78), (1.34, -1.12, -0.89), (1.50, -2.40, -1.11)]
FACE = 1.10

# Capitales lapidaires : traits dans une case de 1 de haut.
LETTRES = {
    "Α": (0.78, [((0, 0), (0.39, 1)), ((0.39, 1), (0.78, 0)), ((0.14, 0.36), (0.64, 0.36))]),
    "Τ": (0.72, [((0, 1), (0.72, 1)), ((0.36, 0), (0.36, 1))]),
    "Λ": (0.78, [((0, 0), (0.39, 1)), ((0.39, 1), (0.78, 0))]),
    "Σ": (0.62, [((0, 1), (0.62, 1)), ((0, 1), (0.36, 0.5)), ((0.36, 0.5), (0, 0)), ((0, 0), (0.62, 0))]),
    "Κ": (0.64, [((0, 0), (0, 1)), ((0, 0.48), (0.60, 1)), ((0.10, 0.56), (0.64, 0))]),
    "Ε": (0.56, [((0, 0), (0, 1)), ((0, 1), (0.56, 1)), ((0, 0.5), (0.46, 0.5)), ((0, 0), (0.56, 0))]),
    "Ρ": (0.56, [((0, 0), (0, 1)), "arc", (0.0, 0.73, 0.52, 0.27, -90, 90)]),
    "Β": (0.58, [((0, 0), (0, 1)), "arc", (0.0, 0.76, 0.46, 0.24, -90, 90), "arc", (0.0, 0.26, 0.56, 0.26, -90, 90)]),
    "Ο": (0.90, ["arc", (0.45, 0.5, 0.45, 0.5, 0, 360)]),
    "Θ": (0.90, ["arc", (0.45, 0.5, 0.45, 0.5, 0, 360), ((0.27, 0.5), (0.63, 0.5))]),
    "Η": (0.72, [((0, 0), (0, 1)), ((0.72, 0), (0.72, 1)), ((0, 0.5), (0.72, 0.5))]),
    "Ν": (0.74, [((0, 0), (0, 1)), ((0, 1), (0.74, 0)), ((0.74, 0), (0.74, 1))]),
}
NOMS = {"Atlas": "ΑΤΛΑΣ", "Cerbere": "ΚΕΡΒΕΡΟΣ", "Athena": "ΑΘΗΝΑ", "Tartare": "ΤΑΡΤΑΡΟΣ"}


def traits(segs, ep, prof):
    """Chaque trait devient une réglette biseautée dans le plan (x, z), en saillie vers -Y."""
    v, f = [], []
    for num, ((x0, z0), (x1, z1)) in enumerate(segs):
        d = np.array((x1 - x0, z1 - z0))
        n = np.linalg.norm(d)
        if n < 1e-6:
            continue
        d /= n
        p = np.array((-d[1], d[0]))
        a, b = np.array((x0, z0)) - d * ep / 2, np.array((x1, z1)) + d * ep / 2
        i = len(v)
        for y, r, s in ((0.012, ep / 2, 0), (-prof - 0.0007 * (num % 3), ep / 2 * 0.72, ep * 0.14)):
            for q in (a + d * s - p * r, b - d * s - p * r, b - d * s + p * r, a + d * s + p * r):
                v.append((q[0], y, q[1]))
        f += [(i + 4, i + 5, i + 6, i + 7)] + [(i + k, i + (k + 1) % 4, i + 4 + (k + 1) % 4, i + 4 + k) for k in range(4)]
    return v, f


def inscription(nom, texte, h, ep, y, z):
    segs, x = [], 0.0
    for c in texte:
        l, ts = LETTRES[c]
        k = 0
        while k < len(ts):
            if ts[k] == "arc":
                cx, cz, rx, rz, a0, a1 = ts[k + 1]
                a = np.radians(np.linspace(a0, a1, 17 if a1 - a0 > 200 else 9))
                pts = [(x + cx + rx * math.cos(t), cz + rz * math.sin(t)) for t in a]
                segs += list(zip(pts[:-1], pts[1:]))
                k += 2
            else:
                (a, b), (c_, d) = ts[k]
                segs.append(((x + a, b), (x + c_, d)))
                k += 1
        x += l + 0.34
    x -= 0.34
    segs = [(((a - x / 2) * h, b * h + z), ((c_ - x / 2) * h, d * h + z)) for (a, b), (c_, d) in segs]
    v, f = traits(segs, ep, 0.008)
    return objet("Nom_" + nom, [(a, b - y, c_) for a, b, c_ in v], f, lisse=False)


def frise(y, z, h, n=15):
    """Méandre continu sur les quatre faces."""
    motif = [((0, 0), (0, 1)), ((0, 1), (0.8, 1)), ((0.8, 1), (0.8, 0.3)), ((0.8, 0.3), (0.4, 0.3)), ((0.4, 0.3), (0.4, 0.62)), ((0, 0), (0, 0)),
             ((0, 0), (0, 0)), ((0.8, 1), (0.8, 1))]
    pas_ = 2 * (y - 0.06) / n
    segs = []
    for i in range(n):
        x0 = -y + 0.06 + pas_ * (i + 0.05)
        e = pas_
        segs += [((x0 + a * e, z + b * h), (x0 + c * e, z + d * h)) for (a, b), (c, d) in motif]
        segs.append(((x0, z), (x0 + (e if i < n - 1 else e * 0.8), z)))
    V_, F_ = [], []
    for q in range(4):
        v, f = traits(segs, 0.017, 0.006)
        c, s = [(1, 0), (0, 1), (-1, 0), (0, -1)][q]
        b = len(V_)
        V_ += [(x * c - (yy - y) * s, x * s + (yy - y) * c, zz) for x, yy, zz in v]
        F_ += [tuple(i + b for i in t) for t in f]
    return objet("Frise", V_, F_, lisse=False)


def taille():
    """Assises taillées : arêtes arrondies, ébréchures, joints creusés."""
    b = sdf.Bloc((-1.56, -1.56, -2.46), (1.56, 1.56, 0.06), 0.014)
    for i, (w, lo, hi) in enumerate(ASSISES):
        c, demi = np.array((0, 0, (lo + hi) / 2), np.float32), np.array((w, w, (hi - lo) / 2), np.float32)

        def f(p, c=c, demi=demi, i=i):
            r = 0.022
            q = np.abs(p - c) - demi + r
            d = np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r
            # Éclats : le bruit ne mord que près des arêtes.
            s = np.sort(q, axis=-1)[..., 1]
            arete = np.clip(1 + s / 0.07, 0, 1)
            m = np.abs(d) < 0.12
            e = np.zeros_like(d)
            e[m] = sdf.fbm(p[m], 0.26, 4, 50 + i)
            return d + arete * np.clip(e - 0.18, 0, 1) * 0.13 + 0.004 * e
        b.forme(f, c - demi, c + demi, 0.012)
    v, f = b.surface(lambda p: 0.0035 * sdf.fbm(p, 0.05, 3, 4))
    return v, f


if __name__ == "__main__":
    scene_vide()
    v, f = taille()
    haut = objet("haut", v, f)
    habille_de(haut, matiere("m"))
    bas = applique(haut)
    modif(bas, "DECIMATE", ratio=9000 / len(f))
    bas.name = "Socle"
    bas.data.polygons.foreach_set("use_smooth", [True] * len(bas.data.polygons))
    deplie(bas, 50, 0.003)
    nor = cuit(bas, "NORMAL", T, haut, ech=1, cage_extrusion=0.02, max_ray_distance=0.05)[..., :3]
    haut.hide_render = True
    ao = cuit_mat(bas, "AO", T, matiere("ao"), 24)[..., 0]
    pos = cuit_emission(bas, "Position", T).astype(np.float32)
    dessus = cuit_emission(bas, "Normal", T)[..., 2]
    k, metal, rugo = patine.pierre(ao, patine.creux(nor) * 0.6, pos, dessus, "c9bb9e", "8d8069", 0.30)
    coul = patine.pas(0.1, 0.6, sdf.fbm(pos * np.array([1, 1, 0.08], np.float32), 0.09, 3, 71)) * (np.abs(dessus) < 0.5)
    k = patine.mel(k, patine.c("5d5140"), coul * 0.35)
    # Dé en marbre gris : les lettres dorées s'y détachent, même en plein soleil.
    de = patine.pas(-0.80, -0.77, pos[..., 2]) * patine.pas(-0.21, -0.25, pos[..., 2])
    k = patine.mel(k, k @ np.array([0.3, 0.55, 0.15], np.float32)[:, None] * patine.c("8f949c"), de * 0.9)
    terre = patine.pas(-0.85, -1.35, pos[..., 2] + 0.2 * sdf.fbm(pos, 0.3, 3, 8))
    k = patine.mel(k, patine.c("8a6d47"), terre * 0.6)
    ecrit(k, os.path.join(SORTIE, "socle_couleur.jpg"), 85)
    ecrit(nor, os.path.join(SORTIE, "socle_normale.jpg"), 88)
    ecrit(np.stack([ao, rugo, metal], -1), os.path.join(SORTIE, "socle_orm.jpg"), 80)
    bpy.data.objects.remove(haut)
    fr = frise(FACE + 0.002, -0.385, 0.10)
    noms = [inscription(n, t, 0.20, 0.026, FACE + 0.002, -0.68) for n, t in NOMS.items()]
    exporte([bas, fr] + noms, os.path.join(SORTIE, "socle.glb"))
    habille_de(bas, matiere("s", os.path.join(SORTIE, "socle_couleur.jpg"), os.path.join(SORTIE, "socle_normale.jpg"), rugo=0.85))
    for o in [fr] + noms:
        habille_de(o, matiere("or", base=(0.8, 0.55, 0.2), metal=0.9, rugo=0.35))
        o.hide_render = o in noms[:1] + noms[2:]
    apercu(os.path.join(TRAVAIL, "socle.jpg"), angles=(0, 40), taille=(900, 760), haut=0.25)

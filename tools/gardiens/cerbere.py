"""Cerbère : molosse assis à trois têtes et queue de serpent, sculpté par champs de distance puis allégé et cuit."""
import sys, os, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
import sdf

PAS = float(os.environ.get("PAS", "0.0065"))
rng = np.random.RandomState(12)


def rot(lacet, tangage, roulis=0):
    """Colonnes = axes locaux ; lacet > 0 tourne vers +X, tangage > 0 lève le museau (avant = -Y)."""
    a, b, c = np.radians([lacet, -tangage, roulis])
    Z = np.array([[np.cos(a), -np.sin(a), 0], [np.sin(a), np.cos(a), 0], [0, 0, 1]])
    X = np.array([[1, 0, 0], [0, np.cos(b), -np.sin(b)], [0, np.sin(b), np.cos(b)]])
    Y = np.array([[np.cos(c), 0, np.sin(c)], [0, 1, 0], [-np.sin(c), 0, np.cos(c)]])
    return Z @ X @ Y


# (origine, lacet, tangage, roulis, échelle, ouverture de la gueule)
TETES = [((0.0, -0.40, 1.60), 0, -9, 0, 1.12, 1.0),
         ((0.43, -0.27, 1.37), 40, -12, 9, 1.04, 0.55),
         ((-0.43, -0.27, 1.37), -40, -14, -9, 1.04, 1.25)]
COUS = [[(0, 0.08, 1.02), (0, -0.05, 1.28), (0, -0.24, 1.50), (0, -0.36, 1.58)],
        [(0.10, 0.04, 0.98), (0.21, -0.03, 1.16), (0.33, -0.14, 1.30), (0.39, -0.22, 1.35)],
        [(-0.10, 0.04, 0.98), (-0.21, -0.03, 1.16), (-0.33, -0.14, 1.30), (-0.39, -0.22, 1.35)]]


def corps(b):
    b.tube([(0, 0.56, 0.24), (0, 0.44, 0.46), (0, 0.24, 0.72), (0, 0.02, 0.92), (0, -0.10, 0.98)], [0.17, 0.235, 0.25, 0.275, 0.25], 0.03)
    b.boule((0, -0.16, 0.84), (0.235, 0.20, 0.27), 0.10)           # poitrail
    b.boule((0, -0.22, 0.66), (0.12, 0.13, 0.16), 0.08)            # bréchet
    b.boule((0, 0.12, 0.60), (0.20, 0.26, 0.17), 0.08)             # cage
    b.tube([(0, 0.40, 0.62), (0, 0.22, 0.86), (0, 0.10, 1.05)], [0.05, 0.05, 0.06], 0.07)  # échine
    for s in (-1, 1):
        # Épaule, bras, avant-bras, patte.
        b.boule((s * 0.225, -0.08, 0.86), (0.105, 0.15, 0.21), 0.05, rot=rot(0, 20))
        b.os((s * 0.235, -0.02, 0.76), (s * 0.235, -0.16, 0.56), 0.105, 0.085, 0.05)
        b.os((s * 0.235, -0.14, 0.60), (s * 0.225, -0.21, 0.36), 0.080, 0.056, 0.03)
        b.os((s * 0.245, -0.10, 0.60), (s * 0.235, -0.07, 0.50), 0.052, 0.040, 0.03)
        b.os((s * 0.225, -0.21, 0.36), (s * 0.225, -0.225, 0.10), 0.056, 0.056, 0.03)
        b.boule((s * 0.225, -0.20, 0.20), (0.062, 0.058, 0.05), 0.03)
        patte(b, (s * 0.225, -0.27, 0.0), 0, 1.0)
        # Cuisse repliée, genou, jarret au sol, pied.
        b.boule((s * 0.265, 0.33, 0.34), (0.125, 0.25, 0.27), 0.045, rot=rot(0, -28))
        b.boule((s * 0.30, 0.13, 0.36), (0.085, 0.11, 0.12), 0.05)
        b.os((s * 0.30, 0.13, 0.34), (s * 0.30, 0.40, 0.12), 0.080, 0.050, 0.03)
        b.os((s * 0.30, 0.42, 0.070), (s * 0.315, 0.10, 0.062), 0.060, 0.062, 0.04)
        b.boule((s * 0.30, 0.22, 0.14), (0.075, 0.16, 0.08), 0.05)
        patte(b, (s * 0.32, 0.06, 0.0), s * 8, 1.0)
        # Muscles et creux.
        b.tube([(s * 0.13, 0.42, 0.62), (s * 0.24, 0.20, 0.60), (s * 0.24, 0.10, 0.47)], [0.012, 0.014, 0.008], 0.03, "moins")
        b.tube([(s * 0.30, 0.02, 0.98), (s * 0.335, 0.03, 0.84), (s * 0.33, 0.0, 0.74)], [0.006, 0.009, 0.004], 0.03, "moins")
        for k in range(3):
            y = 0.10 + 0.055 * k
            b.tube([(s * 0.17, y + 0.09, 0.80 - 0.05 * k), (s * 0.245, y + 0.02, 0.66 - 0.035 * k), (s * 0.16, y - 0.05, 0.50 - 0.02 * k)],
                   [0.004, 0.006, 0.004], 0.018, "moins")


def patte(b, o, lacet, e):
    R = rot(lacet, 0)

    def P(x, y, z):
        return np.array(o) + R @ (np.array((x, y, z)) * e)
    b.boule(P(0, 0.02, 0.055), np.array((0.075, 0.085, 0.055)) * e, 0.03, rot=R)
    for i, x in enumerate((-0.054, -0.019, 0.019, 0.054)):
        y = -0.085 - 0.022 * (1 - abs(x) / 0.054)
        b.os(P(x * 0.8, -0.01, 0.062), P(x, y + 0.03, 0.050), 0.026 * e, 0.027 * e, 0.012)
        b.os(P(x, y + 0.03, 0.050), P(x, y, 0.028), 0.027 * e, 0.024 * e, 0.010)
        b.os(P(x, y - 0.015, 0.032), P(x * 1.04, y - 0.050, 0.008), 0.011 * e, 0.003 * e, 0.004)
    for x in (-0.037, 0.0, 0.037):
        b.os(P(x, -0.13, 0.075), P(x * 0.8, -0.02, 0.10), 0.004 * e, 0.003 * e, 0.012, "moins")


def tete(b, o, lacet, tangage, roulis, e, gueule):
    R = rot(lacet, tangage, roulis)
    o = np.array(o)

    def P(p):
        return o + R @ (np.array(p, float) * e)

    def B(c, r, k=0.02, mode="plus", inc=(0, 0, 0)):
        b.boule(P(c), np.array([r] * 3 if np.isscalar(r) else r) * e, k * e, mode, rot=R @ rot(*inc))

    def O(p, q, ra, rb, k=0.02, mode="plus", aplat=None):
        b.os(P(p), P(q), ra * e, rb * e, k * e, mode, None if aplat is None else (R @ np.array(aplat[0], float), aplat[1]))

    def T(pts, rs, k=0.02, mode="plus"):
        b.tube([P(p) for p in pts], [r * e for r in rs], k * e, mode)
    j = 0.055 * gueule  # abaissement du menton
    B((0, 0.0, 0.0), (0.128, 0.150, 0.112), 0.05)
    B((0, -0.02, 0.085), (0.035, 0.12, 0.04), 0.05)
    for s in (-1, 1):
        B((s * 0.097, -0.01, -0.045), (0.062, 0.100, 0.088), 0.040)          # masséter
        B((s * 0.075, -0.085, -0.02), (0.045, 0.05, 0.035), 0.03)            # pommette
        O((s * 0.024, -0.128, 0.046), (s * 0.090, -0.098, 0.066), 0.021, 0.020, 0.034)  # arcade froncée
        O((s * 0.030, -0.11, -0.035), (s * 0.034, -0.300, -0.030), 0.062, 0.054, 0.03)  # museau
        T([(s * 0.084, -0.085, -0.085), (s * 0.074, -0.165, -0.092), (s * 0.066, -0.250, -0.078), (s * 0.040, -0.325, -0.062), (s * 0.012, -0.342, -0.050)],
          [0.016, 0.025, 0.026, 0.020, 0.012], 0.022)                         # babines
        T([(s * 0.092, 0.02, -0.100), (s * 0.070, -0.12, -0.135 - j * 0.5), (s * 0.036, -0.245, -0.150 - j)], [0.038, 0.030, 0.022], 0.025)
    O((0, -0.11, 0.030), (0, -0.325, 0.006), 0.052, 0.036, 0.035)             # chanfrein
    B((0, -0.262, -0.158 - j), (0.044, 0.040, 0.026), 0.025)                 # menton
    # Gueule.
    B((0, -0.235, -0.105 - j * 0.5), (0.050, 0.150, 0.022 + j * 0.42), 0.014, "moins")
    B((0, -0.200, -0.130 - j * 0.75), (0.034, 0.105, 0.013), 0.010)          # langue
    O((0, -0.14, -0.121 - j * 0.7), (0, -0.29, -0.121 - j * 0.8), 0.003, 0.003, 0.006, "moins")
    for s in (-1, 1):
        O((s * 0.036, -0.305, -0.062), (s * 0.036, -0.312, -0.124), 0.0135, 0.003, 0.005)
        O((s * 0.031, -0.272, -0.142 - j), (s * 0.034, -0.284, -0.088 - j * 0.75), 0.0115, 0.003, 0.005)
        for i in range(3):
            O((s * (0.007 + 0.010 * i), -0.330 + 0.004 * i, -0.064), (s * (0.007 + 0.010 * i), -0.332 + 0.004 * i, -0.082), 0.0060, 0.003, 0.003)
        for i in range(4):
            y = -0.265 + 0.032 * i
            O((s * 0.050, y, -0.080), (s * 0.049, y, -0.106), 0.011, 0.003, 0.004)
            O((s * 0.046, y + 0.012, -0.140 - j * (0.9 - 0.12 * i)), (s * 0.047, y + 0.012, -0.112 - j * (0.8 - 0.12 * i)), 0.010, 0.003, 0.004)
    # Truffe.
    B((0, -0.352, 0.000), (0.036, 0.022, 0.027), 0.010)
    for s in (-1, 1):
        B((s * 0.017, -0.374, 0.002), (0.008, 0.010, 0.007), 0.005, "moins")
        O((s * 0.026, -0.365, -0.004), (s * 0.034, -0.345, -0.008), 0.004, 0.003, 0.005, "moins")
        # Plis du grognement.
        for i in range(4):
            y = -0.175 - 0.034 * i
            T([(s * 0.004, y - 0.022, 0.078 - 0.011 * i), (s * 0.036, y - 0.016, 0.064 - 0.011 * i), (s * 0.078, y + 0.008, 0.016 - 0.007 * i)],
              [0.004, 0.0060, 0.003], 0.012, "moins")
            T([(s * 0.004, y - 0.005, 0.076 - 0.011 * i), (s * 0.036, y + 0.001, 0.060 - 0.011 * i), (s * 0.074, y + 0.022, 0.014 - 0.007 * i)],
              [0.006, 0.0070, 0.004], 0.014)
        T([(s * 0.014, -0.085, 0.118), (s * 0.018, -0.130, 0.098)], [0.004, 0.005], 0.016, "moins")
        # Œil enfoncé sous l'arcade.
        B((s * 0.064, -0.150, 0.026), (0.024, 0.026, 0.013), 0.012, "moins")
        T([(s * 0.036, -0.152, 0.030), (s * 0.063, -0.158, 0.041), (s * 0.092, -0.128, 0.034)], [0.008, 0.011, 0.008], 0.014)
        T([(s * 0.036, -0.152, 0.020), (s * 0.063, -0.152, 0.004), (s * 0.090, -0.126, 0.018)], [0.007, 0.009, 0.007], 0.014)
        # Oreille dressée, creusée.
        a, c = np.array((s * 0.086, 0.030, 0.085)), np.array((s * 0.150, 0.075, 0.215))
        O(a, c, 0.066, 0.012, 0.030, aplat=((0.0, 1.0, 0.0), 0.45))
        O(a + (s * 0.006, -0.030, 0.022), c + (-s * 0.004, -0.020, -0.045), 0.034, 0.008, 0.012, "moins", aplat=((0.0, 1.0, 0.0), 0.45))
    return R


def meche(b, p, n, flux, L, r):
    """Mèche de crinière en flamme : part de la peau, se courbe et finit en pointe."""
    lat = np.cross(n, flux)
    c = rng.uniform(-0.45, 0.45)
    pts = [p - n * r * 0.4, p + flux * L * 0.35 + n * r * 0.75 + lat * L * 0.12 * c,
           p + flux * L * 0.72 + n * r * 0.9 + lat * L * 0.30 * c, p + flux * L + n * r * 1.7 + lat * L * 0.20 * c]
    b.tube(pts, [r * 0.8, r, r * 0.72, r * 0.10], 0.006, pas=4)


def crinieres(b):
    for i, (cou, t) in enumerate(zip(COUS, TETES)):
        P = np.array(cou, float)
        ray = [0.235, 0.215, 0.180, 0.150]
        b.tube(P, ray, 0.06)
        # Rangs de mèches, du poitrail à la nuque (les rangs hauts recouvrent les bas).
        rangs = 9
        for k in range(rangs):
            u = k / (rangs - 1) * 2.98
            m = int(u)
            c = P[m] + (P[m + 1] - P[m]) * (u - m)
            r = ray[m] + (ray[m + 1] - ray[m]) * (u - m)
            ax = P[min(m + 1, 3)] - P[m]
            ax /= np.linalg.norm(ax)
            e1 = np.cross(ax, (0, 0, 1.0) if abs(ax[2]) < 0.9 else (0, 1.0, 0))
            e1 /= np.linalg.norm(e1)
            e2 = np.cross(ax, e1)
            nb = 15
            for q in range(nb):
                a = 2 * np.pi * (q + 0.5 * (k % 2) + rng.uniform(-0.2, 0.2)) / nb
                n = e1 * np.cos(a) + e2 * np.sin(a)
                flux = -ax * 0.9 + np.array((0, 0, -0.45)) + n * 0.10
                flux -= n * (flux @ n) * 0.8
                flux /= np.linalg.norm(flux)
                meche(b, c + n * r * 1.03, n, flux, rng.uniform(0.17, 0.25), rng.uniform(0.027, 0.036))
    # Collerette du poitrail : rangs posés sur la surface même, du menton au bréchet.
    def bord(x, z):
        """Première matière rencontrée depuis l'avant."""
        i, k = (int(round((v - l) / b.pas)) for v, l in ((x, b.lo[0]), (z, b.lo[2])))
        j = int(np.argmax(base[i, :, k] < 0))
        return b.lo[1] + j * b.pas
    base = b.d.copy()
    for k in range(9):
        z = 0.76 + 0.066 * k
        for q in range(9):
            x = (q - 4 + 0.5 * (k % 2)) * 0.060 + rng.uniform(-0.01, 0.01)
            if abs(x) > 0.15 + 0.016 * k:
                continue
            y = bord(x, z)
            if y > 0.0 or y < -0.60:
                continue
            n = np.array((bord(x + 0.03, z) - bord(x - 0.03, z), -0.06, 0.012)) * (-1, 1, 1)
            n = np.array((np.clip(-n[0] * -1, -0.05, 0.05), -0.06, 0.012))
            n /= np.linalg.norm(n)
            meche(b, np.array((x, y, z)), n, np.array((x * 0.5, 0.03, -1.0)), rng.uniform(0.14, 0.20), rng.uniform(0.024, 0.031))


QUEUE = np.array([(0, 0.60, 0.20), (0.10, 0.78, 0.10), (0.34, 0.80, 0.065), (0.55, 0.60, 0.060), (0.60, 0.30, 0.060), (0.56, 0.06, 0.075),
                  (0.60, -0.10, 0.16), (0.68, -0.12, 0.34), (0.62, -0.10, 0.50), (0.56, -0.20, 0.585)])


def queue(b):
    b.tube(QUEUE, [0.085, 0.070, 0.062, 0.058, 0.054, 0.050, 0.047, 0.043, 0.040, 0.038], 0.03, pas=8)
    o, R = np.array((0.545, -0.255, 0.600)), rot(-14, -8)

    def P(x, y, z):
        return o + R @ np.array((x, y, z))
    b.boule(P(0, 0, 0), (0.052, 0.080, 0.036), 0.02, rot=R)
    b.boule(P(0, -0.062, -0.002), (0.036, 0.048, 0.024), 0.02, rot=R)
    b.boule(P(0, -0.085, -0.016), (0.030, 0.050, 0.007), 0.005, "moins", rot=R)
    b.os(P(0, -0.09, -0.018), P(0.004, -0.155, -0.030), 0.005, 0.003, 0.003)
    for s in (-1, 1):
        b.boule(P(s * 0.034, -0.030, 0.018), 0.012, 0.006)
        b.os(P(s * 0.044, -0.045, 0.024), P(s * 0.036, 0.0, 0.034), 0.007, 0.007, 0.008)
        b.os(P(s * 0.018, -0.098, -0.012), P(s * 0.018, -0.102, -0.036), 0.004, 0.0015, 0.002)


def ecailles(p):
    """Relief fin : poil ras sur le corps, écailles sur la queue."""
    d = np.zeros(len(p), np.float32)
    C = []
    for i in range(len(QUEUE) - 1):
        for t in np.linspace(0, 1, 12, endpoint=False):
            C.append(QUEUE[i] * (1 - t) + QUEUE[i + 1] * t)
    from scipy.spatial import cKDTree
    C = np.array(C)
    dist, i = cKDTree(C).query(p)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(C, axis=0), axis=1))])[i]
    q = p - C[i]
    a = np.arctan2(q[:, 2], np.hypot(q[:, 0], q[:, 1]) * np.sign(q[:, 0] + q[:, 1] + 1e-6))
    w = np.clip((0.115 - dist) / 0.03, 0, 1) * (p[:, 2] < 0.62)
    w *= (np.abs(p[:, 0]) > 0.40) | (p[:, 1] > 0.68)
    ec = np.abs(np.sin(s * 95 + a * 6)) * np.abs(np.sin(s * 95 - a * 6))
    d -= w * 0.007 * ec
    poil = sdf.bruit(p * np.array([1, 1, 0.22], np.float32), 0.013, 5) * 0.0016 + 0.004 * sdf.fbm(p, 0.09, 3, 2)
    return d + (1 - w) * poil


def sculpte():
    b = sdf.Bloc((-0.95, -0.98, -0.03), (0.95, 0.95, 2.05), PAS)
    t0 = time.time()
    corps(b)
    crinieres(b)
    print("crinières", time.time() - t0)
    for t in TETES:
        tete(b, *t)
    queue(b)
    v, f = b.surface(ecailles)
    # Miettes détachées : on ne garde que le grand morceau.
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components
    e = np.concatenate([f[:, :2], f[:, 1:]])
    _, lab = connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(len(v), len(v))), directed=False)
    bon = lab == np.bincount(lab).argmax()
    nv = np.cumsum(bon) - 1
    v, f = v[bon], nv[f[bon[f[:, 0]]]]
    print("surface", len(v), len(f), time.time() - t0)
    return v, f


def yeux():
    """Trois paires d'yeux : (centre, rayon) par tête."""
    out = []
    for o, l, ta, ro, e, _ in TETES:
        R = rot(l, ta, ro)
        out.append([(np.array(o) + R @ (np.array((s * 0.0625, -0.136, 0.0215)) * e), 0.0215 * e) for s in (-1, 1)])
    return out


if __name__ == "__main__":
    from commun import *
    import patine
    T = int(os.environ.get("TAILLE", "2048"))
    scene_vide()
    v, f = sculpte()
    haut = objet("Haut", v, f)
    habille_de(haut, matiere("m"))
    bas = applique(haut)
    modif(bas, "DECIMATE", ratio=30000 / len(f))
    bas.name = "Cerbere"
    bas.data.polygons.foreach_set("use_smooth", [True] * len(bas.data.polygons))
    deplie(bas, 66, 0.002)
    haut.hide_render = False
    nor = cuit(bas, "NORMAL", T, haut, ech=1, cage_extrusion=0.012, max_ray_distance=0.03)[..., :3]
    haut.hide_render = True
    ao = cuit_mat(bas, "AO", T, matiere("ao"), 32)[..., 0]
    pos = cuit_emission(bas, "Position", T).astype(np.float32)
    dessus = cuit_emission(bas, "Normal", T)[..., 2]
    k, metal, rugo = patine.basalte(ao, patine.creux(nor), pos, dessus)
    # Gueules : crocs d'ivoire usé, langue et gencives plus sombres et chaudes.
    for o, l, ta, ro, e, g in TETES:
        q = (pos - np.array(o, np.float32)) @ rot(l, ta, ro).astype(np.float32) / e
        j = 0.055 * g
        dans = (np.abs(q[..., 0]) < 0.062) & (q[..., 1] < -0.11) & (q[..., 1] > -0.345) & (q[..., 2] < -0.066) & (q[..., 2] > -0.138 - j)
        d = np.full(q.shape[:2], 1.0)
        for s in (-1, 1):
            dents = [((s * 0.036, -0.305, -0.068), (s * 0.036, -0.312, -0.124), 0.0135), ((s * 0.031, -0.272, -0.138 - j), (s * 0.034, -0.284, -0.088 - j * 0.75), 0.0125)]
            dents += [((s * (0.007 + 0.010 * i), -0.330 + 0.004 * i, -0.066), (s * (0.007 + 0.010 * i), -0.332 + 0.004 * i, -0.082), 0.0065) for i in range(3)]
            for i in range(4):
                y = -0.265 + 0.032 * i
                dents += [((s * 0.050, y, -0.084), (s * 0.049, y, -0.106), 0.011),
                          ((s * 0.046, y + 0.012, -0.136 - j * (0.9 - 0.12 * i)), (s * 0.047, y + 0.012, -0.112 - j * (0.8 - 0.12 * i)), 0.010)]
            for a, b, r in dents:
                a, b = np.array(a, np.float32), np.array(b, np.float32)
                t = np.clip((q - a) @ (b - a) / ((b - a) @ (b - a)), 0, 1)
                d = np.minimum(d, np.linalg.norm(q - a - t[..., None] * (b - a), axis=-1) - r * (1 - 0.7 * t))
        k = patine.mel(k, patine.c("3a1c18"), dans * 0.7)
        croc = patine.pas(0.004, 0.0015, d)
        k = patine.mel(k, patine.c("cdbd98") * (0.5 + 0.5 * ao[..., None]), croc)
        rugo = rugo * (1 - croc) + 0.35 * croc
    ecrit(k, os.path.join(SORTIE, "cerbere_couleur.jpg"))
    ecrit(nor, os.path.join(SORTIE, "cerbere_normale.jpg"), 92)
    ecrit(np.stack([ao, rugo, metal], -1), os.path.join(SORTIE, "cerbere_orm.jpg"))
    bpy.data.objects.remove(haut)
    obs = [bas]
    for i, paire in enumerate(yeux()):
        deux = []
        m = (paire[0][0] + paire[1][0]) / 2
        for c, r in paire:
            bpy.ops.mesh.primitive_uv_sphere_add(radius=r, location=c, segments=14, ring_count=8)
            deux.append(applique(bpy.context.object))
            bpy.data.objects.remove(bpy.context.object)
        y = joint(deux, f"Yeux_{i}")
        pose_sommets(y, sommets(y) - m)
        y.location = m
        y.data.polygons.foreach_set("use_smooth", [True] * len(y.data.polygons))
        obs.append(y)
    bpy.context.view_layer.update()
    exporte(obs, os.path.join(SORTIE, "cerbere.glb"))
    habille_de(bas, matiere("b", os.path.join(SORTIE, "cerbere_couleur.jpg"), os.path.join(SORTIE, "cerbere_normale.jpg"), rugo=0.55))
    for y in obs[1:]:
        habille_de(y, matiere("feu", base=(1, 0.3, 0.08)))
    apercu(os.path.join(TRAVAIL, "cerbere.jpg"), angles=(0, 40, 90, -140), taille=(560, 640))
    apercu(os.path.join(TRAVAIL, "cerbere_t.jpg"), angles=(0, 35, 70), centre=(0, -0.3, 1.45), rayon=0.75, taille=(700, 640))

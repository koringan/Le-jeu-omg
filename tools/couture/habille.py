"""Couture hors ligne, étape 2 : pose les poids et taille les accessoires.

Usage : python habille.py <exomis|chiton_m|chiton_f> <drape.npz> <sortie sans extension>
Écrit <sortie>.json (index) et <sortie>.bin (flottants) que tools/couture/assemble.gd
transforme en maillages Godot. Repère de sortie : squelette du kit (X gauche, Y haut, +Z face).
"""
import json
import sys
import numpy as np
import bpy  # noqa: F401  (rend mathutils disponible)
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from scipy.spatial import ConvexHull, cKDTree

KIND, SRC, OUT = sys.argv[1:4]
HERO = KIND == "exomis"
BODY = "Superhero_Female_FullBody" if KIND.endswith("_f") else "Superhero_Male_FullBody"
ROOT = __file__.rsplit("/tools/", 1)[0] + "/SISYPHUS_V9_2/assets/characters/ubc/"
COLS, TAU = 12, 2 * np.pi
to_godot = lambda v: np.stack([v[..., 0], v[..., 2], -v[..., 1]], -1)


# --- Corps : sommets, poids et os lus dans le .gltf --------------------------------------
def load_body():
    g = json.load(open(ROOT + BODY + ".gltf"))
    raw = open(ROOT + g["buffers"][0]["uri"], "rb").read()
    T = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
    N = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}

    def acc(i):
        a = g["accessors"][i]
        b = g["bufferViews"][a["bufferView"]]
        t, n = T[a["componentType"]], N[a["type"]]
        o = b.get("byteOffset", 0) + a.get("byteOffset", 0)
        assert b.get("byteStride", 0) in (0, n * np.dtype(t).itemsize)
        x = np.frombuffer(raw, t, a["count"] * n, o).reshape(-1, n)
        return x / np.iinfo(t).max if a.get("normalized") and t != np.float32 else x

    prim = max((m["primitives"][0] for m in g["meshes"]), key=lambda p: g["accessors"][p["attributes"]["POSITION"]]["count"])
    A = prim["attributes"]
    names = [g["nodes"][j]["name"] for j in g["skins"][0]["joints"]]
    J, W = acc(A["JOINTS_0"]).astype(int), acc(A["WEIGHTS_0"]).astype(np.float64)
    v = acc(A["POSITION"]).astype(np.float64)
    dense = np.zeros((len(v), len(names)))
    np.add.at(dense, (np.arange(len(v))[:, None], J), W)
    dense /= dense.sum(1, keepdims=True)
    inv = acc(g["skins"][0]["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
    rest = {n: np.linalg.inv(m)[:3, 3] for n, m in zip(names, inv)}
    return v, acc(prim["indices"]).reshape(-1, 3).astype(int), dense, names, rest


BV, BF, BW, NAMES, REST = load_body()
TREE = cKDTree(BV)
body_bvh = BVHTree.FromPolygons([tuple(p) for p in BV], [tuple(map(int, f)) for f in BF])


def body_weights(p, k=6):
    d, i = TREE.query(p, k=k)
    w = 1.0 / (d + 0.004) ** 2
    w /= w.sum(1, keepdims=True)
    return np.einsum("nk,nkb->nb", w, BW[i])


def normals(v, f):
    n = np.zeros_like(v)
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    for k in range(3):
        np.add.at(n, f[:, k], fn)
    return n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-12)


def tangents(v, n, f, uv):
    e1, e2 = v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]]
    d1, d2 = uv[f[:, 1]] - uv[f[:, 0]], uv[f[:, 2]] - uv[f[:, 0]]
    det = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]
    r = np.where(abs(det) > 1e-12, 1 / np.where(det == 0, 1, det), 0)[:, None]
    t = (e1 * d2[:, 1:2] - e2 * d1[:, 1:2]) * r
    acc = np.zeros_like(v)
    for k in range(3):
        np.add.at(acc, f[:, k], t)
    acc -= n * (acc * n).sum(1, keepdims=True)
    ln = np.linalg.norm(acc, axis=1, keepdims=True)
    acc = np.where(ln > 1e-9, acc / np.maximum(ln, 1e-9), np.cross(n, [0, 1, 0.01]))
    return acc


parts = {}


def add(name, v, f, uv, color, weights, extra_names=(), n=None):
    """weights : (sommets, os) sur NAMES + extra_names ; réduit aux 4 plus forts."""
    names = NAMES + list(extra_names)
    order = np.argsort(-weights, axis=1)[:, :4]
    w = np.take_along_axis(weights, order, 1)
    w /= w.sum(1, keepdims=True)
    n = normals(v, f) if n is None else n
    t = tangents(v, n, f, uv)
    parts[name] = dict(v=v, n=n, t=t, uv=uv, c=color, b=order, w=w, f=f, names=names)


# --- Vêtement ----------------------------------------------------------------------------
d = np.load(SRC)
V, grid = to_godot(d["v"]), d["grid"]
nv, nu = grid.shape[1:]
quads = d["faces"]
F = np.r_[quads[:, :3], quads[:, [0, 2, 3]]]
E = np.unique(np.sort(np.r_[quads[:, [0, 1]], quads[:, [1, 2]], quads[:, [2, 3]], quads[:, [3, 0]]], 1), axis=0)
deg = np.bincount(E.ravel(), minlength=len(V))[:, None]


def smooth(x, it, a=0.5):
    for _ in range(it):
        s = np.zeros_like(x)
        np.add.at(s, E[:, 0], x[E[:, 1]])
        np.add.at(s, E[:, 1], x[E[:, 0]])
        x = x * (1 - a) + a * s / deg
    return x


for _ in range(4):  # lissage sans retrait (Taubin)
    V = smooth(V, 1, 0.5)
    V = smooth(V, 1, -0.52)
# Reste hors du corps.
for i, p in enumerate(V):
    hit, nor, _, dist = body_bvh.find_nearest(Vector(p), 0.05)
    if hit is not None:
        off = (Vector(p) - hit).dot(nor)
        if off < 0.007:
            V[i] = np.array(p) + np.array(nor) * (0.007 - off)
VN = normals(V, F)
C0 = V[:, [0, 2]][abs(V[:, 1] - 1.05) < 0.04].mean(0)
if np.mean(np.einsum("ij,ij->i", VN[:, [0, 2]], V[:, [0, 2]] - C0)) < 0:
    F = F[:, ::-1]
    VN = -VN

# Hauteur de la taille : la bande la plus serrée.
hs = np.arange(1.0, 1.1, 0.01) if HERO else np.arange(0.92, 1.06, 0.01)
girth = []
for h in hs:
    s = V[abs(V[:, 1] - h) < 0.012][:, [0, 2]]
    hull = ConvexHull(s)
    girth.append(hull.area)
WAIST = float(hs[int(np.argmin(girth))])
print("taille", WAIST, "tour", min(girth))
HEM = float(np.percentile(V[:, 1], 1))

# Os de jupe : COLS colonnes de deux segments, autour du bassin.
Y0 = WAIST - 0.035
SEG = (Y0 - HEM) / 2
ring = lambda h: V[abs(V[:, 1] - h) < 0.02][:, [0, 2]]
ang = lambda p, c: np.arctan2(p[:, 0] - c[0], p[:, 1] - c[1])
skirt_bones = []
for c in range(COLS):
    a = TAU * c / COLS
    dirv = np.array([np.sin(a), np.cos(a)])
    pts = []
    for h in (Y0, Y0 - SEG, HEM + 0.02):
        s = ring(h) - C0
        r = np.percentile((s @ dirv)[np.abs(ang(s, (0, 0)) - (a + np.pi) % TAU + np.pi) < 3.5], 97)
        pts.append([C0[0] + dirv[0] * r, h, C0[1] + dirv[1] * r])
    skirt_bones.append(pts)
EXTRA = [f"skirt_{c}_{k}" for c in range(COLS) for k in (0, 1)]
nb = len(NAMES)
PEL = NAMES.index("pelvis")
UP = [i for i, n in enumerate(NAMES) if n in ("pelvis", "spine_01", "spine_02", "spine_03", "clavicle_l", "clavicle_r", "neck_01", "upperarm_l", "upperarm_r")]


def dress_weights(p):
    """Poids d'un point porté par le vêtement : buste au-dessus de la taille, os de jupe dessous."""
    out = np.zeros((len(p), nb + len(EXTRA)))
    bw = body_weights(p, 12)
    keep = np.zeros(nb)
    keep[UP] = 1
    bw = bw * keep
    bw[:, PEL] += 1e-6
    bw /= bw.sum(1, keepdims=True)
    t = np.clip((Y0 - p[:, 1]) / SEG, 0, 2)
    a = (np.arctan2(p[:, 0] - C0[0], p[:, 2] - C0[1]) % TAU) / TAU * COLS
    c0 = np.floor(a).astype(int) % COLS
    fa = a - np.floor(a)
    c1 = (c0 + 1) % COLS
    s01 = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))
    w_sk = s01(t / 0.35)
    w_2 = s01((t - 0.75) / 0.5)
    top = s01((p[:, 1] - (WAIST - 0.02)) / 0.08)
    base = bw * top[:, None]
    base[:, PEL] += 1 - top
    out[:, :nb] = base * (1 - w_sk)[:, None]
    r = np.arange(len(p))
    for c, wc in ((c0, 1 - fa), (c1, fa)):
        out[r, nb + c * 2] += w_sk * wc * (1 - w_2)
        out[r, nb + c * 2 + 1] += w_sk * wc * w_2
    return out


W = dress_weights(V)
W[:, :nb] = smooth(W[:, :nb], 6)
W /= W.sum(1, keepdims=True)
# UV en mètres de tissu : u le long de la trame, v le long de la chaîne.
uv = np.zeros((len(V), 2))
for s in (0, 1):
    for j in range(nv):
        for i in range(nu):
            uv[grid[s, j, i]] = ((i / (nu - 1)) * 0.86, (1 - j / (nv - 1)) * 1.0)
# Creux des plis (occlusion douce) : écart à la surface lissée ; rouge = creux,
# vert = distance à l'ourlet (1 au bord, pour la bande tissée et la poussière), bleu = pan devant/dos.
big = smooth(V, 14)
depth = np.einsum("ij,ij->i", V - big, normals(big, F))
cav = np.clip(0.5 + depth / 0.016, 0, 1)
rowv = np.zeros(len(V))
topd = np.zeros(len(V))
for s in (0, 1):
    for j in range(nv):
        rowv[grid[s, j]] = j / (nv - 1)
col = np.c_[cav, np.clip(1 - rowv * (1.0 if HERO else 1.4) / 0.12, 0, 1), np.clip((rowv - 0.985) / 0.014, 0, 1) * HERO]
if HERO:
    add("Exomis", V, F, uv, col, W, EXTRA, VN)
else:
    # Fidèles : une maille sur deux dans chaque sens, normales du tissu fin.
    ii = sorted(set(range(0, nu, 2)) | {nu - 1})
    jj = sorted(set(range(0, nv, 3)) | {nv - 1})
    g2 = grid[:, jj][:, :, ii]
    used, inv = np.unique(g2, return_inverse=True)
    g2 = inv.reshape(g2.shape)
    Q = []
    for s in (0, 1):
        for j in range(g2.shape[1] - 1):
            for i in range(g2.shape[2] - 1):
                q = [g2[s, j, i], g2[s, j, i + 1], g2[s, j + 1, i + 1], g2[s, j + 1, i]]
                Q.append(q if s == 0 else q[::-1])
    Q = np.array(Q)
    F2 = np.r_[Q[:, :3], Q[:, [0, 2, 3]]]
    if np.mean(np.einsum("ij,ij->i", normals(V[used], F2), VN[used])) < 0:
        F2 = F2[:, ::-1]
    add("Chiton", V[used], F2, uv[used], col[used], W[used], EXTRA, VN[used])


# --- Accessoires --------------------------------------------------------------------------
def tube_grid(P, N, U, close_u):
    """Bande fermée en section : P[k, r] points, faces entre anneaux."""
    a, b = P.shape[:2]
    f = []
    for i in range(a if close_u else a - 1):
        for r in range(b - 1):
            p, q = i * b + r, ((i + 1) % a) * b + r
            f += [[p, q, p + 1], [p + 1, q, q + 1]]
    return np.array(f)


def orient(v, f, out):
    if np.mean(np.einsum("ij,ij->i", normals(v, f), out)) < 0:
        f = f[:, ::-1]
    return f


def strap(path, out, side, half, thick, closed, wave=0.0):
    """Lanière : path (k,3) sur la peau, out normale sortante, side largeur. Profil bombé."""
    prof = [(-1.0, -0.3), (-1.0, 0.6), (-0.7, 1.0), (0.0, 1.12), (0.7, 1.0), (1.0, 0.6), (1.0, -0.3)]
    k = len(path)
    P = np.zeros((k, len(prof), 3))
    UV = np.zeros((k, len(prof), 2))
    ln = np.r_[0, np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]
    for r, (s, h) in enumerate(prof):
        P[:, r] = path + side * s * half + out * h * thick
        UV[:, r] = np.c_[ln, np.full(k, s * half + h * thick * 0.3)]
    f = tube_grid(P, None, None, closed)
    v = P.reshape(-1, 3)
    return v, orient(v, f, np.repeat(out, len(prof), 0)), UV.reshape(-1, 2)


def merge(items):
    v, f, u, c, w = [], [], [], [], []
    o = 0
    for i in items:
        v.append(i[0]); f.append(i[1] + o); u.append(i[2]); c.append(i[3]); w.append(i[4])
        o += len(i[0])
    return np.concatenate(v), np.concatenate(f), np.concatenate(u), np.concatenate(c), np.concatenate(w)


def hull_radius(points, dirs):
    """Rayon de l'enveloppe convexe (points 2D autour de 0) le long de dirs."""
    h = ConvexHull(points)
    a, b = h.equations[:, :2], h.equations[:, 2]
    den = dirs @ a.T
    with np.errstate(divide="ignore", invalid="ignore"):
        r = np.where(den > 1e-6, -b / den, np.inf)
    return r.min(1)


def pad(w):
    return np.c_[w, np.zeros((len(w), len(EXTRA)))]


# Ceinture d'étoffe enroulée : anneau ajusté au vêtement, plis obliques.
def sash(height, wool):
    K, R = 72, 15
    A = np.arange(K) * TAU / K
    dirs = np.c_[np.sin(A), np.cos(A)]
    rad = []
    for r in range(R):
        h = WAIST + height * (r / (R - 1) - 0.5)
        s = V[abs(V[:, 1] - h) < 0.014][:, [0, 2]] - C0
        rad.append(hull_radius(s, dirs))
    rad = np.array(rad).max(0)
    rad = np.minimum(rad, np.roll(rad, 1) * 1.05)
    P = np.zeros((K, R + 2, 3)); O = np.zeros_like(P); U = np.zeros((K, R + 2, 2)); Cc = np.zeros((K, R + 2, 3))
    for r in range(R + 2):
        q = np.clip((r - 1) / (R - 1), 0, 1)
        inner = r in (0, R + 1)
        fold = np.sin(q * TAU * 2.6 + np.sin(A * 2 + 0.7) * 1.4 + A) if wool else 0.4 * np.sin(q * TAU + 0 * A)
        bulge = np.sqrt(max(0, 1 - (2 * q - 1) ** 4))
        rr = rad + (-0.012 if inner else 0.004 + 0.009 * bulge + 0.0045 * fold * bulge)
        P[:, r] = np.c_[C0[0] + dirs[:, 0] * rr, WAIST + height * (q - 0.5) + 0.004 * np.sin(A * 3 + 1), C0[1] + dirs[:, 1] * rr]
        O[:, r] = np.c_[dirs[:, 0], 0 * A, dirs[:, 1]]
        U[:, r] = np.c_[A * 0.17, np.full(K, q * height)]
        Cc[:, r] = np.c_[0.5 + 0.5 * fold * bulge, 0 * A, 0 * A]
    v = P.reshape(-1, 3)
    f = orient(v, tube_grid(P, None, None, True), O.reshape(-1, 3))
    w = np.zeros((len(v), nb + len(EXTRA)))
    w[:, PEL] = 0.6
    w[:, NAMES.index("spine_01")] = 0.4
    return [v, f, U.reshape(-1, 2), Cc.reshape(-1, 3), w], rad, dirs


items = []
band, rad, dirs = sash(0.075 if HERO else 0.035, HERO)
items.append(band)
if HERO:
    # Nœud dans le dos, un peu à droite, et deux pans qui tombent sur la jupe.
    a0 = np.deg2rad(180 + 24)
    i0 = int(round(a0 / TAU * 72)) % 72
    base = np.array([C0[0] + dirs[i0, 0] * rad[i0], WAIST, C0[1] + dirs[i0, 1] * rad[i0]])
    o = np.array([dirs[i0, 0], 0, dirs[i0, 1]])
    s = np.cross([0, 1, 0], o)
    m, n = 22, 14
    P = np.zeros((m, n + 1, 3)); O = np.zeros_like(P); C = np.zeros((m, n + 1, 3)); U = np.zeros((m, n + 1, 2))
    for i in range(m):
        for j in range(n + 1):
            th, ph = TAU * i / m, np.pi * j / n
            dd = np.array([np.sin(ph) * np.cos(th), np.cos(ph), np.sin(ph) * np.sin(th)])
            fold = np.sin(dd[0] * 9 + dd[1] * 4)
            rr = 1 + 0.09 * fold
            P[i, j] = base + o * 0.018 + s * dd[0] * 0.034 * rr + np.array([0, 1, 0]) * dd[1] * 0.043 * rr + o * dd[2] * 0.024 * rr
            O[i, j] = s * dd[0] + np.array([0, 1, 0]) * dd[1] + o * dd[2]
            C[i, j] = [0.5 + 0.5 * fold, 0, 0]; U[i, j] = [th * 0.03, ph * 0.03]
    v = P.reshape(-1, 3)
    w = np.zeros((len(v), nb + len(EXTRA))); w[:, PEL] = 0.6; w[:, NAMES.index("spine_01")] = 0.4
    items.append([v, orient(v, tube_grid(P, None, None, True), O.reshape(-1, 3)), U.reshape(-1, 2), C.reshape(-1, 3), w])
    for da, length, wid, ph in ((-0.16, 0.36, 0.034, 0.0), (0.13, 0.29, 0.031, 1.7)):
        L, S = 26, 11
        P = np.zeros((L, S, 3)); C = np.zeros((L, S, 3)); U = np.zeros((L, S, 2)); O = np.zeros_like(P)
        for i in range(L):
            q = i / (L - 1)
            y = WAIST - 0.02 - length * q
            a = a0 + da * (0.35 + 0.9 * q)
            dv = np.array([np.sin(a), np.cos(a)])
            near = V[(abs(V[:, 1] - y) < 0.03)][:, [0, 2]] - C0
            near = near[(near @ dv) / np.linalg.norm(near, axis=1) > 0.965]
            r = (near @ dv).max() if len(near) else 0.2
            r = max(r, 0.0) + 0.012 + 0.012 * (1 - q)
            sd = np.array([dv[1], 0, -dv[0]])
            for j in range(S):
                x = j / (S - 1) * 2 - 1
                spread = 0.45 + 0.55 * min(1, q * 2.2)
                fold = np.cos(x * np.pi * 1.5 + ph) * (1 - 0.35 * q)
                P[i, j] = np.array([C0[0], y, C0[1]]) + np.array([dv[0], 0, dv[1]]) * (r + 0.007 * fold) + sd * x * wid * spread
                O[i, j] = [dv[0], 0, dv[1]]
                C[i, j] = [0.5 + 0.5 * fold, 1.0 if q > 0.9 else 0.0, 0]; U[i, j] = [x * wid, q * length]
        v = P.reshape(-1, 3)
        items.append([v, orient(v, tube_grid(P, None, None, False), O.reshape(-1, 3)), U.reshape(-1, 2), C.reshape(-1, 3), dress_weights(v)])
v, f, u, c, w = merge(items)
add("Sash" if HERO else "ChitonBelt", v, f, u, c, w, EXTRA)


def around(center, e1, e2, axis, thetas, reach=0.25):
    """Rayon de la peau autour d'un axe, aux angles donnés."""
    out = []
    for th in thetas:
        dv = e1 * np.cos(th) + e2 * np.sin(th)
        # De l'extérieur vers l'axe : la peau visible, pas l'intérieur des doigts.
        hit = body_bvh.ray_cast(Vector(center + dv * reach), Vector(-dv), reach)
        out.append(reach - hit[3] if hit[0] is not None else np.nan)
    out = np.array(out)
    if np.isnan(out).any():
        ok = ~np.isnan(out)
        out = np.interp(np.arange(len(out)), np.flatnonzero(ok), out[ok]) if ok.any() else np.full(len(out), 0.04)
    return out


X, Y, Z = np.eye(3)
leather, sole = [], []
for sx, sd in ((1, "l"), (-1, "r")):
    # Sandales : lanières croisées autour du mollet, cou-de-pied, orteils.
    knee, ankle, ball = REST["calf_" + sd], REST["foot_" + sd], REST["ball_" + sd]
    ax = lambda y: np.array([np.interp(y, [ankle[1], knee[1]], [ankle[0], knee[0]]), y, np.interp(y, [ankle[1], knee[1]], [ankle[2] + 0.012, knee[2]])])
    def skin_path(ys, ths, lift=0.001):
        p, o = [], []
        for y, th in zip(ys, ths):
            c = ax(y)
            r = around(c, Z, X, Y, [th], 0.1)[0]
            dv = Z * np.cos(th) + X * np.sin(th)
            p.append(c + dv * (r + lift)); o.append(dv)
        return np.array(p), np.array(o)
    if HERO:
        for turn, phase in ((1, 0.0), (-1, 0.0)):
            t = np.linspace(0, 1, 90)
            p, o = skin_path(0.125 + 0.215 * t, phase + turn * TAU * 1.5 * t, 0.001 + 0.0012 * (turn > 0))
            tan = np.gradient(p, axis=0); tan /= np.linalg.norm(tan, axis=1, keepdims=True)
            leather.append((*strap(p, o, np.cross(o, tan), 0.0058, 0.0028, False), "leg"))
    for y, half in (((0.345, 0.010), (0.118, 0.0085)) if HERO else ((0.118, 0.007),)):
        th = np.arange(40) * TAU / 40
        p, o = skin_path(np.full(40, y), th, 0.0015)
        leather.append((*strap(p, o, np.tile(Y, (40, 1)), half, 0.0034, True), "leg"))
    for z, half, tilt in ((ball[2] + 0.012, 0.009, 0.0), (ball[2] - 0.045, 0.006, 0.0), (ball[2] - 0.075, 0.006, 0.15)):
        th = np.linspace(-0.12, np.pi + 0.12, 26)
        c = np.array([ankle[0], 0.012, z])
        up = Y * np.cos(tilt) - Z * np.sin(tilt)
        r = around(c, X, up, Z, th, 0.13)
        o = X * np.cos(th)[:, None] + up * np.sin(th)[:, None]
        leather.append((*strap(c + o * (r + 0.0015)[:, None], o, np.tile(np.cross(X, up), (26, 1)), half, 0.003, False), "foot"))
    # Semelle : contour du pied élargi, 13 mm de cuir.
    ft = BV[(BV[:, 1] < 0.03) & (BV[:, 0] * sx > 0)]
    c = np.array([ft[:, 0].mean(), (ft[:, 2].min() + ft[:, 2].max()) / 2])
    A = np.arange(44) * TAU / 44
    dd = np.c_[np.sin(A), np.cos(A)]
    r = hull_radius(ft[:, [0, 2]] - c, dd)
    rows = [(0.0, 0.006), (0.96, 0.006), (1.0, 0.003), (1.0, -0.008), (0.97, -0.011), (0.0, -0.011)]
    P = np.zeros((44, len(rows), 3)); O = np.zeros_like(P)
    for k, (s, y) in enumerate(rows):
        q = dd * ((r + 0.007) * s)[:, None]
        P[:, k] = np.c_[c[0] + q[:, 0], np.full(44, y), c[1] + q[:, 1]]
        O[:, k] = np.c_[dd[:, 0] * (s > 0.5), np.full(44, [1, 1, .3, -.3, -1, -1][k]), dd[:, 1] * (s > 0.5)]
    v = P.reshape(-1, 3)
    leather.append((v, orient(v, tube_grid(P, None, None, True), O.reshape(-1, 3)), np.c_[v[:, 0], v[:, 2]], "sole"))
    if HERO:
        # Brassards de cuir lacés : coque épaisse de l'avant-bras, bords roulés.
        el, wr = REST["lowerarm_" + sd], REST["hand_" + sd]
        xs = np.linspace(0.36, 0.86, 17)
        th = np.arange(36) * TAU / 36
        P = np.zeros((36, 19, 3)); O = np.zeros_like(P); 
        for k in range(19):
            q = xs[min(max(k - 1, 0), 16)]
            cc = el + (wr - el) * q
            rr = around(cc, Y, Z, X, th, 0.12)
            rr = np.minimum(rr, np.median(rr) * 1.35)
            edge = k in (0, 18)
            lip = 0.0022 if k in (1, 2, 16, 17) else 0.0
            dv = Y * np.cos(th)[:, None] + Z * np.sin(th)[:, None]
            P[:, k] = cc + dv * (rr + (-0.002 if edge else 0.0048 + lip))[:, None]
            O[:, k] = dv
        v = P.reshape(-1, 3)
        leather.append((v, orient(v, tube_grid(P, None, None, True), O.reshape(-1, 3)), np.c_[v[:, 0], np.tile(np.repeat(th, 1)[:, None], (1, 19)).reshape(-1) * 0.045], "arm"))
        for q in (0.46, 0.6, 0.74):
            cc = el + (wr - el) * q
            rr = around(cc, Y, Z, X, th, 0.12); rr = np.minimum(rr, np.median(rr) * 1.35)
            dv = Y * np.cos(th)[:, None] + Z * np.sin(th)[:, None]
            leather.append((*strap(cc + dv * (rr + 0.0045)[:, None], dv, np.tile(X, (36, 1)), 0.0055, 0.0028, True), "cord"))
out = []
for v, f, u, kind in leather:
    if kind == "sole":
        w = np.zeros((len(v), nb))
        s = np.where(v[:, 0] > 0, 0, 1)
        t = np.clip((v[:, 2] - (REST["ball_l"][2] - 0.02)) / 0.04, 0, 1)
        for q, sd in ((0, "l"), (1, "r")):
            w[s == q, NAMES.index("ball_" + sd)] = t[s == q]
            w[s == q, NAMES.index("foot_" + sd)] = 1 - t[s == q]
    else:
        w = body_weights(v)
    tone = {"sole": 0.35, "arm": 0.75, "cord": 0.45}.get(kind, 0.55)
    out.append([v, f, u, np.tile([tone, 0, 0], (len(v), 1)), pad(w)])
v, f, u, c, w = merge(out)
add("Leather", v, f, u, c, w, EXTRA)

if HERO:
    # Harnais de la Forge : deux sangles en X par-dessus l'étoffe, un maillage par palier.
    allv = np.r_[V[(V[:, 1] > WAIST)], BV[(BV[:, 1] > 1.0) & (abs(BV[:, 0]) < 0.24) & (BV[:, 1] < 1.56)]]
    dress_tree = cKDTree(V)
    for tier in range(1, 5):
        items = []
        half = 0.017 + 0.0045 * tier
        for sx in (1, -1):
            e = np.array([-sx * np.sin(0.62), np.cos(0.62), 0.0])
            nrm = np.cross(Z, e)
            c = np.array([0.0, 1.30, C0[1] + 0.005])
            rel = allv - c
            near = rel[abs(rel @ nrm) < half + 0.012]
            K = 72 + 12 * tier
            th = np.arange(K) * TAU / K
            dd = np.c_[np.cos(th), np.sin(th)]
            r = hull_radius(np.c_[near @ Z, near @ e], dd)
            o = Z * dd[:, :1] + e * dd[:, 1:]
            p = c + o * (r + 0.004 + (0.004 if sx > 0 else 0))[:, None]
            v, f, u = strap(p, o, np.tile(nrm, (K, 1)), half, 0.0045, True)
            w = dress_weights(v) if False else pad(body_weights(v, 16))
            items.append([v, f, u, np.tile([0.6, 0, 0], (len(v), 1)), w])
        v, f, u, c_, w = merge(items)
        add(f"Harness{tier}", v, f, u, c_, w, EXTRA)

    # Gantelets et cnémides de la Forge : coques à bords roulés, plus longues à chaque palier.
    def shell(ring_at, qs, lift, rib):
        """ring_at(q) → (points, directions) ; q de 0 à 1 le long du membre."""
        R = len(qs)
        P, O = [], []
        for k in range(R + 2):
            q = qs[min(max(k - 1, 0), R - 1)]
            p, o = ring_at(q)
            e = min(abs(q - qs[0]), abs(qs[-1] - q)) / abs(qs[-1] - qs[0])
            rim = 0.0035 * np.exp(-(e / 0.035) ** 2) + 0.002 * np.exp(-((e - 0.12) / 0.02) ** 2)
            up = lift + rim + rib(q, len(p))
            P.append(p + o * np.reshape(0.002 if k in (0, R + 1) else up, (-1, 1))); O.append(o)
        P, O = np.stack(P, 1), np.stack(O, 1)
        v = P.reshape(-1, 3)
        return v, orient(v, tube_grid(P, None, None, True), O.reshape(-1, 3)), v[:, :2].copy()

    for tier in range(1, 5):
        arms, legs = [], []
        for sx, sd in ((1, "l"), (-1, "r")):
            el, wr = REST["lowerarm_" + sd], REST["hand_" + sd]
            th = np.arange(40) * TAU / 40
            def arm_ring(q):
                cc = el + (wr - el) * q
                rr = around(cc, Y, Z, X, th, 0.12)
                rr = np.minimum(rr, np.median(rr) * 1.3)
                rr = np.maximum(rr, np.convolve(np.r_[rr[-3:], rr, rr[:3]], np.ones(7) / 7, "valid"))
                dv = Y * np.cos(th)[:, None] + Z * np.sin(th)[:, None]
                return cc + dv * rr[:, None], dv
            start = 1 - (0.42 + 0.12 * tier)
            v, f, u = shell(arm_ring, np.linspace(start, 0.95, 12 + 4 * tier), 0.012, lambda q, n: 0.0)
            arms.append([v, f, u, np.ones((len(v), 3)), pad(body_weights(v))])
            knee, ankle = REST["calf_" + sd], REST["foot_" + sd]
            lo, hi = ankle[1] + 0.06, min(knee[1] - 0.025, ankle[1] + 0.21 + 0.055 * tier)
            def leg_ring(q):
                y = lo + (hi - lo) * q
                cc = np.array([np.interp(y, [ankle[1], knee[1]], [ankle[0], knee[0]]), y, np.interp(y, [ankle[1], knee[1]], [ankle[2] + 0.012, knee[2]])])
                rr = around(cc, Z, X, Y, th, 0.1)
                rr = np.maximum(rr, np.convolve(np.r_[rr[-3:], rr, rr[:3]], np.ones(7) / 7, "valid"))
                dv = Z * np.cos(th)[:, None] + X * np.sin(th)[:, None]
                return cc + dv * rr[:, None], dv
            # Arête du tibia, comme sur les cnémides de bronze.
            ridge = lambda q, n: 0.007 * np.exp(-(np.minimum(th, TAU - th) / 0.2) ** 2)
            v, f, u = shell(leg_ring, np.linspace(0, 1, 14 + 4 * tier), 0.015, ridge)
            legs.append([v, f, u, np.ones((len(v), 3)), pad(body_weights(v))])
        add(f"Gauntlet{tier}", *merge(arms), EXTRA)
        add(f"Greave{tier}", *merge(legs), EXTRA)

# --- Peau couverte : à rentrer d'un centimètre pour qu'elle ne perce jamais l'étoffe ------
cover = BVHTree.FromPolygons([tuple(p) for p in V], [tuple(map(int, q)) for q in F])
BN = normals(BV, BF)
hidden = np.zeros(len(BV))
for i, (p, n) in enumerate(zip(BV, BN)):
    if 0.62 < p[1] < 1.56 or not HERO:
        hit = cover.ray_cast(Vector(p - n * 0.004), Vector(n), 0.16)
        hidden[i] = 1.0 if hit[0] is not None else 0.0
adj = np.unique(np.sort(np.r_[BF[:, [0, 1]], BF[:, [1, 2]], BF[:, [2, 0]]], 1), axis=0)
for _ in range(2):  # bords : laisser une marge de peau intacte
    h = hidden.copy()
    np.minimum.at(h, adj[:, 0], hidden[adj[:, 1]])
    np.minimum.at(h, adj[:, 1], hidden[adj[:, 0]])
    hidden = h

# --- Écriture ------------------------------------------------------------------------------
index, blob = {"waist": WAIST, "y0": Y0, "seg": SEG, "skirt": skirt_bones, "bones": NAMES, "extra": EXTRA, "parts": {}}, b""
def put(a, t):
    global blob
    a = np.ascontiguousarray(a, t); o = len(blob); blob += a.tobytes(); return [o, a.nbytes]
index["hidden"] = {"pos": put(BV[hidden > 0], np.float32)}
for name, p in parts.items():
    index["parts"][name] = {"count": len(p["v"]), "v": put(p["v"], np.float32), "n": put(p["n"], np.float32),
        "t": put(np.c_[p["t"], np.ones(len(p["v"]))], np.float32), "uv": put(p["uv"], np.float32), "c": put(np.c_[p["c"], np.ones(len(p["v"]))], np.float32),
        "b": put(p["b"], np.int32), "w": put(p["w"], np.float32), "i": put(p["f"][:, ::-1], np.int32)}
    print(name, len(p["v"]), "sommets", len(p["f"]), "triangles")
json.dump(index, open(OUT + ".json", "w"))
open(OUT + ".bin", "wb").write(blob)
np.savez(OUT + "_apercu.npz", v=np.concatenate([p["v"] for k, p in parts.items() if k != "Harness1" and k!="Harness3" and k!="Harness4"]), n=0)
print("peau couverte", int(hidden.sum()), "/", len(BV))

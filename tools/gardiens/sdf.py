"""Sculpture par champs de distance : formes fondues les unes dans les autres, puis surface (marching cubes)."""
import numpy as np
from scipy import ndimage


def lisse(a, b, k):
    """Union fondue de deux champs (rayon de raccord k)."""
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b + (a - b) * h - k * h * (1 - h)


def creuse(a, b, k):
    """Retire b de a avec un bord arrondi."""
    return -lisse(-a, b, k)


def bruit(p, echelle, graine=0):
    """Bruit de valeur 3D lissé, ~[-1, 1]."""
    r = np.random.RandomState(graine).rand(32, 32, 32).astype(np.float32) * 2 - 1
    q = (np.asarray(p) / echelle).reshape(-1, 3).T
    return ndimage.map_coordinates(r, q, order=1 if q.shape[1] > 4_000_000 else 3, mode="grid-wrap",
                                   prefilter=True).reshape(np.asarray(p).shape[:-1])


def fbm(p, echelle, octaves=4, graine=0):
    s, a, t = 0, 1.0, 0
    for k in range(octaves):
        s = s + a * bruit(p, echelle / 2 ** k, graine + k)
        t += a
        a *= 0.5
    return s / t


class Bloc:
    """Champ échantillonné sur une grille ; chaque forme n'est calculée que dans sa boîte."""

    def __init__(self, lo, hi, pas):
        self.lo = np.array(lo, float)
        self.pas = pas
        self.n = np.ceil((np.array(hi) - self.lo) / pas).astype(int) + 1
        self.d = np.full(self.n, 1.0, np.float32)

    def _boite(self, lo, hi, marge):
        a = np.clip(np.floor((np.array(lo) - marge - self.lo) / self.pas).astype(int), 0, self.n)
        b = np.clip(np.ceil((np.array(hi) + marge - self.lo) / self.pas).astype(int) + 1, 0, self.n)
        s = tuple(slice(i, j) for i, j in zip(a, b))
        g = [self.lo[i] + self.pas * np.arange(a[i], b[i], dtype=np.float32) for i in range(3)]
        return s, np.stack(np.meshgrid(*g, indexing="ij"), -1).astype(np.float32)

    def forme(self, f, lo, hi, k=0.02, mode="plus"):
        s, p = self._boite(lo, hi, 0.03 + 2 * k)
        if p.size == 0:
            return
        v = f(p)
        self.d[s] = lisse(self.d[s], v, k) if mode == "plus" else creuse(self.d[s], v, k)

    def boule(self, c, r, k=0.02, mode="plus", rot=None):
        """Ellipsoïde ; r = rayon ou trois demi-axes ; rot = matrice (colonnes = axes)."""
        c = np.array(c, np.float32)
        r = np.array([r] * 3 if np.isscalar(r) else r, np.float32)
        R = np.eye(3, dtype=np.float32) if rot is None else np.array(rot, np.float32)

        def f(p):
            q = (p - c) @ R
            a = np.linalg.norm(q / r, axis=-1)
            b = np.linalg.norm(q / (r * r), axis=-1)
            return a * (a - 1) / np.maximum(b, 1e-6)
        m = float(r.max())
        self.forme(f, c - m, c + m, k, mode)

    def os(self, a, b, ra, rb, k=0.02, mode="plus", aplat=None):
        """Cône arrondi de a (rayon ra) à b (rayon rb) ; aplat = (axe, facteur) écrase la section."""
        a, b = np.array(a, np.float32), np.array(b, np.float32)

        def f(p):
            ab = b - a
            t = np.clip(((p - a) @ ab) / max(ab @ ab, 1e-9), 0, 1)
            q = p - (a + t[..., None] * ab)
            if aplat is not None:
                ax = np.array(aplat[0], np.float32)
                q = q + (q @ ax)[..., None] * ax * (1 / aplat[1] - 1)
            r = ra + (rb - ra) * t
            d = np.linalg.norm(q, axis=-1) - r
            return d * (aplat[1] if aplat is not None and aplat[1] < 1 else 1)
        m = max(ra, rb)
        self.forme(f, np.minimum(a, b) - m, np.maximum(a, b) + m, k, mode)

    def tube(self, pts, rs, k=0.02, mode="plus", pas=6):
        """Chaîne d'os lissée (Catmull-Rom)."""
        pts = np.array(pts, float)
        P, R = [], []
        for i in range(len(pts) - 1):
            p0, p1, p2, p3 = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, len(pts) - 1)]
            for j in range(pas):
                t = j / pas
                P.append(0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t ** 2 + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
                R.append(rs[i] + (rs[i + 1] - rs[i]) * t)
        P.append(pts[-1])
        R.append(rs[-1])
        P = np.array(P, np.float32)
        lo, hi = P.min(0) - max(R), P.max(0) + max(R)

        def f(p):
            d = np.full(p.shape[:-1], 9.0, np.float32)
            for a, b, ra, rb in zip(P[:-1], P[1:], R[:-1], R[1:]):
                ab = b - a
                t = np.clip(((p - a) @ ab) / max(ab @ ab, 1e-9), 0, 1)
                d = np.minimum(d, np.linalg.norm(p - (a + t[..., None] * ab), axis=-1) - (ra + (rb - ra) * t))
            return d
        self.forme(f, lo, hi, k, mode)

    def surface(self, relief=None):
        from skimage import measure
        d = np.pad(self.d, 1, constant_values=1.0)
        if relief is not None:
            m = np.abs(self.d) < 4 * self.pas
            i = np.argwhere(m)
            d[1:-1, 1:-1, 1:-1][m] += relief((self.lo + i * self.pas).astype(np.float32))
        v, f, n, _ = measure.marching_cubes(d, 0.0, spacing=(self.pas,) * 3)
        return v + self.lo - self.pas, f

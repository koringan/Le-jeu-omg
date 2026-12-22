"""Athéna : Minerve antique scannée (marbre), avec lance et bouclier de bronze façonnés pour le jeu."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from commun import *
import atlas_corps
import patine
import sdf

S = os.path.join(atlas_corps.SCANS, "Athena", "Athena")
T = 2048
R_BOUCLIER = 0.33


def tour(profil, n, nom):
    """Tour autour de Z : profil [(rayon, z)]."""
    v = [(r * math.cos(2 * math.pi * i / n), r * math.sin(2 * math.pi * i / n), z) for r, z in profil for i in range(n)]
    f = [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(len(profil) - 1) for i in range(n)]
    return objet(nom, v, f)


def bombe(r):
    return 0.075 * np.sqrt(np.clip(1 - (r / 0.90) ** 2, 0, 1)) + 0.012 * patine.pas(0.90, 0.93, r) - 0.010 * patine.pas(0.985, 1.0, r)


def motif(x, y):
    """Relief du bouclier (rayon 1) : soleil à seize rais, couronne de méandres, rebord perlé."""
    r, a = np.hypot(x, y), np.arctan2(y, x)
    h = 0.014 * patine.pas(0.155, 0.13, r)
    k = np.abs(((a / (2 * np.pi) * 16) % 1) - 0.5) * 2                 # 0 au milieu du rai
    grand = (np.floor(a / (2 * np.pi) * 16) % 2) == 0
    bout = np.where(grand, 0.60, 0.46)
    larg = np.clip((bout - r) / (bout - 0.18), 0, 1) * 0.86
    h = np.maximum(h, 0.012 * np.clip((larg - k) * 3 * r / 0.2, 0, 1) * (r > 0.18))
    for c in (0.665, 0.855):
        h = np.maximum(h, 0.008 * patine.pas(0.014, 0.006, np.abs(r - c)))
    # Méandre dans la couronne 0,69-0,83.
    u, w = (a / (2 * np.pi) * 24) % 1, (r - 0.69) / 0.14
    grille = ["111111", "100001", "101101", "101001", "101111", "100000"]
    i, j = np.clip((u * 6).astype(int), 0, 5), np.clip((w * 6).astype(int), 0, 5)
    m = np.array([[c == "1" for c in l] for l in grille])[5 - j, i] & (w > 0) & (w < 1)
    h = np.maximum(h, 0.007 * m)
    p = (a / (2 * np.pi) * 64) % 1 - 0.5
    d = np.hypot(p * 2 * np.pi * 0.955 / 64, r - 0.955)
    return h + 0.012 * np.sqrt(np.clip(1 - (d / 0.034) ** 2, 0, 1))


def bouclier(fin):
    if fin:
        nr, na = 260, 1024
        r = np.linspace(0.002, 1, nr)[:, None]
        a = np.linspace(0, 2 * np.pi, na, endpoint=False)[None]
        x, y = r * np.cos(a), r * np.sin(a)
        from scipy import ndimage
        z = bombe(r) + ndimage.gaussian_filter(motif(x, y), (0.7, 0.7), mode=("nearest", "wrap"))
        v = np.stack([x, y, z], -1).reshape(-1, 3) * (R_BOUCLIER, R_BOUCLIER, R_BOUCLIER)
        i = np.arange((nr - 1) * na).reshape(nr - 1, na)
        k = np.roll(i, -1, 1)
        return objet("fin", v, np.stack([i, i + na, k + na, k], -1).reshape(-1, 4))
    p = [(r, float(bombe(np.array(r)))) for r in np.linspace(0.002, 0.88, 12)] + [(0.91, 0.010), (0.94, 0.016), (0.99, 0.008), (1.0, -0.01), (0.985, -0.035), (0.90, -0.025)]
    p += [(r, float(bombe(np.array(r))) - 0.03) for r in np.linspace(0.86, 0.002, 7)]
    o = tour([(r * R_BOUCLIER, z * R_BOUCLIER) for r, z in p], 72, "bas")
    o.data.flip_normals()
    return o


def lance(longueur):
    o = tour([(0.0, 0.0), (0.012, 0.05), (0.014, 0.10), (0.0115, 0.11), (0.0125, 0.4), (0.0125, longueur - 0.32), (0.011, longueur - 0.29), (0.019, longueur - 0.28),
              (0.019, longueur - 0.265), (0.012, longueur - 0.255), (0.014, longueur - 0.225)], 14, "hampe")
    # Fer en feuille de laurier, à nervure.
    v, n = [], 10
    for i in range(n + 1):
        t = i / n
        w = 0.040 * math.sin(math.pi * min(1, t * 0.86 + 0.14)) ** 0.8 * (1 - t ** 6)
        z = longueur - 0.235 + 0.235 * t
        v += [(-w, 0, z), (0, -0.011 * (1 - t), z), (w, 0, z), (0, 0.011 * (1 - t), z)]
    f = [(i * 4 + j, i * 4 + (j + 1) % 4, i * 4 + 4 + (j + 1) % 4, i * 4 + 4 + j) for i in range(n) for j in range(4)]
    fer = objet("fer", v, f, lisse=False)
    return joint([o, fer], "Lance")


if __name__ == "__main__":
    scene_vide()
    src = [o for o in importe(S + ".fbx") if o.type == "MESH"][0]
    st = applique(src)
    bpy.data.objects.remove(src)
    pose_sommets(st, sommets(st) * 100)
    st.name = "Athena"
    nor, ao, cur = lit(S + "_normals.png", T), lit(S + "_occlusion.png", T)[..., 0], lit(S + "_curvature.png", T)[..., 0]
    pos = cuit_emission(st, "Position", T).astype(np.float32)
    haut = cuit_emission(st, "Normal", T)[..., 2]
    n1, n2 = sdf.fbm(pos, 0.5, 5, 3), sdf.fbm(pos, 0.05, 3, 11)
    k = patine.mel(patine.c("cfc2a8"), patine.c("efe6d3"), 0.55 + 0.6 * n1 + 0.2 * n2)
    veine = patine.pas(0.10, 0.0, np.abs(sdf.fbm(pos * np.array([1, 1, 0.5], np.float32), 0.30, 5, 7))) * 0.16
    k = patine.mel(k, patine.c("8f8a86"), veine)
    coul = patine.pas(0.15, 0.65, sdf.fbm(pos * np.array([1, 1, 0.10], np.float32), 0.07, 3, 21) + 0.35 * (1 - ao))
    k = patine.mel(k, patine.c("8c7350"), 0.42 * coul)
    k = patine.mel(k, patine.c("6a5236"), 0.75 * patine.pas(0.72, 0.25, ao))
    k = patine.mel(k, patine.c("fbf4e4"), 0.5 * patine.pas(0.55, 0.8, cur) * patine.pas(0.4, 0.8, ao))
    rugo = np.clip(0.50 + 0.20 * coul + 0.08 * n2 + 0.15 * (1 - ao), 0, 1)
    ecrit(k, os.path.join(SORTIE, "athena_couleur.jpg"))
    ecrit(nor, os.path.join(SORTIE, "athena_normale.jpg"), 90)
    ecrit(np.stack([ao, rugo, np.zeros_like(ao)], -1), os.path.join(SORTIE, "athena_orm.jpg"))
    # Bouclier : relief cuit sur une forme simple.
    fin, bas = bouclier(True), bouclier(False)
    hampe = lance(1.95)
    hampe.location = (1.5, 0, 0)
    bpy.context.view_layer.update()
    h2 = applique(hampe)
    bpy.data.objects.remove(hampe)
    armes = joint([bas, h2], "Armes")
    deplie(armes, 50, 0.004)
    n_b = cuit(armes, "NORMAL", 1024, fin, ech=1, cage_extrusion=0.02, max_ray_distance=0.05)[..., :3]
    p_b = cuit_emission(armes, "Position", 1024).astype(np.float32)
    n_g = cuit_emission(armes, "Normal", 1024)[..., 2]
    bpy.data.objects.remove(fin)
    st.hide_render = True    # la statue, encore à l'origine, ferait de l'ombre au bouclier
    ao_b = cuit_mat(armes, "AO", 1024, matiere("ao"), 24)[..., 0]
    x, y = p_b[..., 0] / R_BOUCLIER, p_b[..., 1] / R_BOUCLIER
    sur = (np.hypot(x, y) < 1.02) & (n_g > 0.15)
    n_b[~sur | (np.abs(n_b).sum(-1) < 0.1)] = (0.5, 0.5, 1)
    ao_b = np.where(sur, ao_b, np.clip(ao_b, 0.6, 1))
    rel = np.where(sur, motif(x, y) / 0.014, 0)
    ar = np.clip(rel * 1.6 - 0.35, -0.6, 1.2)
    kb, mb, rb = patine.bronze(np.clip(ao_b, 0.45, 1), ar, p_b, np.zeros_like(ao_b))
    ecrit(kb, os.path.join(SORTIE, "armes_couleur.jpg"))
    ecrit(n_b, os.path.join(SORTIE, "armes_normale.jpg"), 92)
    ecrit(np.stack([ao_b, rb, mb], -1), os.path.join(SORTIE, "armes_orm.jpg"))
    st.hide_render = False
    # Mise en place : bouclier debout contre la jambe gauche, lance dressée contre l'épaule droite.
    p = sommets(armes)
    est_lance = p[:, 0] > 1
    q = np.empty_like(p)
    M = mathutils.Euler((math.radians(90 - 11), 0, math.radians(16)), "XYZ").to_matrix()
    pied = V((0.235, -0.235, R_BOUCLIER * 0.985))
    L = mathutils.Euler((math.radians(-3.5), math.radians(3.0), 0), "XYZ").to_matrix()
    for i in range(len(p)):
        q[i] = (L @ V(p[i] - (1.5, 0, 0)) + V((-0.285, -0.11, 0))) if est_lance[i] else (M @ V(p[i]) + pied)
    pose_sommets(armes, q)
    exporte([st, armes], os.path.join(SORTIE, "athena.glb"))
    habille_de(st, matiere("a", os.path.join(SORTIE, "athena_couleur.jpg"), os.path.join(SORTIE, "athena_normale.jpg"), rugo=0.55))
    habille_de(armes, matiere("b", os.path.join(SORTIE, "armes_couleur.jpg"), os.path.join(SORTIE, "armes_normale.jpg"), metal=0.7, rugo=0.4))
    apercu(os.path.join(TRAVAIL, "athena.jpg"), angles=(0, 40, -50, 180), taille=(560, 760))
    apercu(os.path.join(TRAVAIL, "athena_t.jpg"), angles=(0, 60, 150, 200), centre=(0, 0, 1.33), rayon=0.45, taille=(560, 560))

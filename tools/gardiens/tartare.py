"""Gardien du Tartare : reine voilée et enchaînée (« Gothic Statue », Poly Haven, CC0), pierre assombrie, et ses lampes."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from commun import *
import patine
import sdf
from athena import tour

D = os.environ.get("GOTHIQUE", "/tmp/dl")
T = 2048

if __name__ == "__main__":
    scene_vide()
    src = [o for o in importe(os.path.join(D, "gothic_statue/gothic_statue.gltf")) if o.type == "MESH"]
    st = joint([applique(o) for o in src], "Tartare")
    for o in src:
        bpy.data.objects.remove(o)
    p = sommets(st)
    p -= (np.array([(p[:, 0].min() + p[:, 0].max()) / 2, (p[:, 1].min() + p[:, 1].max()) / 2, 0]))
    p[:, 2] -= 0.0
    pose_sommets(st, p)
    k0, nor, arm = lit(os.path.join(D, "gothic_Diffuse.jpg"), T), lit(os.path.join(D, "gothic_nor_gl.jpg"), T), lit(os.path.join(D, "gothic_arm.jpg"), T)
    pos = cuit_emission(st, "Position", T).astype(np.float32)
    lum = k0 @ np.array([0.3, 0.55, 0.15], np.float32)
    lum = np.clip((lum - np.percentile(lum, 2)) / (np.percentile(lum, 98) - np.percentile(lum, 2)), 0, 1)
    n1 = sdf.fbm(pos, 0.5, 4, 3)
    # Pierre noire bleutée, usure claire gardée du scan, dépôts de cendre et reste de mousse éteinte.
    k = patine.mel(patine.c("33353c"), patine.c("c4beb2"), lum ** 1.05 * 0.95 + 0.06 * n1)
    k = patine.mel(k, k0 * 0.75, np.full_like(lum, 0.22))
    ecrit(k, os.path.join(SORTIE, "tartare_couleur.jpg"))
    ecrit(nor, os.path.join(SORTIE, "tartare_normale.jpg"), 90)
    ecrit(np.stack([arm[..., 0], np.clip(arm[..., 1] * 0.95, 0, 1), np.zeros_like(lum)], -1), os.path.join(SORTIE, "tartare_orm.jpg"))
    # Lampe : coupe de bronze sur pied tourné, posée aux angles du socle.
    lampe = tour([(0.0, 0.0), (0.095, 0.0), (0.100, 0.018), (0.070, 0.034), (0.034, 0.055), (0.024, 0.10), (0.036, 0.125), (0.024, 0.15), (0.030, 0.19), (0.070, 0.215),
                  (0.125, 0.255), (0.150, 0.305), (0.158, 0.312), (0.150, 0.318), (0.120, 0.275), (0.0, 0.255)], 32, "Lampe")
    deplie(lampe, 50, 0.01)
    ao = cuit_mat(lampe, "AO", 512, matiere("ao"), 32)[..., 0]
    pl = cuit_emission(lampe, "Position", 512).astype(np.float32)
    kb, mb, rb = patine.bronze(ao, np.zeros_like(ao), pl * 3, np.zeros_like(ao))
    ecrit(kb, os.path.join(SORTIE, "lampe_couleur.jpg"))
    ecrit(np.stack([ao, rb, mb], -1), os.path.join(SORTIE, "lampe_orm.jpg"))
    exporte([st, lampe], os.path.join(SORTIE, "tartare.glb"))
    habille_de(st, matiere("a", os.path.join(SORTIE, "tartare_couleur.jpg"), os.path.join(SORTIE, "tartare_normale.jpg"), rugo=0.65))
    habille_de(lampe, matiere("l", os.path.join(SORTIE, "lampe_couleur.jpg"), metal=0.7, rugo=0.4))
    lampe.location = (0.7, -0.8, 0)
    apercu(os.path.join(TRAVAIL, "tartare.jpg"), angles=(0, 40, 90, 180), taille=(560, 640))

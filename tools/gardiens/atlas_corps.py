"""Atlas, 1re étape : le corps du kit (CC0) un genou à terre, la sphère sur la nuque, tête d'après un buste antique.

Repère Blender : le personnage regarde -Y, sa gauche est en +X.
"""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from commun import *

SCANS = os.environ.get("SCANS", "/home/user/keijiro/threedscans/Assets/ThreeDScans")


def pose(arm):
    pb = arm.pose.bones

    def tourne(nom, q):
        b = pb[nom]
        h = b.head.copy()
        b.matrix = mathutils.Matrix.Translation(h) @ q.to_matrix().to_4x4() @ mathutils.Matrix.Translation(-h) @ b.matrix
        bpy.context.view_layer.update()

    def vise(nom, enfant, d):
        cur = (pb[enfant].head - pb[nom].head).normalized()
        tourne(nom, cur.rotation_difference(V(d).normalized()))

    def roule(nom, axe, deg):
        tourne(nom, mathutils.Quaternion(V(axe).normalized(), math.radians(deg)))

    # Bassin et dos : penché en avant sous le poids, un peu tourné.
    roule("pelvis", (1, 0, 0), 14)
    vise("spine_01", "spine_02", (0.02, -0.26, 1))
    vise("spine_02", "spine_03", (0.02, -0.34, 1))
    vise("spine_03", "neck_01", (0.0, -0.52, 1))
    vise("neck_01", "Head", (0.03, -1.0, 0.75))
    roule("Head", (1, 0, 0), -6)
    roule("Head", (0, 0, 1), 12)
    # Genou droit à terre, jambe gauche en avant.
    vise("thigh_r", "calf_r", (-0.30, -0.18, -1))
    vise("calf_r", "foot_r", (0.02, 1, -0.10))
    vise("foot_r", "ball_r", (0.0, 0.42, -1))
    vise("ball_r", "ball_leaf_r", (0.0, -1, -0.12))
    vise("thigh_l", "calf_l", (0.42, -1, 0.04))
    vise("calf_l", "foot_l", (0.02, -0.02, -1))
    vise("foot_l", "ball_l", (0.18, -1, -0.62))
    vise("ball_l", "ball_leaf_l", (0.18, -1, 0))
    # Bras : coudes hauts et ouverts, mains sur les flancs de la sphère.
    for s, c in ((1, "l"), (-1, "r")):
        vise("clavicle_" + c, "upperarm_" + c, (s, 0.05, 0.42))
        vise("upperarm_" + c, "lowerarm_" + c, (s * 1.0, -0.22, 0.34))
        vise("lowerarm_" + c, "hand_" + c, (s * -0.17, 0.34, 1))
        vise("hand_" + c, "middle_01_" + c, (s * -0.24, 0.45, 1))
        for doigt in ("index", "middle", "ring", "pinky"):
            for k in (1, 2):
                vise(f"{doigt}_0{k}_{c}", f"{doigt}_0{k+1}_{c}", (s * (-0.25 - 0.3 * k), 0.40, 1))
    return {n: arm.matrix_world @ pb[n].head for n in pb.keys()}


def corps():
    obs = importe(os.path.join(JEU, "assets/characters/ubc/Superhero_Male_FullBody.gltf"))
    arm = next(o for o in obs if o.type == "ARMATURE")
    if arm.animation_data:
        arm.animation_data_clear()
    reperes = pose(arm)
    peau = next(o for o in obs if o.name.startswith("SuperHero"))
    noms = [g.name for g in peau.vertex_groups]
    ob = applique(peau)
    if not ob.vertex_groups:
        for n in noms:
            ob.vertex_groups.new(name=n)
    for o in obs:
        bpy.data.objects.remove(o)
    ob.name = "Corps"
    modif(ob, "WELD", merge_threshold=1e-5)
    return ob, reperes


if __name__ == "__main__":
    scene_vide()
    ob, r = corps()
    habille_de(ob, matiere("peau", normale=os.path.join(JEU, "assets/characters/ubc/T_Superhero_Male_Normal.png")))
    m = (r["hand_l"] + r["hand_r"]) / 2
    print("mains", r["hand_l"], r["hand_r"], "cou", r["neck_01"], "tete", r["Head"])
    apercu(os.path.join(TRAVAIL, "corps.jpg"), angles=(0, 40, 90, 200))

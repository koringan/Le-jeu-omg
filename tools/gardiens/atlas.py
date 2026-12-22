"""Atlas : corps du kit posé, tête d'un buste antique scanné, pagne simulé, roche sculptée, sphère céleste."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from commun import *
import atlas_corps
import drape

SCANS = atlas_corps.SCANS
KIT = os.path.join(JEU, "assets/characters/ubc")


def tete(r):
    src = [o for o in importe(os.path.join(SCANS, "Plato/Plato.fbx")) if o.type == "MESH"][0]
    t = applique(src)
    bpy.data.objects.remove(src)
    pose_sommets(t, sommets(t) * 100)
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(t.data)
    # Coupe sous la barbe, en biais jusqu'à la nuque : le socle du buste disparaît.
    a, b = V((0, -0.15, 0.225)), V((0, 0.10, 0.44))
    n = V((0, -(b - a).z, (b - a).y)).normalized()
    bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=a, plane_no=n, clear_inner=True)
    bm.to_mesh(t.data)
    bm.free()
    pivot = V((0, 0.045, 0.43))
    e = 0.66
    rot = mathutils.Euler((math.radians(6), math.radians(-4), math.radians(14)), "ZXY").to_matrix()
    c = r["Head"] + V((0, 0.0, 0.015))
    pose_sommets(t, [tuple(c + rot @ ((V(p) - pivot) * e)) for p in sommets(t)])
    t.name = "Tete"
    habille_de(t, matiere("tete", normale=os.path.join(SCANS, "Plato/Plato_normals.png")))
    return t


def corps():
    ob, r = atlas_corps.corps()
    # Sans la tête du kit (celle du buste la remplace) : on garde le cou.
    import bmesh
    g = ob.vertex_groups["Head"].index
    d = (r["Head"] - r["neck_01"]).normalized()
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    poids = bm.verts.layers.deform.verify()
    out = [v for v in bm.verts if v[poids].get(g, 0) > 0.6 and (v.co - r["Head"]).dot(d) > 0.02]
    bmesh.ops.delete(bm, geom=out, context="VERTS")
    bm.to_mesh(ob.data)
    bm.free()
    habille_de(ob, matiere("peau", normale=os.path.join(KIT, "T_Superhero_Male_Normal.png")))
    return ob, r


if __name__ == "__main__":
    scene_vide()
    ob, r = corps()
    t = tete(r)
    axe = (r["spine_02"] - r["pelvis"]).normalized()
    c = r["spine_01"] + V((0, -0.01, -0.02))
    e, anneau = drape.pagne(ob, c, axe, 0.42)
    centre = V((0, 0.03, 1.985))
    objet_globe = None
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.46, location=centre, segments=48, ring_count=24)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(TRAVAIL, "atlas_brut.blend"))
    apercu(os.path.join(TRAVAIL, "atlas_brut.jpg"), angles=(0, 40, 90, 200))

"""Couture hors ligne : drape un vêtement grec sur un corps du kit (Blender, simulation de tissu).

Usage : python drape.py <exomis|chiton_m|chiton_f> <sortie.npz> [images]
Deux nappes (devant, dos) cousues sur les côtés et à l'épaule, serrées à la taille,
tombent sur le corps en pose T. Le résultat (sommets, triangles) est
repris par habille.py, qui pose les poids et les accessoires.
Repère Blender : X = gauche du personnage, -Y = face, Z = haut.
"""
import sys
import numpy as np
import bpy

KIND, OUT = sys.argv[1], sys.argv[2]
FRAMES = int(sys.argv[3]) if len(sys.argv) > 3 else 110
ROOT = __file__.rsplit("/tools/", 1)[0] + "/SISYPHUS_V9_2/assets/characters/ubc/"
P = {
    # hem : ourlet ; half : demi-largeurs (ourlet, poitrine) ; waist : hauteur de ceinture
    "exomis": dict(body="Superhero_Male_FullBody", hem=0.62, half=(0.47, 0.37), arm=1.37, waist=1.075, cinch=0.5,
                   top=[(-0.37, 1.34), (-0.27, 1.37), (0.09, 1.60), (0.235, 1.60), (0.30, 1.42), (0.37, 1.37)], sew=[(0.09, 0.235)], nu=96, nv=90),
    "chiton_m": dict(body="Superhero_Male_FullBody", hem=0.20, half=(0.47, 0.40), arm=1.34, waist=1.05, cinch=0.52,
                     top=[(-0.40, 1.36), (-0.33, 1.56), (-0.10, 1.60), (0.10, 1.60), (0.33, 1.56), (0.40, 1.36)], sew=[(-0.34, -0.09), (0.09, 0.34)], nu=84, nv=120),
    "chiton_f": dict(body="Superhero_Female_FullBody", hem=0.14, half=(0.44, 0.37), arm=1.26, waist=1.04, cinch=0.52,
                     top=[(-0.37, 1.28), (-0.30, 1.47), (-0.09, 1.51), (0.09, 1.51), (0.30, 1.47), (0.37, 1.28)], sew=[(-0.31, -0.08), (0.08, 0.31)], nu=84, nv=120),
}[KIND]

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=ROOT + P["body"] + ".gltf")
body = max((o for o in bpy.data.objects if o.type == "MESH" and "Icosphere" not in o.name), key=lambda o: len(o.data.vertices))
# Corps nu fusionné (coutures UV soudées) dans l'espace du monde, seul obstacle du tissu.
dg = bpy.context.evaluated_depsgraph_get()
me = bpy.data.meshes.new_from_object(body.evaluated_get(dg))
me.transform(body.matrix_world)
for o in list(bpy.data.objects):
    bpy.data.objects.remove(o)
col = bpy.data.objects.new("corps", me)
bpy.context.collection.objects.link(col)
bpy.context.view_layer.objects.active = col
col.select_set(True)
bpy.ops.object.mode_set(mode="EDIT")
bpy.ops.mesh.select_all(action="SELECT")
bpy.ops.mesh.remove_doubles(threshold=0.0005)
bpy.ops.object.mode_set(mode="OBJECT")
V = np.array([v.co[:] for v in col.data.vertices])
print("corps", len(V), V.min(0), V.max(0))
for z in (0.7, 0.85, 1.0, 1.05, 1.2, 1.35, 1.45, 1.5, 1.55):
    s = V[(abs(V[:, 2] - z) < 0.02) & (abs(V[:, 0]) < 0.24)]
    if len(s):
        print("z", z, "x", s[:, 0].max().round(3), "y", s[:, 1].min().round(3), s[:, 1].max().round(3))
col.modifiers.new("Collision", "COLLISION")
col.collision.thickness_outer = 0.006
col.collision.cloth_friction = 12.0

nu, nv = P["nu"], P["nv"]
tx = np.array([p[0] for p in P["top"]])
tz = np.array([p[1] for p in P["top"]])
# Vêtement déjà cousu, en tente au-dessus du corps : deux nappes (devant, dos) qui se
# rejoignent sur les côtés et sur les épaules.
U = np.sin(np.linspace(-1, 1, nu) * np.pi / 2 * 0.9) / np.sin(np.pi / 2 * 0.9)
SHOULDER = max(tz)
grid = np.zeros((2, nv, nu), int)
verts, faces = [], []
for s, side in enumerate((-1, 1)):
    for j in range(nv):
        v = j / (nv - 1)
        for i, u in enumerate(U):
            xt = u * P["half"][1]
            sewn = any(a <= xt <= b for a, b in P["sew"])
            if s == 1 and (i in (0, nu - 1) or (j == nv - 1 and sewn)):
                grid[s, j, i] = grid[0, j, i]
                continue
            zt = np.interp(xt, tx, tz)
            z = P["hem"] + (zt - P["hem"]) * v
            w = np.interp(z, [P["hem"], P["arm"]], P["half"])
            near = np.sqrt(np.clip((SHOULDER + 0.002 - z) / 0.16, 0, 1))
            depth = 0.23 * near * np.sqrt(max(0.0, 1 - abs(u) ** 3)) if z > P["arm"] - 0.1 else 0.23 * np.sqrt(max(0.0, 1 - abs(u) ** 3))
            if j == nv - 1 and sewn:
                depth = 0.0
            yc = np.interp(z, [P["arm"], SHOULDER], [0.02, 0.065])
            grid[s, j, i] = len(verts)
            verts.append((u * w, yc + side * depth, z))
for s in (0, 1):
    for j in range(nv - 1):
        for i in range(nu - 1):
            q = [int(grid[s, j, i]), int(grid[s, j, i + 1]), int(grid[s, j + 1, i + 1]), int(grid[s, j + 1, i])]
            faces.append(q if s == 0 else q[::-1])
m = bpy.data.meshes.new("tissu")
m.from_pydata(verts, [], faces)
cloth = bpy.data.objects.new("tissu", m)
bpy.context.collection.objects.link(cloth)
vg = cloth.vertex_groups.new(name="serre")
for k, v in enumerate(verts):
    d = abs(v[2] - P["waist"])
    if d < 0.03:
        vg.add([k], 1.0 - 0.5 * d / 0.03, "REPLACE")
# Exomis : une seule épaule la porte ; la couture y est agrafée (fibule), sinon elle glisse.
pin = cloth.vertex_groups.new(name="fibule")
if KIND == "exomis":
    for i, u in enumerate(U):
        if any(a <= u * P["half"][1] <= b for a, b in P["sew"]):
            k = int(grid[0, nv - 1, i])
            x = verts[k][0]
            near = V[(abs(V[:, 0] - x) < 0.02) & (V[:, 2] > 1.4) & (V[:, 2] < 1.6)]
            near = near[near[:, 2] > near[:, 2].max() - 0.03]
            m.vertices[k].co = (x, near[:, 1].mean(), near[:, 2].max() + 0.012)
            pin.add([k], 1.0, "REPLACE")
mod = cloth.modifiers.new("Cloth", "CLOTH")
c = mod.settings
if KIND == "exomis":
    c.vertex_group_mass = "fibule"
c.quality = 6
c.mass = 0.25
c.tension_stiffness = 18
c.compression_stiffness = 18
c.shear_stiffness = 6
c.bending_stiffness = 0.15 if KIND == "exomis" else 0.4
c.air_damping = 1.5
c.vertex_group_shrink = "serre"
c.shrink_min = 0.0
c.shrink_max = P["cinch"]
cs = mod.collision_settings
cs.collision_quality = 4
cs.distance_min = 0.004
cs.use_self_collision = True
cs.self_distance_min = 0.003
mod.point_cache.frame_start = 1
mod.point_cache.frame_end = FRAMES
sc = bpy.context.scene
sc.frame_start, sc.frame_end = 1, FRAMES
for f in range(1, FRAMES + 1):
    sc.frame_set(f)
    if f % 20 == 0:
        dg = bpy.context.evaluated_depsgraph_get()
        e = np.array([v.co[:] for v in cloth.evaluated_get(dg).data.vertices])
        print(f, e.min(0).round(3), e.max(0).round(3), flush=True)
np.savez(OUT, v=e, faces=np.array(faces), grid=grid, body_v=V,
         body_f=np.array([list(p.vertices)[:3] for p in col.data.polygons if True]))

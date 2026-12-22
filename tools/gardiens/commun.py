"""Outils partagés par les ateliers des gardiens (Blender en module Python : pip install bpy)."""
import math
import os

import bpy
import mathutils
import numpy as np

V = mathutils.Vector
RACINE = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
JEU = os.path.join(RACINE, "SISYPHUS_V9_2")
SORTIE = os.path.join(JEU, "assets", "guardians")
TRAVAIL = os.environ.get("TRAVAIL", "/tmp/gardiens")
os.makedirs(TRAVAIL, exist_ok=True)


def scene_vide():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.use_denoising = False
    return sc


def importe(chemin):
    avant = set(bpy.data.objects)
    if chemin.endswith(".fbx"):
        bpy.ops.preferences.addon_enable(module="io_scene_fbx")
        bpy.ops.import_scene.fbx(filepath=chemin)
    else:
        bpy.ops.import_scene.gltf(filepath=chemin)
    bpy.context.view_layer.update()
    return [o for o in bpy.data.objects if o not in avant]


def seul(ob):
    for o in bpy.context.selected_objects:
        o.select_set(False)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob


def applique(ob):
    """Transformations et modificateurs figés dans le maillage."""
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg), preserve_all_data_layers=True, depsgraph=dg)
    me.transform(ob.matrix_world)
    neuf = bpy.data.objects.new(ob.name + "_fige", me)
    bpy.context.scene.collection.objects.link(neuf)
    return neuf


def objet(nom, verts, faces, lisse=True):
    me = bpy.data.meshes.new(nom)
    me.from_pydata([tuple(v) for v in verts], [], [tuple(int(i) for i in f) for f in faces])
    me.update()
    if lisse:
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    ob = bpy.data.objects.new(nom, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def sommets(ob):
    a = np.empty(len(ob.data.vertices) * 3)
    ob.data.vertices.foreach_get("co", a)
    return a.reshape(-1, 3)


def pose_sommets(ob, a):
    ob.data.vertices.foreach_set("co", np.asarray(a, dtype=np.float64).ravel())
    ob.data.update()


def modif(ob, genre, **kw):
    m = ob.modifiers.new(genre, genre)
    for k, v in kw.items():
        setattr(m, k, v)
    seul(ob)
    bpy.ops.object.modifier_apply(modifier=m.name)


def joint(obs, nom):
    seul(obs[0])
    for o in obs:
        o.select_set(True)
    bpy.ops.object.join()
    obs[0].name = nom
    return obs[0]


def deplie(ob, angle=60.0, marge=0.004):
    seul(ob)
    if not ob.data.uv_layers:
        ob.data.uv_layers.new(name="UVMap")
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(angle), island_margin=marge)
    bpy.ops.object.mode_set(mode="OBJECT")


def image(nom, taille, donnees=True):
    im = bpy.data.images.new(nom, taille, taille, float_buffer=True)
    if donnees:
        im.colorspace_settings.name = "Non-Color"
    return im


def pixels(im):
    a = np.empty(im.size[0] * im.size[1] * 4, dtype=np.float32)
    im.pixels.foreach_get(a)
    return a.reshape(im.size[1], im.size[0], 4)[::-1]


def cuit(ob, genre, taille, source=None, marge=12, ech=24, **kw):
    """Cuit une carte (AO, NORMAL, EMIT) sur les UV de `ob` ; `source` = version détaillée."""
    sc = bpy.context.scene
    sc.cycles.samples = ech
    im = image("cuit", taille)
    mat = bpy.data.materials.new("cuisson")
    mat.use_nodes = True
    noeud = mat.node_tree.nodes.new("ShaderNodeTexImage")
    noeud.image = im
    mat.node_tree.nodes.active = noeud
    anciens = list(ob.data.materials)
    ob.data.materials.clear()
    ob.data.materials.append(mat)
    seul(ob)
    if source is not None:
        source.select_set(True)
        bpy.context.view_layer.objects.active = ob
        kw.setdefault("cage_extrusion", 0.02)
    bpy.ops.object.bake(type=genre, use_selected_to_active=source is not None, margin=marge, **kw)
    a = pixels(im).copy()
    ob.data.materials.clear()
    for m in anciens:
        ob.data.materials.append(m)
    bpy.data.images.remove(im)
    return a


def ecrit(a, chemin, qualite=88):
    from PIL import Image
    a = np.clip(np.asarray(a)[..., :3], 0, 1)
    os.makedirs(os.path.dirname(chemin), exist_ok=True)
    Image.fromarray((a * 255 + 0.5).astype(np.uint8)).save(chemin, quality=qualite)


def lit(chemin, taille=None):
    from PIL import Image
    im = Image.open(chemin).convert("RGB")
    if taille:
        im = im.resize((taille, taille), Image.LANCZOS)
    return np.asarray(im, dtype=np.float32) / 255.0


def matiere(nom, couleur=None, normale=None, base=(0.6, 0.6, 0.6), metal=0.0, rugo=0.6):
    """Matière d'aperçu (le jeu pose les siennes)."""
    m = bpy.data.materials.new(nom)
    m.use_nodes = True
    n = m.node_tree
    p = n.nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*base, 1)
    p.inputs["Metallic"].default_value = metal
    p.inputs["Roughness"].default_value = rugo
    if couleur:
        t = n.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(couleur)
        n.links.new(t.outputs[0], p.inputs["Base Color"])
    if normale:
        t = n.nodes.new("ShaderNodeTexImage")
        t.image = bpy.data.images.load(normale)
        t.image.colorspace_settings.name = "Non-Color"
        k = n.nodes.new("ShaderNodeNormalMap")
        n.links.new(t.outputs[0], k.inputs["Color"])
        n.links.new(k.outputs[0], p.inputs["Normal"])
    return m


def habille_de(ob, mat):
    ob.data.materials.clear()
    ob.data.materials.append(mat)


def apercu(chemin, angles=(0, 40, 90, 180), centre=None, rayon=None, haut=0.1, ech=16, taille=(420, 560), col=None):
    """Planche d'aperçu : une vue par angle, soleil rasant et ciel."""
    from PIL import Image
    sc = bpy.context.scene
    obs = [o for o in sc.objects if o.type == "MESH" and not o.hide_render]
    pts = [o.matrix_world @ V(c) for o in obs for c in o.bound_box]
    lo = V([min(p[i] for p in pts) for i in range(3)])
    hi = V([max(p[i] for p in pts) for i in range(3)])
    centre = V(centre) if centre else (lo + hi) / 2
    rayon = rayon or max(hi - lo)
    if not sc.world:
        w = bpy.data.worlds.new("ciel")
        sc.world = w
        w.use_nodes = True
        w.node_tree.nodes["Background"].inputs[0].default_value = (0.42, 0.5, 0.62, 1)
        w.node_tree.nodes["Background"].inputs[1].default_value = 0.7
        l = bpy.data.lights.new("soleil", "SUN")
        l.energy = 4.0
        l.angle = 0.02
        l.color = (1, 0.9, 0.74)
        o = bpy.data.objects.new("soleil", l)
        sc.collection.objects.link(o)
        c = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
        c.data.lens = 70
        c.data.clip_start = 0.01
        sc.collection.objects.link(c)
        sc.camera = c
    cam, sol = sc.camera, sc.objects["soleil"]
    sc.cycles.samples = ech
    sc.render.resolution_x, sc.render.resolution_y = taille
    ims = []
    for a in angles:
        r = math.radians(a)
        d = V((math.sin(r), -math.cos(r), haut)).normalized()
        cam.location = centre + d * rayon * 2.35
        cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        sol.rotation_euler = (math.radians(48), 0, r + math.radians(-48))
        sc.render.filepath = os.path.join(TRAVAIL, "vue.png")
        bpy.ops.render.render(write_still=True)
        ims.append(Image.open(sc.render.filepath).convert("RGB"))
    col = col or len(ims)
    w, h = taille
    o = Image.new("RGB", (w * col, h * (-(-len(ims) // col))))
    for i, im in enumerate(ims):
        o.paste(im, (i % col * w, i // col * h))
    o.save(chemin, quality=90)


def exporte(obs, chemin):
    for o in bpy.context.selected_objects:
        o.select_set(False)
    for o in obs:
        o.data.materials.clear()
        o.select_set(True)
    os.makedirs(os.path.dirname(chemin), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=chemin, export_format="GLB", use_selection=True, export_materials="NONE",
                              export_animations=False, export_tangents=False)


def cuit_emission(ob, expression, taille):
    """Cuit une grandeur géométrique (« Position », « Normal ») dans une image, en flottants."""
    m = bpy.data.materials.new("geo")
    m.use_nodes = True
    n = m.node_tree
    g = n.nodes.new("ShaderNodeNewGeometry")
    e = n.nodes.new("ShaderNodeEmission")
    aj = n.nodes.new("ShaderNodeVectorMath")
    aj.operation = "ADD"
    aj.inputs[1].default_value = (10, 10, 10)
    n.links.new(g.outputs[expression], aj.inputs[0])
    n.links.new(aj.outputs[0], e.inputs[0])
    n.links.new(e.outputs[0], n.nodes["Material Output"].inputs[0])
    return cuit_mat(ob, "EMIT", taille, m, 1)[..., :3] - 10


def cuit_mat(ob, genre, taille, mat, ech):
    """Cuit avec une matière donnée (ou, si None, avec les matières de l'objet)."""
    sc = bpy.context.scene
    sc.cycles.samples = ech
    im = image("cuit", taille)
    gardees = list(ob.data.materials)
    if mat:
        idx = [p.material_index for p in ob.data.polygons]
        ob.data.materials.clear()
        ob.data.materials.append(mat)
    for m in ob.data.materials:
        nd = m.node_tree.nodes.new("ShaderNodeTexImage")
        nd.image = im
        m.node_tree.nodes.active = nd
    seul(ob)
    bpy.ops.object.bake(type=genre, margin=10)
    a = pixels(im).copy()
    if mat:
        ob.data.materials.clear()
        for m in gardees:
            ob.data.materials.append(m)
        ob.data.polygons.foreach_set("material_index", idx)
    bpy.data.images.remove(im)
    return a


def nouvelle_uv(ob, marge=0.002, angle=66):
    """Une seule planche pour tout l'objet : anciens îlots gardés (UV « source »), remis à plat dans « planche »."""
    uv = ob.data.uv_layers
    uv[0].name = "source"
    n = uv.new(name="planche")
    uv.active = n
    n.active_render = True
    seul(ob)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(angle), island_margin=marge)
    bpy.ops.object.mode_set(mode="OBJECT")
    # Les cartes de normales des sources lisent leurs propres UV.
    for m in ob.data.materials:
        nt = m.node_tree
        for t in [x for x in nt.nodes if x.type == "TEX_IMAGE" and x.image]:
            u = nt.nodes.new("ShaderNodeUVMap")
            u.uv_map = "source"
            nt.links.new(u.outputs[0], t.inputs[0])
        for k in [x for x in nt.nodes if x.type == "NORMAL_MAP"]:
            k.uv_map = "source"


def garde_uv(ob, nom="planche"):
    for u in list(ob.data.uv_layers):
        if u.name != nom:
            ob.data.uv_layers.remove(ob.data.uv_layers[u.name])
    ob.data.uv_layers[0].name = "UVMap"

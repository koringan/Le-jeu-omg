"""Atlas, dernière étape : roche sous le genou, ceinture, une seule planche de textures, export."""
import sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from commun import *
import ciel
import patine
import sdf

T = int(os.environ.get("TAILLE", "2048"))


def roche(corps):
    p = sommets(corps)
    # Appuis : pied gauche, genou et orteils droits (points les plus bas de chaque zone).
    g = p[p[:, 0] > 0.12]
    pied = g[np.argsort(g[:, 2])[:60]].mean(0)
    d = p[p[:, 0] < 0.0]
    av, ar = d[(d[:, 1] < 0.12) & (d[:, 2] < 0.6)], d[d[:, 1] > 0.38]
    genou, orteils = (q[np.argsort(q[:, 2])[:30]].mean(0) for q in (av, ar))
    print("appuis", pied, genou, orteils)
    app = np.array([pied, genou, orteils])
    bas = app[:, 2].min() - 0.16
    pas_ = 0.012
    b = sdf.Bloc((-0.72, -0.98, bas - 0.05), (0.72, 0.86, app[:, 2].max() + 0.12), pas_)

    def f(q):
        w = 1 / (((q[..., None, :2] - app[:, :2].astype(np.float32)) ** 2).sum(-1) + 0.004) ** 1.6
        h = (w * (app[:, 2] + 0.012)).sum(-1) / w.sum(-1)
        r = np.sqrt((q[..., 0] / 0.56) ** 2 + ((q[..., 1] + 0.05) / 0.80) ** 2)
        gros = sdf.fbm(q * np.array([1, 1, 2.2], np.float32), 0.42, 3, 6)
        loin = np.sqrt(((q[..., None, :2] - app[:, :2].astype(np.float32)) ** 2).sum(-1)).min(-1)
        h = h - 0.05 * np.clip(loin - 0.12, 0, 0.3) / 0.3 + 0.035 * gros * np.clip(loin / 0.15, 0, 1)
        flanc = (r - 0.93 - 0.10 * gros + 0.12 * (q[..., 2] - bas)) * 0.55
        return np.maximum(np.maximum(q[..., 2] - h, flanc), bas - q[..., 2])
    b.forme(f, (-0.72, -0.98, bas), (0.72, 0.86, 2), 0.001)
    v, fa = b.surface(lambda q: 0.012 * sdf.fbm(q, 0.10, 3, 40))
    ob = objet("Roche", v, fa)
    modif(ob, "DECIMATE", ratio=min(1, 7000 / len(ob.data.polygons)))
    return ob


def ceinture(e):
    """Bourrelet d'étoffe roulé autour de la taille, torsadé."""
    p = sommets(e)
    n = 230
    a = p[:n]
    ax = np.linalg.svd(a - a.mean(0))[2][2]
    ax = ax if ax[2] > 0 else -ax
    c = a.mean(0)
    verts, faces = [], []
    m, tour = 14, 200
    for i in range(tour):
        t = i / tour * n
        q = a[int(t) % n] * (1 - t % 1) + a[(int(t) + 1) % n] * (t % 1)
        d = q - c
        d = d - ax * (d @ ax)
        d /= np.linalg.norm(d)
        for j in range(m):
            b = 2 * math.pi * j / m
            r = 0.021 * (1 + 0.20 * math.sin(3 * b + i / tour * 2 * math.pi * 20))
            verts.append(q + d * (math.cos(b) * r * 0.8 + 0.004) + ax * math.sin(b) * r * 1.25)
    for i in range(tour):
        for j in range(m):
            k, l = (i + 1) % tour, (j + 1) % m
            faces.append((i * m + j, k * m + j, k * m + l, i * m + l))
    ob = objet("Ceinture", verts, faces)
    ob.data.uv_layers.new(name="UVMap")
    return ob


if __name__ == "__main__":
    bpy.ops.wm.open_mainfile(filepath=os.path.join(TRAVAIL, "atlas_brut.blend"))
    sc = bpy.context.scene
    corps, tete, etoffe = (sc.objects[n] for n in ("Corps", "Tete", "Etoffe"))
    globe = next(o for o in sc.objects if o.name.startswith("Sphere"))
    bpy.data.objects.remove(globe)
    ceint = ceinture(etoffe)
    pierre = roche(corps)
    pierre.data.uv_layers.new(name="UVMap")
    etoffe.data.uv_layers.new(name="UVMap") if not etoffe.data.uv_layers else None
    modif(etoffe, "SOLIDIFY", thickness=0.010, offset=1.0)
    modif(etoffe, "SMOOTH", factor=0.4, iterations=2)
    lisse, caillou = matiere("lisse"), matiere("caillou")
    for o, m in ((ceint, lisse), (etoffe, lisse), (pierre, caillou)):
        habille_de(o, m)
        o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons))
    for o in (corps, tete):
        o.data.uv_layers[0].name = "UVMap"
        while len(o.data.uv_layers) > 1:
            o.data.uv_layers.remove(o.data.uv_layers[1])
    # Sphère céleste, axe du monde incliné ; coordonnées équirectangulaires.
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.46, segments=72, ring_count=36, rotation=(math.radians(-18), math.radians(20), math.radians(75)),
                                         location=(0, 0.03, 1.985))
    globe = applique(bpy.context.object)
    bpy.data.objects.remove(bpy.context.object)
    globe.name = "Globe"
    globe.data.polygons.foreach_set("use_smooth", [True] * len(globe.data.polygons))
    k, n, orm, em = ciel.cartes(2048)
    for nom, a in (("globe_couleur", k), ("globe_normale", n), ("globe_orm", orm), ("globe_or", em)):
        ecrit(a, os.path.join(SORTIE, f"atlas_{nom}.jpg"))
    corps.name = "Corps"
    st = joint([corps, tete, etoffe, ceint, pierre], "Atlas")
    print("triangles", sum(len(p.vertices) - 2 for p in st.data.polygons))
    nouvelle_uv(st)
    est_roche = [i for i, m in enumerate(st.data.materials) if m.name.startswith("caillou")][0]
    nor = cuit_mat(st, "NORMAL", T, None, 4)[..., :3]
    ao = cuit_mat(st, "AO", T, matiere("ao"), 32)[..., 0]
    pos = cuit_emission(st, "Position", T).astype(np.float32)
    haut = cuit_emission(st, "Normal", T)[..., 2]
    m = bpy.data.materials.new("masque")
    zones = []
    for mat in st.data.materials:
        e = bpy.data.materials.new("z")
        e.use_nodes = True
        em_ = e.node_tree.nodes.new("ShaderNodeEmission")
        em_.inputs[0].default_value = (1, 1, 1, 1) if mat.name.startswith("caillou") else (0, 0, 0, 1)
        e.node_tree.links.new(em_.outputs[0], e.node_tree.nodes["Material Output"].inputs[0])
        zones.append(e)
    vrais = list(st.data.materials)
    for i, e in enumerate(zones):
        st.data.materials[i] = e
    zr = cuit_mat(st, "EMIT", T, None, 1)[..., 0]
    ar = patine.creux(nor)
    kb, mb, rb = patine.bronze(ao, ar, pos, haut)
    kp, mp, rp = patine.pierre(ao, ar, pos, haut)
    k = patine.mel(kb, kp, zr)
    metal, rugo = mb * (1 - zr) + mp * zr, rb * (1 - zr) + rp * zr
    ecrit(k, os.path.join(SORTIE, "atlas_couleur.jpg"))
    ecrit(nor, os.path.join(SORTIE, "atlas_normale.jpg"), 92)
    ecrit(np.stack([ao, rugo, metal], -1), os.path.join(SORTIE, "atlas_orm.jpg"))
    garde_uv(st)
    exporte([st, globe], os.path.join(SORTIE, "atlas.glb"))
    habille_de(st, matiere("b", os.path.join(SORTIE, "atlas_couleur.jpg"), os.path.join(SORTIE, "atlas_normale.jpg"), metal=0.6, rugo=0.5))
    habille_de(globe, matiere("g", os.path.join(SORTIE, "atlas_globe_couleur.jpg"), os.path.join(SORTIE, "atlas_globe_normale.jpg"), metal=0.5, rugo=0.45))
    apercu(os.path.join(TRAVAIL, "atlas.jpg"), angles=(0, 40, -50, 180), taille=(560, 760))

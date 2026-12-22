"""Pagne d'étoffe : un disque froncé à la taille tombe sur le corps figé (simulation de tissu de Blender)."""
from commun import *
from mathutils.bvhtree import BVHTree


def pagne(corps, taille_c, axe, longueur, n=230, m=34, images=48, ampleur=1.0, fente=None, seed=3, jeu=0.012, leve=0.20):
    """taille_c : centre de la taille ; axe : direction du buste. Renvoie (étoffe, anneau de taille)."""
    axe = V(axe).normalized()
    bvh = BVHTree.FromObject(corps, bpy.context.evaluated_depsgraph_get())
    u = V((1, 0, 0)) - axe * axe.x
    u.normalize()
    v = axe.cross(u)
    rng = np.random.RandomState(seed)
    anneau, verts = [], []
    ph = rng.rand(4) * 6.28
    for i in range(n):
        a = 2 * math.pi * i / n
        d = u * math.cos(a) + v * math.sin(a)
        p, _, _, dist = bvh.ray_cast(V(taille_c) + d * 0.6, -d)
        r = 0.6 - dist + jeu
        # Fronces : le bord cousu ondule, l'étoffe a plus de tour que la taille.
        r += 0.007 * math.sin(a * 15 + math.sin(a * 3 + ph[0]) * 2)
        anneau.append((V(taille_c), d, r))
    for j in range(m):
        t = j / (m - 1)
        for i in range(n):
            c, d, r = anneau[i]
            a = 2 * math.pi * i / n
            L = longueur * (1 + 0.10 * math.sin(a * 2 + ph[1]) + 0.05 * math.sin(a * 5 + ph[2]))
            plat = V((d.x, d.y, 0)).normalized()
            verts.append(c + d * r + plat * L * t + V((0, 0, 1)) * (0.03 * t * math.sin(a * 9 + ph[3]) + leve * min(1, t * 7)))
    faces = [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for j in range(m - 1) for i in range(n)]
    ob = objet("Etoffe", verts, faces)
    g = ob.vertex_groups.new(name="couture")
    g.add(list(range(n)), 1.0, "REPLACE")
    corps.modifiers.new("col", "COLLISION")
    corps.collision.thickness_outer = 0.006
    corps.collision.cloth_friction = 40
    c = ob.modifiers.new("drap", "CLOTH")
    s = c.settings
    s.quality = 6
    s.mass = 0.35
    s.tension_stiffness = s.compression_stiffness = 18
    s.shear_stiffness = 6
    s.bending_stiffness = 0.9
    s.air_damping = 1.5
    s.vertex_group_mass = "couture"
    c.collision_settings.collision_quality = 3
    c.collision_settings.distance_min = 0.008
    c.collision_settings.use_self_collision = True
    c.collision_settings.self_distance_min = 0.004
    c.point_cache.frame_end = images
    sc = bpy.context.scene
    sc.frame_end = images
    for f in range(1, images + 1):
        sc.frame_set(f)
    neuf = applique(ob)
    bpy.data.objects.remove(ob)
    corps.modifiers.remove(corps.modifiers["col"])
    neuf.name = "Etoffe"
    return neuf, [tuple(c + d * r) for c, d, r in anneau]

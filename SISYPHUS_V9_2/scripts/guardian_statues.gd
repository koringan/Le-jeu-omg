extends RefCounted
## V15.96 : statues des quatre gardiens (DA « Une journée d'Hellade »).
##
## Avant : des capsules, des sphères et des cylindres colorés (mountain_zone.gd).
## Maintenant :
## - Atlas, en bronze, un genou à terre, porte la sphère céleste (globe d'or cerclé de bandes) ;
## - Cerbère, en basalte, chien de garde à trois têtes et à queue de serpent, yeux de braise ;
## - la Sentinelle d'Athéna, en marbre, casque à cimier, bouclier rond et lance de bronze ;
## - le Gardien du Tartare, une porteuse de torche en basalte (Hécate) à la flamme bleue.
## Les trois figures humaines sont le corps CC0 des Fidèles (FollowerFigure, chiton compris),
## posé une fois puis figé (bake_mesh_from_current_skeleton_pose) ; Cerbère est sculpté en tubes.
## La géométrie est en cache : reset_guardians ne refait que les nœuds.
## Chaque partie est un enfant direct de la statue (set_guardian_defeated les grise une à une)
## avec son propre matériau StandardMaterial3D.

const FollowerFigure = preload("res://scripts/follower_figure.gd")
const RuinsKit = preload("res://scripts/ruins_kit.gd")

## Les statues font environ deux fois la taille d'un homme.
const FIGURE_SCALE := 1.9
const BASE_TOP := 0.38
const STONE := {
	"Atlas": {"color": Color("8a6a3e"), "metal": 0.62, "rough": 0.42},
	"Cerberus": {"color": Color("3d3538"), "metal": 0.18, "rough": 0.5},
	"AthenaSentinel": {"color": Color("e4dccb"), "metal": 0.0, "rough": 0.55},
	"TartarusWarden": {"color": Color("37323d"), "metal": 0.12, "rough": 0.48},
}
const BRONZE := Color("a9844f")

## id → Array de [ArrayMesh, Transform3D, rôle] (rôle : stone, cloth, bronze, glow, flame, eye, …).
static var _parts := {}


## Construit la statue `id` sous `statue` (déjà dans l'arbre) ; `side` = côté du chemin (-1 ou 1).
## Renvoie les parties animées (dictionnaires de guardian_animated_parts, sans la clé "guardian").
static func build(id: String, statue: Node3D, side: float, sigil: Color) -> Array:
	if not _parts.has(id):
		_parts[id] = _make(id, statue)
	var animated := []
	# Tournée vers le chemin et un peu vers ceux qui montent.
	var frame := Transform3D(Basis(Vector3.UP, deg_to_rad(30.0 * side)), Vector3(0.0, BASE_TOP, 0.0))
	var spec: Dictionary = STONE[id]
	var stone := _material(spec.color, spec.metal, spec.rough)
	# Le vêtement se distingue de la peau : un ton plus clair sur la pierre sombre,
	# un ton plus chaud sur le marbre.
	var cloth_color: Color = spec.color.lightened(0.16) if spec.color.get_luminance() < 0.5 else spec.color.lerp(Color("d8c6a4"), 0.35)
	var cloth := _material(cloth_color, spec.metal, spec.rough + 0.08)
	cloth.vertex_color_use_as_albedo = true
	cloth.vertex_color_is_srgb = true
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	var bronze := _material(BRONZE, 0.7, 0.38)
	var glow := _material(sigil, 0.2, 0.4)
	glow.emission_enabled = true
	glow.emission = sigil
	glow.emission_energy_multiplier = 1.2
	var plinth := MeshInstance3D.new()
	plinth.name = "Plinth"
	# Socle enfoncé dans la pente (la racine de la statue est 0,65 m au-dessus du sol).
	plinth.mesh = RuinsKit.drum(BASE_TOP + 1.0, 1.05, 0.9, false)
	plinth.position = Vector3(0.0, (BASE_TOP - 1.0) * 0.5, 0.0)
	plinth.material_override = _material(Color("8b8479"), 0.0, 0.85)
	statue.add_child(plinth)
	var ring := MeshInstance3D.new()
	ring.name = "SigilRing"
	ring.mesh = _ring_mesh(0.95, 0.045)
	ring.position = Vector3(0.0, BASE_TOP + 0.02, 0.0)
	ring.material_override = glow
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	statue.add_child(ring)
	var numbered := 0
	for part in _parts[id]:
		var role: String = part[2]
		var node := MeshInstance3D.new()
		# Noms uniques (sinon Godot renomme en @MeshInstance3D@…).
		node.name = "Statue_%s_%d" % [role.capitalize(), numbered]
		numbered += 1
		node.mesh = part[0]
		node.transform = frame * (part[1] as Transform3D)
		match role:
			"cloth":
				node.material_override = cloth
			"bronze", "spear":
				node.material_override = bronze
			"globe", "eye":
				node.material_override = glow
			"flame":
				node.material_override = null
			_:
				node.material_override = stone
		statue.add_child(node)
		match role:
			"globe":
				animated.append({"node": node, "kind": "pulse", "base_scale": node.scale, "phase": 0.0})
			"spear":
				animated.append({"node": node, "kind": "sway", "base_rotation": node.rotation.z, "phase": 0.7})
			"head":
				animated.append({"node": node, "kind": "snarl", "base_rotation": node.rotation.z, "phase": float(animated.size()) * 0.9})
	if id == "TartarusWarden":
		# Flamme bleue d'Hécate, au bout de la torche (dernier repère enregistré).
		var tip: Transform3D = frame * (_parts[id].back()[1] as Transform3D)
		var flame := RuinsKit.flame(0.34, 0.6, 1.4, 1.8)
		flame.name = "Statue_Flame"
		var flame_material := flame.material_override as ShaderMaterial
		flame_material.set_shader_parameter("core_color", Color("a8c2ff"))
		flame_material.set_shader_parameter("edge_color", Color("2f48d0"))
		flame.position = tip * Vector3(0.0, 0.3, 0.0)
		statue.add_child(flame)
		animated.append({"node": flame, "kind": "pulse", "base_scale": flame.scale, "phase": 1.4})
	return animated


static func _material(color: Color, metal: float, rough: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metal
	material.roughness = clampf(rough, 0.0, 1.0)
	return material


static func _make(id: String, holder: Node3D) -> Array:
	match id:
		"Atlas":
			return _figure(holder, 0, _pose_atlas)
		"AthenaSentinel":
			# Fidèle n° 6 : une femme au chignon (le casque par-dessus).
			return _figure(holder, 6, _pose_athena)
		"TartarusWarden":
			# Fidèle n° 1 : une femme aux cheveux longs, voilée par sa chevelure.
			return _figure(holder, 1, _pose_warden)
		_:
			return _cerberus()


# --- Figures humaines (corps des Fidèles, posé puis figé) ---------------------------

static func _figure(holder: Node3D, index: int, pose: Callable) -> Array:
	var fig: Node3D = FollowerFigure.new(index, false)
	holder.add_child(fig)
	var skeleton: Skeleton3D = fig.skeleton
	skeleton.reset_bone_poses()
	var extras: Array = pose.call(skeleton)
	skeleton.force_update_all_bone_transforms()
	# V16.04 : la jupe des chitons retombe sur la pose (genou plié, jambe avancée).
	fig.skirt.settle()
	skeleton.force_update_all_bone_transforms()
	var to_fig := fig.global_transform.affine_inverse()
	var parts := []
	var lowest := INF
	for child in skeleton.get_children():
		if not (child is MeshInstance3D):
			continue
		var mesh_node := child as MeshInstance3D
		if mesh_node.mesh == null or not mesh_node.visible:
			continue
		var baked := _bake(mesh_node.mesh, mesh_node.skin, skeleton)
		if baked == null or baked.get_surface_count() == 0:
			continue
		var xf := to_fig * skeleton.global_transform
		var role := "cloth" if String(mesh_node.name).begins_with("Chiton") else "stone"
		if role == "cloth":
			baked = _folds_to_grey(baked)
		parts.append([baked, xf, role])
		var box := xf * baked.get_aabb()
		lowest = minf(lowest, box.position.y)
	# Accessoires tenus (lance, bouclier, globe, torche) : repères dans l'espace du Fidèle.
	# Les décalages et orientations sont donnés dans l'espace du squelette.
	var fig_from_skeleton := to_fig * skeleton.global_transform
	for extra in extras:
		var origin: Vector3 = skeleton.get_bone_global_pose(skeleton.find_bone(extra.bone)).origin + extra.get("offset", Vector3.ZERO)
		parts.append([extra.mesh, fig_from_skeleton * Transform3D(extra.get("basis", Basis()), origin), extra.role])
	holder.remove_child(fig)
	fig.free()
	# Pieds (ou genou) sur le socle, à l'échelle des statues ; le Fidèle regarde -Z,
	# la statue regarde +Z.
	var settle := Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * FIGURE_SCALE), Vector3(0.0, -lowest * FIGURE_SCALE, 0.0))
	for part in parts:
		part[1] = settle * (part[1] as Transform3D)
	return parts


## Étoffe des Fidèles : le rouge de la couleur de sommet est le creux des plis ; la
## statue le lit en gris (ombre au fond du pli), sans tissage ni galon.
static func _folds_to_grey(mesh: ArrayMesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for i in colors.size():
			var grey := lerpf(0.5, 1.0, smoothstep(0.02, 0.85, colors[i].r))
			colors[i] = Color(grey, grey, grey)
		arrays[Mesh.ARRAY_COLOR] = colors
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


## Fige un maillage skinné dans la pose courante du squelette (espace du squelette).
## Calcul fait ici plutôt que bake_mesh_from_current_skeleton_pose, qui lit la pose
## déjà envoyée au rendu (une image plus tard).
static func _bake(mesh: Mesh, skin: Skin, sk: Skeleton3D) -> ArrayMesh:
	var mats: Array[Transform3D] = []
	if skin != null:
		for i in skin.get_bind_count():
			var bone := skin.get_bind_bone(i)
			if bone < 0:
				bone = sk.find_bone(skin.get_bind_name(i))
			mats.append(sk.get_bone_global_pose(maxi(bone, 0)) * skin.get_bind_pose(i))
	else:
		for i in sk.get_bone_count():
			mats.append(sk.get_bone_global_pose(i) * sk.get_bone_global_rest(i).affine_inverse())
	var out := ArrayMesh.new()
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var bones: Variant = arrays[Mesh.ARRAY_BONES]
		var weights: Variant = arrays[Mesh.ARRAY_WEIGHTS]
		if bones == null or weights == null or verts.is_empty():
			continue
		var w: PackedFloat32Array = weights
		var b: PackedInt32Array = PackedInt32Array(bones)
		var per := w.size() / verts.size()
		for v in verts.size():
			var p := Vector3.ZERO
			var n := Vector3.ZERO
			var base := v * per
			for k in per:
				var weight := w[base + k]
				if weight <= 0.0:
					continue
				var m := mats[mini(b[base + k], mats.size() - 1)]
				p += (m * verts[v]) * weight
				n += (m.basis * norms[v]) * weight
			verts[v] = p
			norms[v] = n.normalized()
		# Surface figée : position, normale, UV, couleur (plis du chiton) et index seulement.
		var baked := []
		baked.resize(Mesh.ARRAY_MAX)
		baked[Mesh.ARRAY_VERTEX] = verts
		baked[Mesh.ARRAY_NORMAL] = norms
		for keep in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_COLOR, Mesh.ARRAY_INDEX]:
			baked[keep] = arrays[keep]
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, baked)
	return out


## Oriente un os (espace du squelette) pour que son enfant soit dans la direction `dir`.
static func _aim(skeleton: Skeleton3D, bone: String, child: String, dir: Vector3) -> void:
	var b := skeleton.find_bone(bone)
	var c := skeleton.find_bone(child)
	if b < 0 or c < 0:
		return
	skeleton.force_update_all_bone_transforms()
	var pose := skeleton.get_bone_global_pose(b)
	var current := skeleton.get_bone_global_pose(c).origin - pose.origin
	if current.length() < 0.0001:
		return
	var turn := Quaternion(current.normalized(), dir.normalized())
	pose.basis = Basis(turn) * pose.basis
	skeleton.set_bone_global_pose(b, pose)


## Le Fidèle est tourné de 180° (il fait face à -Z dans le jeu) ; les poses sont écrites
## dans l'espace du squelette, face à +Z, gauche du personnage vers +X.
static func _pose_atlas(sk: Skeleton3D) -> Array:
	# Campé jambes écartées, genoux fléchis, le dos rond sous le poids du ciel.
	# (Un genou à terre déchirait la jupe du chiton.)
	for s in [1.0, -1.0]:
		var side := "l" if s > 0.0 else "r"
		_aim(sk, "thigh_" + side, "calf_" + side, Vector3(s * 0.3, -1.0, 0.22))
		_aim(sk, "calf_" + side, "foot_" + side, Vector3(s * 0.12, -1.0, -0.12))
	_aim(sk, "spine_01", "spine_02", Vector3(0.0, 1.0, 0.22))
	_aim(sk, "spine_03", "neck_01", Vector3(0.0, 1.0, 0.38))
	_aim(sk, "neck_01", "Head", Vector3(0.0, 0.7, 0.75))
	# Bras levés, coudes ouverts, mains sous la sphère.
	for s in [1.0, -1.0]:
		var side := "l" if s > 0.0 else "r"
		_aim(sk, "upperarm_" + side, "lowerarm_" + side, Vector3(s * 0.75, 0.62, 0.1))
		_aim(sk, "lowerarm_" + side, "hand_" + side, Vector3(-s * 0.3, 0.95, -0.05))
	sk.force_update_all_bone_transforms()
	var hand_l := sk.get_bone_global_pose(sk.find_bone("hand_l")).origin
	var hand_r := sk.get_bone_global_pose(sk.find_bone("hand_r")).origin
	var neck := sk.get_bone_global_pose(sk.find_bone("neck_01")).origin
	var radius := maxf(0.3, hand_l.distance_to(hand_r) * 0.5)
	var centre := (hand_l + hand_r) * 0.5 + Vector3(0.0, radius * 0.55, 0.0)
	centre.y = maxf(centre.y, neck.y + radius * 0.95)
	var globe := _blob_sphere(radius * 0.92)
	var bands := _armillary(radius)
	# Repère sur le cou : décalage dans l'espace du squelette.
	return [
		{"bone": "neck_01", "mesh": globe, "offset": centre - neck, "role": "globe"},
		{"bone": "neck_01", "mesh": bands, "offset": centre - neck, "role": "bronze"},
	]


static func _pose_athena(sk: Skeleton3D) -> Array:
	# Debout, la lance plantée dans la main droite levée, la main gauche sur le bord
	# du bouclier rond posé au sol (comme la Parthénos).
	_aim(sk, "thigh_l", "calf_l", Vector3(0.1, -1.0, 0.0))
	_aim(sk, "thigh_r", "calf_r", Vector3(-0.08, -1.0, 0.1))
	_aim(sk, "neck_01", "Head", Vector3(0.0, 1.0, 0.12))
	_aim(sk, "upperarm_r", "lowerarm_r", Vector3(-0.75, -0.35, 0.3))
	_aim(sk, "lowerarm_r", "hand_r", Vector3(-0.05, 1.0, 0.15))
	_aim(sk, "upperarm_l", "lowerarm_l", Vector3(0.38, -0.92, 0.08))
	_aim(sk, "lowerarm_l", "hand_l", Vector3(0.3, -0.85, 0.35))
	sk.force_update_all_bone_transforms()
	var hand_r := sk.get_bone_global_pose(sk.find_bone("hand_r")).origin
	var hand_l := sk.get_bone_global_pose(sk.find_bone("hand_l")).origin
	var radius := 0.4
	return [
		{"bone": "Head", "mesh": _helmet(), "offset": Vector3(0.0, 0.115, -0.01), "role": "bronze"},
		# Bouclier debout sur son bord, face vers l'avant, un peu tourné vers l'extérieur.
		{"bone": "hand_l", "mesh": _shield(radius), "offset": Vector3(0.1, radius - hand_l.y, 0.06), "role": "bronze",
			"basis": Basis(Vector3.UP, deg_to_rad(25.0))},
		# Lance du sol jusqu'au-dessus de la tête, pivot au pied (oscillation).
		{"bone": "hand_r", "mesh": _spear(2.5), "offset": Vector3(0.0, -hand_r.y, 0.0), "role": "spear"},
	]


static func _pose_warden(sk: Skeleton3D) -> Array:
	# Hécate porte-flambeau : torche haute à droite, main gauche le long du corps.
	_aim(sk, "neck_01", "Head", Vector3(0.0, 1.0, 0.05))
	_aim(sk, "upperarm_r", "lowerarm_r", Vector3(-0.55, 0.2, 0.45))
	_aim(sk, "lowerarm_r", "hand_r", Vector3(-0.05, 1.0, 0.1))
	_aim(sk, "upperarm_l", "lowerarm_l", Vector3(0.25, -1.0, 0.05))
	_aim(sk, "lowerarm_l", "hand_l", Vector3(0.12, -0.6, 0.8))
	# La torche : repère en dernier (la flamme s'y accroche dans build()).
	return [{"bone": "hand_r", "mesh": RuinsKit.drum(0.62, 0.024, 0.034, false), "offset": Vector3(0.0, 0.1, 0.0), "role": "bronze"}]


# --- Accessoires ------------------------------------------------------------------

static func _helmet() -> ArrayMesh:
	# Casque corinthien : calotte tournée et cimier en crête.
	var cap := _lathe([[0.0, 0.135], [0.06, 0.14], [0.14, 0.12], [0.2, 0.07], [0.225, 0.0]], 20)
	var crest := _tube([Vector3(0.0, 0.18, 0.16), Vector3(0.0, 0.3, 0.05), Vector3(0.0, 0.3, -0.12), Vector3(0.0, 0.18, -0.24)],
		[0.02, 0.05, 0.05, 0.02], 8)
	return _merge([cap, crest])


static func _shield(radius: float) -> ArrayMesh:
	# Bouclier rond (hoplon) : face bombée vers +Z, bord épais.
	# Profil du bord arrière jusqu'au centre (sens du tour : face bombée vers l'extérieur).
	var profile := [[-0.06, radius * 0.94], [-0.04, radius * 1.02]]
	for k in range(6, -1, -1):
		var t := float(k) / 6.0
		profile.append([-0.02 + 0.07 * (1.0 - t * t), radius * t])
	var mesh := _lathe(profile, 28)
	# Le tour se fait autour de Y : coucher le bouclier face à +Z.
	return _transformed(mesh, Transform3D(Basis(Vector3.RIGHT, deg_to_rad(90.0)), Vector3.ZERO))


## Lance de `length` (talon à l'origine), pointe en feuille de laurier.
static func _spear(length: float) -> ArrayMesh:
	var shaft := _transformed(RuinsKit.drum(length, 0.022, 0.018, false), Transform3D(Basis(), Vector3(0.0, length * 0.5, 0.0)))
	var tip_y := length - 0.02
	var tip := _lathe([[tip_y, 0.0], [tip_y + 0.05, 0.035], [tip_y + 0.18, 0.04], [tip_y + 0.34, 0.0]], 6)
	return _merge([shaft, tip])


static func _blob_sphere(radius: float) -> ArrayMesh:
	var profile := []
	for k in 13:
		var a := PI * float(k) / 12.0
		profile.append([-cos(a) * radius, sin(a) * radius])
	return _lathe(profile, 24)


static func _armillary(radius: float) -> ArrayMesh:
	# Bandes de bronze : équateur, méridien et écliptique inclinée.
	var meshes := []
	for basis in [Basis(), Basis(Vector3.RIGHT, PI * 0.5), Basis(Vector3.FORWARD, deg_to_rad(23.0)) * Basis(Vector3.RIGHT, deg_to_rad(-20.0))]:
		meshes.append(_transformed(_ring_mesh(radius, radius * 0.06), Transform3D(basis, Vector3.ZERO)))
	return _merge(meshes)


# --- Cerbère, sculpté en tubes -----------------------------------------------------

static func _cerberus() -> Array:
	var stone := []
	# Corps, de la croupe au poitrail.
	stone.append(_tube([Vector3(0, 1.18, -1.12), Vector3(0, 1.22, -1.0), Vector3(0, 1.28, -0.62), Vector3(0, 1.22, -0.12),
		Vector3(0, 1.32, 0.32), Vector3(0, 1.4, 0.62), Vector3(0, 1.48, 0.8)], [0.05, 0.3, 0.4, 0.34, 0.46, 0.4, 0.14], 16))
	for s in [-1.0, 1.0]:
		# Pattes avant, droites, griffes sur le socle.
		stone.append(_tube([Vector3(s * 0.22, 1.32, 0.48), Vector3(s * 0.27, 0.78, 0.55), Vector3(s * 0.27, 0.12, 0.5),
			Vector3(s * 0.27, 0.05, 0.62), Vector3(s * 0.27, 0.04, 0.74)], [0.18, 0.11, 0.08, 0.09, 0.03], 10))
		# Pattes arrière : cuisse, jarret en arrière.
		stone.append(_tube([Vector3(s * 0.24, 1.18, -0.82), Vector3(s * 0.3, 0.78, -0.68), Vector3(s * 0.29, 0.3, -0.98),
			Vector3(s * 0.29, 0.07, -0.86), Vector3(s * 0.29, 0.05, -0.74), Vector3(s * 0.29, 0.04, -0.66)], [0.24, 0.16, 0.09, 0.08, 0.08, 0.03], 10))
	# Queue de serpent, enroulée vers le sol.
	stone.append(_tube([Vector3(0, 1.22, -1.08), Vector3(0.05, 1.1, -1.38), Vector3(0.18, 0.75, -1.52), Vector3(0.42, 0.45, -1.4),
		Vector3(0.55, 0.3, -1.12), Vector3(0.48, 0.22, -0.92)], [0.1, 0.09, 0.08, 0.07, 0.05, 0.02], 8))
	var parts := []
	var lift := Transform3D(Basis(), Vector3.ZERO)
	parts.append([_merge(stone), lift, "stone"])
	# Trois têtes, chacune sur son cou (pivot à la base du cou pour le grondement).
	for k in 3:
		var sx := float(k - 1)
		var base := Vector3(sx * 0.16, 1.46, 0.66)
		var neck_top := Vector3(sx * 0.55, 1.9 + 0.08 * (1.0 - absf(sx)), 0.92) - base
		var skull := neck_top + Vector3(sx * 0.06, 0.12, 0.08)
		var snout := skull + Vector3(sx * 0.05, -0.06, 0.3)
		var head_parts := [
			_tube([Vector3.ZERO, neck_top * 0.5, neck_top, skull], [0.25, 0.21, 0.2, 0.23], 12),
			_tube([skull - Vector3(0, 0, 0.12), skull, snout, snout + Vector3(0, -0.03, 0.16), snout + Vector3(0, -0.04, 0.2)],
				[0.05, 0.25, 0.14, 0.09, 0.03], 12),
			# Mâchoire entrouverte.
			_tube([skull + Vector3(0, -0.14, 0.0), snout + Vector3(0, -0.13, 0.0), snout + Vector3(0, -0.15, 0.12)], [0.12, 0.08, 0.03], 8),
		]
		for e in [-1.0, 1.0]:
			# Oreilles pointues.
			var ear := skull + Vector3(e * 0.13, 0.17, -0.06)
			head_parts.append(_tube([ear, ear + Vector3(e * 0.06, 0.2, -0.08)], [0.07, 0.01], 6))
		var pivot := Transform3D(Basis(), base)
		parts.append([_merge(head_parts), pivot, "head"])
		var eyes := []
		for e in [-1.0, 1.0]:
			eyes.append(_transformed(_blob_sphere(0.04), Transform3D(Basis(), skull + Vector3(e * 0.12, 0.05, 0.19))))
		parts.append([_merge(eyes), pivot, "eye"])
	return parts


# --- Outils de géométrie ----------------------------------------------------------

## Tube lisse le long d'un chemin (Catmull-Rom), rayon interpolé, bouts fermés.
static func _tube(points: Array, radii: Array, sides: int) -> ArrayMesh:
	var path: Array[Vector3] = []
	var rad: Array[float] = []
	var steps := 5
	for i in points.size() - 1:
		var p0: Vector3 = points[maxi(i - 1, 0)]
		var p1: Vector3 = points[i]
		var p2: Vector3 = points[i + 1]
		var p3: Vector3 = points[mini(i + 2, points.size() - 1)]
		for k in steps:
			var t := float(k) / float(steps)
			path.append(p1.cubic_interpolate(p2, p0, p3, t))
			rad.append(lerpf(float(radii[i]), float(radii[i + 1]), smoothstep(0.0, 1.0, t)))
	path.append(points.back())
	rad.append(float(radii.back()))
	return _sweep(path, rad, sides, false)


static func _ring_mesh(radius: float, thickness: float) -> ArrayMesh:
	var path: Array[Vector3] = []
	var rad: Array[float] = []
	for k in 40:
		var a := TAU * float(k) / 40.0
		path.append(Vector3(cos(a) * radius, 0.0, sin(a) * radius))
		rad.append(thickness)
	return _sweep(path, rad, 8, true)


static func _sweep(path: Array[Vector3], rad: Array[float], sides: int, closed: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := path.size()
	var normal := Vector3.UP
	var first_tangent := (path[1] - path[0]).normalized()
	if absf(first_tangent.dot(normal)) > 0.9:
		normal = Vector3.RIGHT
	normal = (normal - first_tangent * first_tangent.dot(normal)).normalized()
	for i in n:
		var tangent: Vector3
		if closed:
			tangent = (path[(i + 1) % n] - path[(i - 1 + n) % n]).normalized()
		else:
			tangent = (path[mini(i + 1, n - 1)] - path[maxi(i - 1, 0)]).normalized()
		# Transport parallèle du repère.
		normal = (normal - tangent * tangent.dot(normal)).normalized()
		var binormal := tangent.cross(normal)
		for s in sides:
			var a := TAU * float(s) / float(sides)
			st.add_vertex(path[i] + (normal * cos(a) + binormal * sin(a)) * rad[i])
	var rings := n if closed else n - 1
	for i in rings:
		var j := (i + 1) % n
		for s in sides:
			var s2 := (s + 1) % sides
			st.add_index(i * sides + s)
			st.add_index(j * sides + s)
			st.add_index(i * sides + s2)
			st.add_index(i * sides + s2)
			st.add_index(j * sides + s)
			st.add_index(j * sides + s2)
	if not closed:
		# Bouts : éventails vers un point central.
		var start := n * sides
		st.add_vertex(path[0] - (path[1] - path[0]).normalized() * rad[0] * 0.5)
		var end := start + 1
		st.add_vertex(path[n - 1] + (path[n - 1] - path[n - 2]).normalized() * rad[n - 1] * 0.5)
		for s in sides:
			var s2 := (s + 1) % sides
			st.add_index(start)
			st.add_index(s)
			st.add_index(s2)
			st.add_index(end)
			st.add_index((n - 1) * sides + s2)
			st.add_index((n - 1) * sides + s)
	st.generate_normals()
	return st.commit()


## Tour autour de Y : profil [[y, rayon], …] de bas en haut.
static func _lathe(profile: Array, sides: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in profile:
		for s in sides:
			var a := TAU * float(s) / float(sides)
			st.add_vertex(Vector3(cos(a) * float(ring[1]), float(ring[0]), sin(a) * float(ring[1])))
	for i in profile.size() - 1:
		for s in sides:
			var s2 := (s + 1) % sides
			st.add_index(i * sides + s)
			st.add_index(i * sides + s2)
			st.add_index((i + 1) * sides + s)
			st.add_index(i * sides + s2)
			st.add_index((i + 1) * sides + s2)
			st.add_index((i + 1) * sides + s)
	st.generate_normals()
	return st.commit()


static func _transformed(mesh: ArrayMesh, xf: Transform3D) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.append_from(mesh, 0, xf)
	return st.commit()


static func _merge(meshes: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	for mesh in meshes:
		st.append_from(mesh, 0, Transform3D())
	return st.commit()

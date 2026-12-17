extends Node3D
## V15.62 : Sisyphe sur un vrai corps animé.
##
## Le mannequin et ses 46 animations viennent de l'Universal Animation Library de
## Quaternius (CC0, assets/characters/ual). Ce script l'habille à l'exécution
## (peau peinte, exomis taillée sur le corps, jupe plissée, ceinture, sandales,
## brassards, cheveux et barbe) et choisit l'animation selon la phase lue sur
## main.gd, sans rien y changer : poussée, marche de la redescente, attente.
##
## main.gd et push_feedback.gd animent toujours les anciens pivots (LeftHip,
## Torso, LeftShoulder, HeadAnchor...). Ils restent dans l'arbre, invisibles, et
## sont recalés ici sur les os à chaque image : les pièces de la Forge
## (gantelets, jambières) et l'écharpe suivent le corps. Le pas de tête de
## push_feedback.gd est reporté sur l'os du cou.

const CHARACTER := preload("res://assets/characters/ual/AnimationLibrary_Godot_Standard.gltf")

const SKIN := Color("a8765a")
const SKIN_DUST := Color("a48466")
const LINEN := Color("dccdb0")
const LINEN_SHADE := Color("b9a681")
const LEATHER := Color("5b3d27")
const SOLE := Color("3d2a1c")
const HAIR := Color("4a3424")
const BEARD := Color("574131")

## Taille du corps (le mannequin mesure 1,83 m ; Sisyphe ~1,9 m).
const BODY_SCALE := 1.04
## Recul du corps vers le rocher pendant la poussée (mètres, vers -Z du pivot).
const PUSH_REACH := 0.32
## Vitesses de référence des cycles (m/s à vitesse d'animation 1).
const WALK_REF := 1.35
const JOG_REF := 3.1
const SPRINT_REF := 6.2

var host: Node
var body: Node3D
var skeleton: Skeleton3D
var player: AnimationPlayer
var current := ""
var _bones := {}
var _offsets := {}
var _last_cycle := 0.0
var _last_pos := Vector3.ZERO
var _speed := 0.0
var _reach := 0.0


func _init() -> void:
	name = "Sisyphus"
	# Après main.gd et push_feedback.gd (priorité 0) : on lit leurs pivots
	# de l'image courante, et on passe après l'AnimationPlayer.
	process_priority = 100


func setup(main_node: Node) -> void:
	host = main_node
	body = CHARACTER.instantiate() as Node3D
	body.name = "Body"
	add_child(body)
	body.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * BODY_SCALE), Vector3.ZERO)
	skeleton = body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	player = body.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	for bone in ["DEF-hips", "DEF-spine.001", "DEF-neck", "DEF-head", "DEF-upper_arm.L", "DEF-forearm.L",
			"DEF-upper_arm.R", "DEF-forearm.R", "DEF-thigh.L", "DEF-shin.L", "DEF-thigh.R", "DEF-shin.R"]:
		_bones[bone] = skeleton.find_bone(bone)
	var mannequin := skeleton.find_children("*", "MeshInstance3D", false, false)[0] as MeshInstance3D
	SisyphusDress.dress(mannequin, skeleton)
	# Pivot du buste : au repos, il garde l'orientation du personnage (axes du nœud racine).
	var hips_rest := skeleton.get_bone_global_rest(_bones["DEF-hips"]).basis.orthonormalized()
	_offsets["torso"] = hips_rest.inverse() * Basis(Vector3.UP, PI)
	for anim in ["Push", "Walk", "Jog_Fwd", "Idle", "Sprint"]:
		if player.has_animation(anim):
			player.get_animation(anim).loop_mode = Animation.LOOP_LINEAR
	_play("Idle", 0.0, 1.0)
	_last_pos = global_position if is_inside_tree() else Vector3.ZERO


func _play(anim: String, blend: float, speed: float) -> void:
	if not is_instance_valid(player) or not player.has_animation(anim):
		return
	if anim != current:
		player.play(anim, blend)
		current = anim
	player.speed_scale = speed


func _host_value(key: String, fallback: Variant) -> Variant:
	if not is_instance_valid(host):
		return fallback
	var value: Variant = host.get(key)
	return fallback if value == null else value


func _process(delta: float) -> void:
	if not is_instance_valid(skeleton) or delta <= 0.0:
		return
	var phase := String(_host_value("ascent_phase", "climb"))
	var effort := float(_host_value("push_animation_blend", 0.0))
	var cycle := float(_host_value("climb_cycle", 0.0))
	var cycle_rate := wrapf(cycle - _last_cycle, -PI, PI) / delta
	_last_cycle = cycle
	var flat := global_position - _last_pos
	flat.y = 0.0
	_last_pos = global_position
	_speed = lerpf(_speed, minf(flat.length() / delta, 12.0), clampf(delta * 6.0, 0.0, 1.0))

	var reach_target := 0.0
	if phase == "descent":
		# La redescente va vite (6 m/s, 11 en appuyant sur Z) : course, puis sprint.
		if _speed > 4.6:
			_play("Sprint", 0.3, clampf(_speed / SPRINT_REF, 0.7, 1.9))
		elif _speed > 2.2:
			_play("Jog_Fwd", 0.3, clampf(_speed / JOG_REF, 0.6, 1.6))
		elif _speed > 0.12:
			_play("Walk", 0.3, clampf(_speed / WALK_REF, 0.5, 1.8))
		else:
			_play("Idle", 0.4, 1.0)
	elif (phase == "climb" or phase == "summit_wait") and effort > 0.12:
		# Un cycle de poussée = une foulée complète (2π de climb_cycle).
		var stride_rate := absf(cycle_rate) / TAU
		var anim_len := player.get_animation("Push").length if player.has_animation("Push") else 2.6
		_play("Push", 0.25, clampf(stride_rate * anim_len, 0.15, 2.2) * lerpf(0.4, 1.0, effort))
		reach_target = PUSH_REACH
	elif phase == "climb":
		# Rocher tenu sans pousser : la pose de poussée, presque figée.
		_play("Push", 0.35, 0.12)
		reach_target = PUSH_REACH
	else:
		_play("Idle", 0.4, 1.0)
	_reach = lerpf(_reach, reach_target, clampf(delta * 4.0, 0.0, 1.0))

	# main.gd penche le pivot (jusqu'à -16°) et le fait rebondir pour l'ancien
	# modèle ; la poussée animée se penche déjà : on en annule l'essentiel.
	var lean := Basis(Vector3.RIGHT, -rotation.x * 0.75)
	var bob := sin(cycle * 2.0) * 0.055 * effort
	body.transform = Transform3D(lean * Basis(Vector3.UP, PI).scaled(Vector3.ONE * BODY_SCALE), Vector3(0.0, -bob, -_reach))
	_apply_head()
	_follow_pivots()


func _apply_head() -> void:
	var anchor := find_child("HeadAnchor", true, false) as Node3D
	var neck: int = _bones.get("DEF-neck", -1)
	if anchor == null or neck < 0:
		return
	# Rotation voulue dans l'espace du pivot (face -Z) ramenée dans celui du squelette (face +Z).
	var extra := Basis.from_euler(Vector3(-anchor.rotation.x, 0.0, -anchor.rotation.z))
	var parent := skeleton.get_bone_parent(neck)
	var parent_basis := skeleton.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis()
	var local := parent_basis.inverse() * extra * parent_basis
	skeleton.set_bone_pose_rotation(neck, (local * Basis(skeleton.get_bone_pose_rotation(neck))).get_rotation_quaternion())


func _bone_xform(bone: String, offset: Basis) -> Transform3D:
	var pose := skeleton.get_bone_global_pose(_bones[bone])
	var xf := skeleton.global_transform * Transform3D(pose.basis.orthonormalized() * offset, pose.origin)
	return xf


func _follow_pivots() -> void:
	# Os des membres : Y le long du membre. Bras de l'ancien modèle le long de -Z,
	# jambes le long de -Y.
	var arm_axis := Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, -1, 0))
	var leg_axis := Basis(Vector3(1, 0, 0), Vector3(0, -1, 0), Vector3(0, 0, -1))
	var torso := host.get("sisyphus_body") as Node3D if is_instance_valid(host) else null
	if is_instance_valid(torso):
		var xf := _bone_xform("DEF-hips", _offsets["torso"])
		torso.global_transform = Transform3D(xf.basis * Basis.from_scale(Vector3(0.9, 1.0, 0.82)), xf.origin)
		# Le pan de l'écharpe pend sous son poids, quelle que soit l'inclinaison
		# du bassin ; main.gd garde le balancement (rotations x et z).
		var tail := host.get("sisyphus_sash_tail") as Node3D
		if is_instance_valid(tail):
			var yaw := Basis(Vector3.UP, global_rotation.y)
			tail.global_basis = yaw * Basis.from_euler(Vector3(clampf(tail.rotation.x, -0.6, 0.6), 0.0, clampf(tail.rotation.z, -0.6, 0.6)))
	for side in ["L", "R"]:
		var arm := host.get("sisyphus_left_arm" if side == "L" else "sisyphus_right_arm") as Node3D if is_instance_valid(host) else null
		if is_instance_valid(arm):
			arm.global_transform = _bone_xform("DEF-upper_arm." + side, arm_axis)
			var elbow := arm.get_node_or_null("Elbow") as Node3D
			if elbow:
				elbow.global_transform = _bone_xform("DEF-forearm." + side, arm_axis)
		var leg := host.get("sisyphus_left_leg" if side == "L" else "sisyphus_right_leg") as Node3D if is_instance_valid(host) else null
		if is_instance_valid(leg):
			leg.global_transform = _bone_xform("DEF-thigh." + side, leg_axis)
			var knee := leg.get_node_or_null("Knee") as Node3D
			if knee:
				knee.global_transform = _bone_xform("DEF-shin." + side, leg_axis)


## Habillage du mannequin, construit une fois à partir de ses propres sommets
## (position de repos, face +Z) : rien n'est une primitive.
class SisyphusDress:
	static func dress(mannequin: MeshInstance3D, skeleton: Skeleton3D) -> void:
		var skin := mannequin.skin
		var binds := {}
		for i in skin.get_bind_count():
			var bind_name := String(skin.get_bind_name(i))
			if bind_name.is_empty():
				bind_name = skeleton.get_bone_name(skin.get_bind_bone(i))
			binds[bind_name] = i
		var source := mannequin.mesh
		# Sommets du corps, toutes surfaces confondues.
		var all := []
		for s in source.get_surface_count():
			all.append(source.surface_get_arrays(s))

		var body_mesh := ArrayMesh.new()
		var skin_material := _material(0.6, false)
		skin_material.rim_enabled = true
		skin_material.rim = 0.25
		skin_material.rim_tint = 0.6
		for arrays in all:
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var colors := PackedColorArray()
			colors.resize(verts.size())
			for i in verts.size():
				colors[i] = _skin_color(verts[i])
			arrays[Mesh.ARRAY_COLOR] = colors
			body_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			body_mesh.surface_set_material(body_mesh.get_surface_count() - 1, skin_material)
		mannequin.mesh = body_mesh

		var cloth := _shell(all, 0.007, func(v: Vector3, _n: Vector3) -> bool: return _in_exomis(v), func(v: Vector3, _n: Vector3) -> Color: return _linen(v))
		var skirt := _skirt(all, binds)
		var parts := [[cloth, "Exomis", 0.92], [skirt, "Skirt", 0.92]]
		for part in parts:
			var mesh: ArrayMesh = part[0]
			if mesh == null or mesh.get_surface_count() == 0:
				continue
			var node := MeshInstance3D.new()
			node.name = part[1]
			node.mesh = mesh
			node.material_override = _material(part[2], true)
			skeleton.add_child(node)
			node.skin = skin
			node.skeleton = NodePath("..")
		_head_parts(skeleton)

	static func _material(roughness: float, double_sided: bool) -> StandardMaterial3D:
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = roughness
		material.metallic_specular = 0.35
		if double_sided:
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
		return material

	static func _skin_color(v: Vector3) -> Color:
		var color := SKIN
		# Poussière sur les mollets, plus claire vers les pieds.
		if v.y < 0.45:
			color = color.lerp(SKIN_DUST, clampf((0.45 - v.y) / 0.35, 0.0, 1.0) * 0.55)
		# Sandales : semelle et lanières croisées jusqu'à mi-mollet.
		if v.y < 0.03:
			return SOLE
		if v.y < 0.32 and absf(v.x) < 0.2:
			var leg_x := 0.089 * signf(v.x)
			var angle := atan2(v.x - leg_x, v.z)
			var band := fposmod(v.y + angle * 0.012, 0.075)
			if band < 0.017 or (v.y < 0.09 and v.z > 0.02 and absf(fposmod(v.x * 40.0 + v.z * 25.0, 1.0) - 0.5) < 0.16):
				return LEATHER
		# Brassards de cuir (bras en T au repos : avant-bras le long de X).
		var ax := absf(v.x)
		if ax > 0.56 and ax < 0.69 and v.y > 1.36:
			return LEATHER.lerp(SKIN, 0.12)
		# Exomis peinte sous la coque de lin : ses bords crénelés ne se voient plus.
		if _in_exomis(v):
			return _linen(v)
		return color

	static func _in_exomis(v: Vector3) -> bool:
		if v.y < 0.8 or v.y > 1.53:
			return false
		var ax := absf(v.x)
		# Bras en T : rien au-delà de l'épaule.
		if v.y > 1.3 and ax > 0.215:
			return false
		# Cou.
		if v.y > 1.45 and ax < 0.075:
			return false
		# Exomis : l'épaule droite (x < 0) et le côté droit de la poitrine restent nus.
		var cut := lerpf(1.24, 1.52, clampf((v.x + 0.14) / 0.3, 0.0, 1.0))
		return v.y < cut

	static func _linen(v: Vector3) -> Color:
		# Plis verticaux et ceinture de cuir à la taille.
		if v.y > 0.985 and v.y < 1.035:
			return LEATHER
		var angle := atan2(v.x, v.z)
		var fold := 0.5 + 0.5 * sin(angle * 9.0 + v.y * 3.0)
		var color := LINEN.lerp(LINEN_SHADE, fold * 0.55)
		# Lisière du drapé, plus sombre.
		var cut := lerpf(1.24, 1.52, clampf((v.x + 0.14) / 0.3, 0.0, 1.0))
		if v.y > cut - 0.025:
			color = color.darkened(0.15)
		return color

	## Coque décalée le long des normales sur les triangles retenus ;
	## mêmes os, mêmes poids : elle se déforme avec le corps.
	static func _shell(all: Array, offset: float, keep: Callable, paint: Callable, curls: float = 0.0) -> ArrayMesh:
		var verts_out := PackedVector3Array()
		var normals_out := PackedVector3Array()
		var colors_out := PackedColorArray()
		var bones_out := PackedInt32Array()
		var weights_out := PackedFloat32Array()
		var index_out := PackedInt32Array()
		for arrays in all:
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var per := bones.size() / maxi(verts.size(), 1)
			var remap := {}
			for t in range(0, indices.size(), 3):
				var a := indices[t]
				var b := indices[t + 1]
				var c := indices[t + 2]
				if not (keep.call(verts[a], normals[a]) and keep.call(verts[b], normals[b]) and keep.call(verts[c], normals[c])):
					continue
				for src in [a, b, c]:
					if not remap.has(src):
						remap[src] = verts_out.size()
						var v: Vector3 = verts[src]
						var n: Vector3 = normals[src]
						var push := offset
						if curls > 0.0:
							push += curls * absf(sin(v.x * 71.0) * sin(v.y * 83.0 + 1.3) * sin(v.z * 67.0 + 0.7))
						verts_out.append(v + n * push)
						normals_out.append(n)
						colors_out.append(paint.call(v, n))
						for j in 4:
							bones_out.append(bones[src * per + j] if j < per else 0)
							weights_out.append(weights[src * per + j] if j < per else 0.0)
					index_out.append(remap[src])
		if index_out.is_empty():
			return null
		return _array_mesh(verts_out, normals_out, colors_out, bones_out, weights_out, index_out)

	static func _array_mesh(verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, bones: PackedInt32Array, weights: PackedFloat32Array, indices: PackedInt32Array) -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		arrays[Mesh.ARRAY_INDEX] = indices
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh

	## Jupe du chiton : anneaux ajustés à la largeur réelle du bassin et des
	## cuisses, portés par le bassin en haut et par les cuisses vers l'ourlet.
	static func _skirt(all: Array, binds: Dictionary) -> ArrayMesh:
		var hips: int = binds.get("DEF-hips", 0)
		var thigh_l: int = binds.get("DEF-thigh.L", hips)
		var thigh_r: int = binds.get("DEF-thigh.R", hips)
		var rings := 7
		var sides := 32
		var y_top := 1.02
		var y_bottom := 0.6
		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		var indices := PackedInt32Array()
		for k in rings:
			var t := float(k) / float(rings - 1)
			var y := lerpf(y_top, y_bottom, t)
			var ext := _extent_at(all, y)
			var margin := lerpf(0.018, 0.075, t)
			var rx: float = ext.rx + margin
			var rz: float = ext.rz + margin * 0.8
			for s in sides + 1:
				var a := TAU * float(s) / float(sides)
				# Plis : rayon légèrement ondulé, plus marqué vers l'ourlet.
				var pleat := 1.0 + sin(a * 12.0) * 0.035 * t
				var x := sin(a) * rx * pleat
				var z: float = ext.cz + cos(a) * rz * pleat
				var hem := 0.0
				if k == rings - 1:
					hem = sin(a * 5.0) * 0.012
				verts.append(Vector3(x, y + hem, z))
				normals.append(Vector3(sin(a) / rx, 0.0, cos(a) / rz).normalized())
				var shade := 0.5 + 0.5 * sin(a * 12.0)
				colors.append(LINEN.lerp(LINEN_SHADE, shade * (0.25 + 0.45 * t)))
				var w_hips := 1.0 - 0.7 * pow(t, 1.3)
				var lean := clampf(x / maxf(rx, 0.01) * 1.6, -1.0, 1.0)
				var w_l := (1.0 - w_hips) * (0.5 + 0.5 * lean)
				var w_r := (1.0 - w_hips) * (0.5 - 0.5 * lean)
				bones.append_array(PackedInt32Array([hips, thigh_l, thigh_r, hips]))
				weights.append_array(PackedFloat32Array([w_hips, w_l, w_r, 0.0]))
		for k in rings - 1:
			for s in sides:
				var a := k * (sides + 1) + s
				var b := a + sides + 1
				indices.append_array(PackedInt32Array([a, a + 1, b, a + 1, b + 1, b]))
		return _array_mesh(verts, normals, colors, bones, weights, indices)

	static func _extent_at(all: Array, y: float) -> Dictionary:
		var max_x := 0.12
		var min_z := INF
		var max_z := -INF
		for arrays in all:
			for v in arrays[Mesh.ARRAY_VERTEX]:
				if absf(v.y - y) < 0.03 and absf(v.x) < 0.32:
					max_x = maxf(max_x, absf(v.x))
					min_z = minf(min_z, v.z)
					max_z = maxf(max_z, v.z)
		if min_z == INF:
			min_z = -0.1
			max_z = 0.1
		return {"rx": max_x, "rz": (max_z - min_z) * 0.5, "cz": (max_z + min_z) * 0.5}

	## Tête : le crâne du mannequin est lisse et peu détaillé ; cheveux bouclés,
	## barbe, nez, arcades et yeux sont des volumes fins posés sur l'ellipsoïde
	## du crâne (mesuré : centre y 1,70, demi-axes 0,088 × 0,13 × 0,115) et
	## portés par l'os de la tête.
	const HEAD_C := Vector3(0.0, 1.695, 0.0)
	const HEAD_R := Vector3(0.089, 0.135, 0.116)

	static func _head_parts(skeleton: Skeleton3D) -> void:
		var head_bone := skeleton.find_bone("DEF-head")
		if head_bone < 0:
			return
		var attach := BoneAttachment3D.new()
		attach.name = "HeadDress"
		attach.bone_name = "DEF-head"
		skeleton.add_child(attach)
		var rest := skeleton.get_bone_global_rest(head_bone)
		var holder := Node3D.new()
		holder.name = "RestSpace"
		attach.add_child(holder)
		# Les volumes sont décrits dans l'espace du squelette au repos.
		holder.transform = rest.affine_inverse()
		var hair := _ellipsoid_patch(HEAD_R + Vector3(0.013, 0.014, 0.013), 0.007, HAIR,
				func(p: Vector3) -> bool:
					var zn := p.z / HEAD_R.z
					return p.y + HEAD_C.y > lerpf(1.6, 1.772, smoothstep(-0.35, 0.75, zn)))
		var beard := _ellipsoid_patch(HEAD_R + Vector3(0.01, 0.0, 0.012), 0.006, BEARD,
				func(p: Vector3) -> bool:
					var zn := p.z / HEAD_R.z
					var y := p.y + HEAD_C.y
					if zn < -0.05:
						return false
					# Favoris sur les joues, barbe pleine sous la bouche.
					var top := lerpf(1.675, 1.645, smoothstep(0.3, 0.85, zn))
					return y < top, 1.18)
		for part in [[hair, "Hair", 0.88], [beard, "Beard", 0.9]]:
			var node := MeshInstance3D.new()
			node.name = part[1]
			node.mesh = part[0]
			node.position = HEAD_C
			node.material_override = _material(part[2], true)
			holder.add_child(node)
		var face_z := HEAD_C.z + HEAD_R.z
		# Nez : petit volume en pointe au milieu du visage.
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var top := Vector3(0.0, 0.022, -0.012)
		var tip := Vector3(0.0, -0.016, 0.022)
		var left := Vector3(-0.016, -0.022, -0.004)
		var right := Vector3(0.016, -0.022, -0.004)
		var under := Vector3(0.0, -0.026, 0.008)
		st.set_color(SKIN)
		for tri in [[top, tip, left], [top, right, tip], [left, tip, under], [tip, right, under]]:
			for p in tri:
				st.add_vertex(p)
		st.generate_normals()
		_head_piece(holder, "Nose", st.commit(), Vector3(0.0, 1.693, face_z - 0.006), 0.6)
		# Arcades : un bourrelet qui met les yeux dans l'ombre.
		_head_piece(holder, "Brow", _blob_mesh(Vector3(0.07, 0.012, 0.016), SKIN), Vector3(0.0, 1.726, face_z - 0.016), 0.6)
		for side in [-1.0, 1.0]:
			_head_piece(holder, "Eye", _blob_mesh(Vector3(0.013, 0.008, 0.006), Color("21170f")), Vector3(side * 0.034, 1.708, face_z - 0.013), 0.4)

	static func _head_piece(holder: Node3D, piece_name: String, mesh: Mesh, at: Vector3, roughness: float) -> void:
		var node := MeshInstance3D.new()
		node.name = piece_name
		node.mesh = mesh
		node.position = at
		node.material_override = _material(roughness, false)
		holder.add_child(node)

	static func _blob_mesh(radii: Vector3, color: Color) -> ArrayMesh:
		return _ellipsoid_patch(radii, 0.0, color, func(_p: Vector3) -> bool: return true, 1.0, 10, 14)

	## Morceau d'ellipsoïde (centré sur l'origine) gardé là où keep(p) est vrai ;
	## curls ajoute des boucles, sag allonge le bas (barbe).
	static func _ellipsoid_patch(radii: Vector3, curls: float, color: Color, keep: Callable, sag: float = 1.0, lat: int = 28, lon: int = 44) -> ArrayMesh:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var grid := []
		for i in lat + 1:
			var row := []
			var th := PI * float(i) / float(lat)
			for j in lon + 1:
				var ph := TAU * float(j) / float(lon)
				var n := Vector3(sin(th) * sin(ph), cos(th), sin(th) * cos(ph))
				var p := n * radii
				if p.y < 0.0:
					p.y *= sag
				if curls > 0.0:
					var bump := absf(sin(p.x * 260.0 + 0.4) * sin(p.y * 240.0) * sin(p.z * 250.0 + 1.1))
					p += n * curls * bump
				row.append(p)
			grid.append(row)
		for i in lat:
			for j in lon:
				var a: Vector3 = grid[i][j]
				var b: Vector3 = grid[i][j + 1]
				var c: Vector3 = grid[i + 1][j]
				var d: Vector3 = grid[i + 1][j + 1]
				if not (keep.call(a) and keep.call(b) and keep.call(c) and keep.call(d)):
					continue
				var shade := color.darkened(0.1 * absf(sin(float(i * 7 + j * 3))))
				st.set_color(shade)
				# Faces avant dans le sens horaire vu de l'extérieur.
				for p in [a, b, c, b, d, c]:
					st.add_vertex(p)
		st.generate_normals()
		return st.commit()

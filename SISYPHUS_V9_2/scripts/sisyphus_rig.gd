extends Node3D
## Sisyphe sur un vrai corps humain animé.
##
## V15.62 : mannequin articulé de l'Universal Animation Library (Quaternius, CC0).
## V15.74 : corps continu des Universal Base Characters (Quaternius, CC0,
## assets/characters/ubc) : peau texturée (bronze hâlé), visage, yeux, sourcils,
## cheveux et barbe du kit. Les animations de l'Universal Animation Library
## (assets/characters/ual, même squelette) sont recalées une fois sur ses os au
## repos (rotations ramenées au repos du corps, seul le bassin garde ses
## translations). Ce script l'habille à l'exécution (exomis taillée sur le corps,
## jupe plissée, ceinture, sandales, brassards) et choisit l'animation selon la
## phase lue sur main.gd, sans rien y changer : poussée, marche de la redescente,
## attente.
##
## main.gd et push_feedback.gd animent toujours les anciens pivots (LeftHip,
## Torso, LeftShoulder, HeadAnchor...). Ils restent dans l'arbre, invisibles, et
## sont recalés ici sur les os à chaque image : les pièces de la Forge
## (gantelets, jambières) et l'écharpe suivent le corps. Le pas de tête de
## push_feedback.gd est reporté sur l'os du cou.

const BODY := preload("res://assets/characters/ubc/Superhero_Male_FullBody.gltf")
const ANIMATIONS := preload("res://assets/characters/ual/UAL1_Standard.glb")
const StaminaPose = preload("res://scripts/stamina_pose.gd")
const HAIR_SCENES := {
	"Hair": preload("res://assets/characters/ubc/Hair_SimpleParted.gltf"),
	"Beard": preload("res://assets/characters/ubc/Hair_Beard.gltf"),
}
## Animations recalées sur le corps (les autres restent dans le .glb).
const USED_ANIMATIONS := ["Push", "Walk", "Jog_Fwd", "Sprint", "Idle", "Death01", "Hit_Chest"]
## Os du kit (noms Unreal) lus par ce script.
const BONE_NAMES := ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head", "upperarm_l", "lowerarm_l",
		"upperarm_r", "lowerarm_r", "thigh_l", "calf_l", "thigh_r", "calf_r"]

## Teintes multipliées par la texture de peau (blanc = peau telle quelle).
const SKIN_DUST := Color("e6d2bc")
const STRAP := Color("8a6a52")
const LINEN := Color("a38c68")
const LINEN_SHADE := Color("7a6548")
const LEATHER := Color("5b3d27")
const SOLE := Color("4a3a2e")
const HAIR := Color("4f3a29")

## Taille du corps (le corps du kit mesure 1,82 m ; Sisyphe ~1,9 m).
const BODY_SCALE := 1.04
## Recul du corps vers le rocher pendant la poussée (mètres, vers -Z du pivot).
const PUSH_REACH := 0.32
## V15.90 : Dévers. Le buste penche du côté où le rocher dérive (rad, au plus),
## l'appui glisse d'autant ; plus fort pendant un dérapage.
const DEVERS_LEAN := 0.14
const DEVERS_SHIFT := 0.07
const DEVERS_FULL_DRIFT := 0.5
const SLIP_LEAN := 0.12
## Pose de poussée renforcée (radians, à plein effort) : bras abaissés vers la
## poitrine, dos plus courbé, épaule dans le rocher.
const PUSH_ARMS_DOWN := 0.24
const PUSH_BACK_BEND := 0.1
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
var _push_weight := 0.0
## Penché latéral lissé (rad) : négatif vers la vallée (x < 0), positif vers la paroi.
var _side_lean := 0.0
## « Le corps parle » (V15.73, stamina_pose.gd) : pose de fatigue lissée.
var _fatigue := {"lean": 0.0, "knee": 0.0, "breath_rate": 0.25, "breath_volume": 0.0}
var _breath_phase := 0.0
var _base_pose := {}
var _written := {}

## Bibliothèque recalée, partagée par toutes les instances.
static var _library: AnimationLibrary


func _init() -> void:
	name = "Sisyphus"
	# Après main.gd et push_feedback.gd (priorité 0) : on lit leurs pivots
	# de l'image courante, et on passe après l'AnimationPlayer.
	process_priority = 100


func setup(main_node: Node) -> void:
	host = main_node
	body = BODY.instantiate() as Node3D
	body.name = "Body"
	add_child(body)
	body.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * BODY_SCALE), Vector3.ZERO)
	skeleton = body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	player = AnimationPlayer.new()
	player.name = "AnimationPlayer"
	body.add_child(player)
	player.root_node = NodePath("..")
	player.add_animation_library("", retargeted_library(skeleton))
	for bone in BONE_NAMES:
		_bones[bone] = skeleton.find_bone(bone)
	SisyphusDress.dress(skeleton)
	# Pivot du buste : au repos, il garde l'orientation du personnage (axes du nœud racine).
	var hips_rest := skeleton.get_bone_global_rest(_bones["pelvis"]).basis.orthonormalized()
	_offsets["torso"] = hips_rest.inverse() * Basis(Vector3.UP, PI)
	for anim in ["Push", "Walk", "Jog_Fwd", "Idle", "Sprint"]:
		if player.has_animation(anim):
			player.get_animation(anim).loop_mode = Animation.LOOP_LINEAR
	_play("Idle", 0.0, 1.0)
	_last_pos = global_position if is_inside_tree() else Vector3.ZERO


## Animations de l'Universal Animation Library rejouées sur le corps des Base
## Characters : même hiérarchie d'os, repos légèrement différents (jusqu'à 11°
## au buste, 6 cm aux hanches). Chaque rotation garde la même rotation relative
## au repos dans l'espace du parent : la déformation du corps est celle prévue
## par l'animation. Seul le bassin garde ses translations, mises à sa hauteur.
static func retargeted_library(target: Skeleton3D) -> AnimationLibrary:
	if _library != null:
		return _library
	_library = retarget_for(target, USED_ANIMATIONS)
	return _library


## Bibliothèque recalée sur un squelette donné, sans cache (V15.94 : les Fidèles,
## dont le corps féminin a d'autres poses de repos).
static func retarget_for(target: Skeleton3D, names: Array) -> AnimationLibrary:
	var source := ANIMATIONS.instantiate()
	var source_skeleton := source.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var source_player := source.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var library := AnimationLibrary.new()
	var pelvis_src := source_skeleton.find_bone("pelvis")
	var pelvis_dst := target.find_bone("pelvis")
	var height_ratio := 1.0
	if pelvis_src >= 0 and pelvis_dst >= 0:
		height_ratio = target.get_bone_global_rest(pelvis_dst).origin.y / maxf(0.01, source_skeleton.get_bone_global_rest(pelvis_src).origin.y)
	for anim_name in names:
		if not source_player.has_animation(anim_name):
			continue
		var anim := source_player.get_animation(anim_name).duplicate(true) as Animation
		for t in range(anim.get_track_count() - 1, -1, -1):
			var bone_name := String(anim.track_get_path(t).get_concatenated_subnames())
			var src := source_skeleton.find_bone(bone_name)
			var dst := target.find_bone(bone_name)
			var kind := anim.track_get_type(t)
			if src < 0 or dst < 0 or kind == Animation.TYPE_SCALE_3D or (kind == Animation.TYPE_POSITION_3D and bone_name != "pelvis"):
				anim.remove_track(t)
				continue
			if kind == Animation.TYPE_ROTATION_3D:
				var src_rest := source_skeleton.get_bone_rest(src).basis.get_rotation_quaternion()
				var dst_rest := target.get_bone_rest(dst).basis.get_rotation_quaternion()
				var fix := src_rest.inverse() * dst_rest
				for k in anim.track_get_key_count(t):
					var q: Quaternion = anim.track_get_key_value(t, k)
					anim.track_set_key_value(t, k, (q * fix).normalized())
			elif kind == Animation.TYPE_POSITION_3D:
				var src_origin := source_skeleton.get_bone_rest(src).origin
				var dst_origin := target.get_bone_rest(dst).origin
				for k in anim.track_get_key_count(t):
					var p: Vector3 = anim.track_get_key_value(t, k)
					anim.track_set_key_value(t, k, dst_origin + (p - src_origin) * height_ratio)
		library.add_animation(anim_name, anim)
	source.free()
	return library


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
	# Genoux pliés par la fatigue : le bassin descend d'autant, les pieds restent au sol.
	var crouch := 0.9 * BODY_SCALE * (1.0 - cos(float(_fatigue["knee"]) * _push_weight * 0.5))
	_update_side_lean(delta)
	var shift := DEVERS_SHIFT * clampf(_side_lean / DEVERS_LEAN, -2.0, 2.0) * _push_weight
	body.transform = Transform3D(lean * Basis(Vector3.UP, PI).scaled(Vector3.ONE * BODY_SCALE), Vector3(shift, -bob - crouch, -_reach))
	_update_fatigue(delta)
	_apply_push_pose(1.0 if current == "Push" else 0.0)
	_apply_head()
	_follow_pivots()


## Rotation ajoutée à un os après l'animation, autour d'un axe de l'espace du
## squelette (face +Z, X = gauche du personnage). Une piste constante n'est pas
## réécrite par l'AnimationPlayer à chaque image : on repart alors de la pose
## d'avant notre retouche, sinon la rotation s'accumulerait.
## Dévers lu sur path_hazards.gd (dérive du rocher, dérapage en cours), lissé.
func _update_side_lean(delta: float) -> void:
	var target := 0.0
	var hazards = host.get("hazards") if is_instance_valid(host) else null
	if hazards != null:
		var drift := float(hazards.get("devers_drift") if hazards.get("devers_drift") != null else 0.0)
		target = clampf(drift / DEVERS_FULL_DRIFT, -1.0, 1.0) * DEVERS_LEAN
		var sliding := float(hazards.get("slip_slide_left") if hazards.get("slip_slide_left") != null else 0.0)
		if sliding > 0.0 and absf(drift) > 0.0:
			target += signf(drift) * SLIP_LEAN
	_side_lean = lerpf(_side_lean, target, clampf(delta * 3.0, 0.0, 1.0))


func side_lean() -> float:
	return _side_lean


func _rotate_bone(bone: int, axis: Vector3, angle: float, roll := 0.0) -> void:
	if bone < 0:
		return
	var current_rot := skeleton.get_bone_pose_rotation(bone)
	var base := current_rot
	if _written.has(bone) and current_rot.is_equal_approx(_written[bone]):
		base = _base_pose[bone]
	var result := base
	if absf(angle) > 0.0001 or absf(roll) > 0.0001:
		var parent := skeleton.get_bone_parent(bone)
		var parent_basis := skeleton.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis()
		var local := parent_basis.inverse() * Basis(Vector3.BACK, roll) * Basis(axis, angle) * parent_basis
		result = (local * Basis(base)).get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(bone, result)
	_base_pose[bone] = base
	_written[bone] = result


## Fatigue lue sur main.gd (endurance, épuisement), lissée pour que la pose
## change sans à-coup.
func _update_fatigue(delta: float) -> void:
	var target := {"lean": 0.0, "knee": 0.0, "breath_rate": 0.25, "breath_volume": 0.0}
	if is_instance_valid(host) and host.has_method("_max_stamina"):
		target = StaminaPose.pose(float(_host_value("stamina", 100.0)), float(host.call("_max_stamina")), bool(_host_value("exhausted", false)))
	var k := clampf(delta * 2.5, 0.0, 1.0)
	for key in ["lean", "knee", "breath_rate", "breath_volume"]:
		_fatigue[key] = lerpf(float(_fatigue[key]), float(target.get(key, 0.0)), k)
	_breath_phase = fposmod(_breath_phase + delta * TAU * float(_fatigue["breath_rate"]), TAU)


## La poussée de l'animation garde les bras à l'horizontale, mains au-dessus de
## la tête vue de dos : on les ramène vers la poitrine et on courbe le dos.
## Par-dessus, la fatigue penche le buste, plie les genoux et fait souffler.
func _apply_push_pose(weight: float) -> void:
	_push_weight = lerpf(_push_weight, clampf(weight, 0.0, 1.0), 0.2)
	var lean := float(_fatigue["lean"]) * _push_weight
	var knee := float(_fatigue["knee"]) * _push_weight
	# Souffle : la poitrine se soulève, plus fort quand il est à bout.
	var breath := sin(_breath_phase) * (0.012 + 0.05 * float(_fatigue["breath_volume"]))
	# Dévers : roulis autour de l'avant du squelette (+Z), positif vers x > 0 du monde.
	var roll := _side_lean * _push_weight
	_rotate_bone(_bones.get("spine_01", -1), Vector3.RIGHT, PUSH_BACK_BEND * _push_weight + lean * 0.55, roll * 0.55)
	_rotate_bone(_bones.get("spine_02", -1), Vector3.RIGHT, lean * 0.45, roll * 0.45)
	_rotate_bone(_bones.get("spine_03", -1), Vector3.RIGHT, -breath)
	for side in ["l", "r"]:
		_rotate_bone(_bones.get("upperarm_" + side, -1), Vector3.RIGHT, PUSH_ARMS_DOWN * _push_weight)
		# L'avant-bras remonte un peu : les paumes restent sur le rocher.
		_rotate_bone(_bones.get("lowerarm_" + side, -1), Vector3.RIGHT, -PUSH_ARMS_DOWN * 0.45 * _push_weight)
		# Genoux : la cuisse avance, le tibia recule, le pied reste sous lui.
		_rotate_bone(_bones.get("thigh_" + side, -1), Vector3.RIGHT, -knee * 0.5)
		_rotate_bone(_bones.get("calf_" + side, -1), Vector3.RIGHT, knee)


func _apply_head() -> void:
	var anchor := find_child("HeadAnchor", true, false) as Node3D
	var neck: int = _bones.get("neck_01", -1)
	if anchor == null or neck < 0:
		return
	# Rotation voulue dans l'espace du pivot (face -Z) ramenée dans celui du squelette (face +Z).
	var extra := Basis.from_euler(Vector3(-anchor.rotation.x, 0.0, -anchor.rotation.z))
	var axis := extra.get_rotation_quaternion().get_axis() if extra.get_rotation_quaternion().get_angle() > 0.0001 else Vector3.RIGHT
	_rotate_bone(neck, axis.normalized(), extra.get_rotation_quaternion().get_angle())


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
		var xf := _bone_xform("pelvis", _offsets["torso"])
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
			arm.global_transform = _bone_xform("upperarm_" + side.to_lower(), arm_axis)
			var elbow := arm.get_node_or_null("Elbow") as Node3D
			if elbow:
				elbow.global_transform = _bone_xform("lowerarm_" + side.to_lower(), arm_axis)
		var leg := host.get("sisyphus_left_leg" if side == "L" else "sisyphus_right_leg") as Node3D if is_instance_valid(host) else null
		if is_instance_valid(leg):
			leg.global_transform = _bone_xform("thigh_" + side.to_lower(), leg_axis)
			var knee := leg.get_node_or_null("Knee") as Node3D
			if knee:
				knee.global_transform = _bone_xform("calf_" + side.to_lower(), leg_axis)


## Habillage du corps, construit une fois à partir de ses propres sommets
## (position de repos en T, face +Z) : rien n'est une primitive.
class SisyphusDress:
	static func dress(skeleton: Skeleton3D) -> void:
		var body_node: MeshInstance3D = null
		for child in skeleton.get_children():
			if child is MeshInstance3D:
				var mesh_node := child as MeshInstance3D
				if body_node == null or mesh_node.mesh.get_faces().size() > body_node.mesh.get_faces().size():
					body_node = mesh_node
		if body_node == null:
			return
		body_node.name = "BodyMesh"
		var skin := body_node.skin
		var binds := {}
		for i in skin.get_bind_count():
			var bind_name := String(skin.get_bind_name(i))
			if bind_name.is_empty():
				bind_name = skeleton.get_bone_name(skin.get_bind_bone(i))
			binds[bind_name] = i
		var source := body_node.mesh
		# Sommets du corps, toutes surfaces confondues.
		var all := []
		for s in source.get_surface_count():
			all.append(source.surface_get_arrays(s))

		var body_mesh := ArrayMesh.new()
		for s in all.size():
			var arrays: Array = all[s]
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var colors := PackedColorArray()
			colors.resize(verts.size())
			for i in verts.size():
				colors[i] = _skin_tint(verts[i])
			arrays[Mesh.ARRAY_COLOR] = colors
			var flags: int = source.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
			body_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
			body_mesh.surface_set_material(s, _skin_material(source.surface_get_material(s)))
		body_node.mesh = body_mesh

		var cloth := _shell(all, 0.009, func(v: Vector3, _n: Vector3) -> bool: return _exomis_region(v), func(v: Vector3, _n: Vector3) -> Color: return _linen(v), 0.0, func(v: Vector3) -> float: return _exomis_cut(v))
		var skirt := _skirt(all, binds)
		var belt := _belt(all, binds)
		var parts := [[cloth, "Exomis", 0.92], [skirt, "Skirt", 0.92], [belt, "Belt", 0.7]]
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
		_hair(skeleton)

	## Peau du kit (texture, relief, rugosité) : teinte multipliée par les
	## couleurs de sommet, diffusion sous la peau en Forward+, liseré doré.
	static func _skin_material(imported: Material) -> StandardMaterial3D:
		var material: StandardMaterial3D
		if imported is StandardMaterial3D:
			material = (imported as StandardMaterial3D).duplicate() as StandardMaterial3D
		else:
			material = StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.albedo_color = Color.WHITE
		material.metallic = 0.0
		material.metallic_specular = 0.42
		material.roughness = 0.9
		material.subsurf_scatter_enabled = true
		material.subsurf_scatter_strength = 0.3
		material.subsurf_scatter_skin_mode = true
		material.rim_enabled = true
		material.rim = 0.22
		material.rim_tint = 0.55
		material.cull_mode = BaseMaterial3D.CULL_BACK
		return material

	static func _material(roughness: float, double_sided: bool) -> StandardMaterial3D:
		var material := StandardMaterial3D.new()
		material.vertex_color_use_as_albedo = true
		material.vertex_color_is_srgb = true
		material.roughness = roughness
		material.metallic_specular = 0.35
		if double_sided:
			material.cull_mode = BaseMaterial3D.CULL_DISABLED
		return material

	## Teinte multipliée par la texture de peau : poussière des chemins sur les
	## mollets, sandales (semelle, lanières croisées), brassards de cuir.
	static func _skin_tint(v: Vector3) -> Color:
		var color := Color.WHITE
		if v.y < 0.45:
			color = color.lerp(SKIN_DUST, clampf((0.45 - v.y) / 0.35, 0.0, 1.0))
		if v.y < 0.035:
			return SOLE
		if v.y < 0.3 and absf(v.x) < 0.24:
			var leg_x := 0.114 * signf(v.x)
			var angle := atan2(v.x - leg_x, v.z + 0.04)
			var band := fposmod(v.y + angle * 0.012, 0.075)
			if band < 0.017 or (v.y < 0.09 and v.z > 0.0 and absf(fposmod(v.x * 40.0 + v.z * 25.0, 1.0) - 0.5) < 0.16):
				return STRAP
		# Brassards de cuir (bras en T au repos : avant-bras le long de X).
		var ax := absf(v.x)
		if ax > 0.55 and ax < 0.68 and v.y > 1.36:
			return LEATHER.lightened(0.35)
		return color

	static func _in_exomis(v: Vector3) -> bool:
		return _exomis_region(v) and _exomis_cut(v) >= 0.0

	## Zone portée par l'exomis, hors coupe diagonale.
	static func _exomis_region(v: Vector3) -> bool:
		if v.y < 0.8 or v.y > 1.56:
			return false
		var ax := absf(v.x)
		# Bras en T : rien au-delà de l'épaule.
		if v.y > 1.3 and ax > 0.23:
			return false
		# Cou.
		if v.y > 1.47 and ax < 0.085:
			return false
		return true

	## Distance signée à la coupe de l'exomis (positive dans le tissu) :
	## l'épaule droite (x < 0) et le côté droit de la poitrine restent nus.
	static func _exomis_cut(v: Vector3) -> float:
		return lerpf(1.24, 1.54, clampf((v.x + 0.14) / 0.3, 0.0, 1.0)) - v.y

	static func _linen(v: Vector3) -> Color:
		# Plis verticaux et ceinture de cuir à la taille.
		if v.y > 0.985 and v.y < 1.035:
			return LEATHER
		var angle := atan2(v.x, v.z)
		var fold := 0.5 + 0.5 * sin(angle * 9.0 + v.y * 3.0)
		var color := LINEN.lerp(LINEN_SHADE, fold * 0.55)
		# Lisière du drapé, plus sombre.
		if _exomis_cut(v) < 0.022:
			color = color.darkened(0.18)
		# Poussière vers l'ourlet.
		return color.lerp(LINEN_SHADE.darkened(0.2), clampf((1.0 - v.y) / 0.25, 0.0, 1.0) * 0.35)

	## Coque décalée le long des normales sur les triangles retenus ;
	## mêmes os, mêmes poids : elle se déforme avec le corps. Avec field, les
	## triangles à cheval sur field = 0 sont découpés : bord net, pas crénelé.
	static func _shell(all: Array, offset: float, keep: Callable, paint: Callable, curls: float = 0.0, field: Callable = Callable()) -> ArrayMesh:
		var out := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(),
				"b": PackedInt32Array(), "w": PackedFloat32Array(), "i": PackedInt32Array()}
		for arrays in all:
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			var per := bones.size() / maxi(verts.size(), 1)
			var remap := {}
			var cuts := {}
			var emit := func(src: int, pos: Vector3, normal: Vector3) -> int:
				var push := offset
				if curls > 0.0:
					push += curls * absf(sin(pos.x * 71.0) * sin(pos.y * 83.0 + 1.3) * sin(pos.z * 67.0 + 0.7))
				out["v"].append(pos + normal * push)
				out["n"].append(normal)
				out["c"].append(paint.call(pos, normal))
				for j in 4:
					out["b"].append(bones[src * per + j] if j < per else 0)
					out["w"].append(weights[src * per + j] if j < per else 0.0)
				return out["v"].size() - 1
			for t in range(0, indices.size(), 3):
				var tri := [indices[t], indices[t + 1], indices[t + 2]]
				if not (keep.call(verts[tri[0]], normals[tri[0]]) and keep.call(verts[tri[1]], normals[tri[1]]) and keep.call(verts[tri[2]], normals[tri[2]])):
					continue
				var d := [1.0, 1.0, 1.0]
				if field.is_valid():
					d = [field.call(verts[tri[0]]), field.call(verts[tri[1]]), field.call(verts[tri[2]])]
				if d[0] < 0.0 and d[1] < 0.0 and d[2] < 0.0:
					continue
				# Polygone découpé (Sutherland-Hodgman sur un seul plan).
				var poly: Array[int] = []
				for k in 3:
					var a: int = tri[k]
					var b: int = tri[(k + 1) % 3]
					var da: float = d[k]
					var db: float = d[(k + 1) % 3]
					if da >= 0.0:
						if not remap.has(a):
							remap[a] = emit.call(a, verts[a], normals[a])
						poly.append(remap[a])
					if (da >= 0.0) != (db >= 0.0):
						var key := Vector2i(mini(a, b), maxi(a, b))
						if not cuts.has(key):
							var f := da / (da - db)
							var inside := a if da >= 0.0 else b
							cuts[key] = emit.call(inside, verts[a].lerp(verts[b], f), normals[a].lerp(normals[b], f).normalized())
						poly.append(cuts[key])
				for k in range(1, poly.size() - 1):
					out["i"].append_array(PackedInt32Array([poly[0], poly[k], poly[k + 1]]))
		if out["i"].is_empty():
			return null
		return _array_mesh(out["v"], out["n"], out["c"], out["b"], out["w"], out["i"])

	## Ceinture de cuir roulée au-dessus de la jupe.
	static func _belt(all: Array, binds: Dictionary) -> ArrayMesh:
		var hips: int = binds.get("pelvis", 0)
		var y := 1.03
		var ext := _extent_at(all, y)
		var sides := 40
		var round_steps := 6
		var thick := 0.013
		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		var colors := PackedColorArray()
		var bones := PackedInt32Array()
		var weights := PackedFloat32Array()
		var indices := PackedInt32Array()
		for s in sides + 1:
			var a := TAU * float(s) / float(sides)
			var rx: float = ext.rx + 0.026
			var rz: float = ext.rz + 0.022
			var center := Vector3(sin(a) * rx, y, ext.cz + cos(a) * rz)
			var out_dir := Vector3(sin(a) / rx, 0.0, cos(a) / rz).normalized()
			for r in round_steps + 1:
				var b := TAU * float(r) / float(round_steps)
				var n := (out_dir * cos(b) + Vector3.UP * sin(b)).normalized()
				verts.append(center + n * thick * Vector3(1.0, 1.25, 1.0))
				normals.append(n)
				# Lanière tressée : bandes obliques plus sombres.
				var braid := 0.5 + 0.5 * sin(a * 30.0 + b)
				colors.append(LEATHER.lerp(LEATHER.darkened(0.35), braid * 0.6))
				bones.append_array(PackedInt32Array([hips, hips, hips, hips]))
				weights.append_array(PackedFloat32Array([1.0, 0.0, 0.0, 0.0]))
		var ring := round_steps + 1
		for s in sides:
			for r in round_steps:
				var a := s * ring + r
				var b := a + ring
				indices.append_array(PackedInt32Array([a, b, a + 1, a + 1, b, b + 1]))
		return _array_mesh(verts, normals, colors, bones, weights, indices)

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
		var hips: int = binds.get("pelvis", 0)
		var thigh_l: int = binds.get("thigh_l", hips)
		var thigh_r: int = binds.get("thigh_r", hips)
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

	## Cheveux et barbe du kit (portés par l'os de la tête), teints en brun
	## sombre comme les sourcils.
	static func _hair(skeleton: Skeleton3D) -> void:
		var hair_material := StandardMaterial3D.new()
		var tinted := {}
		for part_name in HAIR_SCENES:
			var scene: Node = (HAIR_SCENES[part_name] as PackedScene).instantiate()
			var found := scene.find_children("*", "MeshInstance3D", true, false)
			if found.is_empty():
				scene.free()
				continue
			var mesh_node := found[0] as MeshInstance3D
			mesh_node.get_parent().remove_child(mesh_node)
			scene.free()
			mesh_node.name = part_name
			skeleton.add_child(mesh_node)
			mesh_node.skeleton = NodePath("..")
			mesh_node.material_override = _hair_material(mesh_node.get_active_material(0), tinted)
		var brows := skeleton.find_child("Eyebrows", false, false) as MeshInstance3D
		if brows:
			brows.material_override = _hair_material(brows.get_active_material(0), tinted)

	static func _hair_material(imported: Material, cache: Dictionary) -> StandardMaterial3D:
		if cache.has("material"):
			return cache["material"]
		var material: StandardMaterial3D
		if imported is StandardMaterial3D:
			material = (imported as StandardMaterial3D).duplicate() as StandardMaterial3D
		else:
			material = StandardMaterial3D.new()
		material.albedo_color = HAIR
		material.roughness = 0.78
		material.metallic = 0.0
		material.metallic_specular = 0.3
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		cache["material"] = material
		return material

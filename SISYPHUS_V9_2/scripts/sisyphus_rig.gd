extends Node3D
## Sisyphe sur un vrai corps humain animé.
##
## V15.62 : mannequin articulé de l'Universal Animation Library (Quaternius, CC0).
## V15.74 : corps continu des Universal Base Characters (Quaternius, CC0,
## assets/characters/ubc) : peau texturée (bronze hâlé), visage, yeux, sourcils,
## cheveux et barbe du kit. Les animations de l'Universal Animation Library
## (assets/characters/ual, même squelette) sont recalées une fois sur ses os au
## repos (rotations ramenées au repos du corps, seul le bassin garde ses
## translations). V16.04 : ce script l'habille des vêtements de tools/couture (étoffe
## simulée, ceinture nouée, sandales, brassards), pose les pieds sur la pente et les
## paumes sur le rocher (cinématique inverse), et choisit l'animation selon la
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
## V16.04 : vêtements taillés sur ce corps par tools/couture (voir son README).
const GARMENT_SKIN := preload("res://assets/characters/vetements/sisyphe_skin.res")
const GARMENTS := {
	"Exomis": preload("res://assets/characters/vetements/sisyphe_exomis.res"),
	"Sash": preload("res://assets/characters/vetements/sisyphe_sash.res"),
	"Leather": preload("res://assets/characters/vetements/sisyphe_leather.res"),
}
const CLOTH_SHADER := preload("res://shaders/greek_cloth.gdshader")
const LEATHER_SHADER := preload("res://shaders/leather.gdshader")
const DrapeSkirt = preload("res://scripts/drape_skirt.gd")
## Animations recalées sur le corps (les autres restent dans le .glb).
const USED_ANIMATIONS := ["Push", "Walk", "Jog_Fwd", "Sprint", "Idle", "Death01", "Hit_Chest"]
## Os du kit (noms Unreal) lus par ce script.
const BONE_NAMES := ["pelvis", "spine_01", "spine_02", "spine_03", "neck_01", "Head", "upperarm_l", "lowerarm_l",
		"upperarm_r", "lowerarm_r", "hand_l", "hand_r", "thigh_l", "calf_l", "foot_l", "thigh_r", "calf_r", "foot_r"]

## Teintes multipliées par la texture de peau (blanc = peau telle quelle).
const SKIN_DUST := Color("e6d2bc")
const SKIN_ROUGHNESS := 0.88
const LINEN := Color("c4ad84")
const LINEN_SHADE := Color("5d4a33")
const SASH := Color("8a4434")
const LEATHER := Color("7a5236")
const HAIR := Color("6a5242")
## Barbe grisonnante : il pousse depuis longtemps.
const BEARD := Color("8b7a6c")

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
## V16.04 : les pieds au sol, le rocher (2,6 m) le domine : dos moins couché que dans
## l'animation, paumes à hauteur d'épaule sur le ventre de la pierre.
const PUSH_BACK_BEND := -0.16
const PALM_HEIGHT := 1.4
## Distance gardée entre la tête et la roche (mètres).
const HEAD_ROOM := 0.2
## Vitesses de référence des cycles (m/s à vitesse d'animation 1).
const WALK_REF := 1.35
const JOG_REF := 3.1
const SPRINT_REF := 6.2

var host: Node
var body: Node3D
var skeleton: Skeleton3D
var player: AnimationPlayer
var skirt: DrapeSkirt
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
var _ground_y := 0.0
## Avancée du corps vers le rocher réglée sur la longueur des bras (mètres).
var _close_in := 0.0
var _hold_back := 0.0
var _sweat := 0.0
var _shown_sweat := 0.0
var _palms := {
	"l": {"point": Vector3.ZERO, "normal": Vector3.BACK, "weight": 0.0},
	"r": {"point": Vector3.ZERO, "normal": Vector3.BACK, "weight": 0.0},
}
var _rock_node: MeshInstance3D
var _rock_faces: TriangleMesh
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
	skirt = DrapeSkirt.new()
	skirt.setup(skeleton, GARMENT_SKIN)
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

	_update_side_lean(delta)
	_update_fatigue(delta)
	_push_weight = lerpf(_push_weight, 1.0 if current == "Push" else 0.0, 0.2)
	# main.gd penche le pivot (jusqu'à -16°) et le fait rebondir pour l'ancien
	# modèle ; la poussée animée se penche déjà : on en annule l'essentiel.
	var lean := Basis(Vector3.RIGHT, -rotation.x * 0.75)
	# V16.04 : le corps est posé sur le chemin (avant, il flottait à 40 cm du sol en
	# poussée). Les genoux pliés par la fatigue abaissent le bassin.
	_ground_y = _ground_at(global_position.z)
	var crouch := 0.9 * BODY_SCALE * (1.0 - cos(float(_fatigue["knee"]) * _push_weight * 0.5)) + 0.035 * _push_weight
	var drop := clampf(_ground_y - global_position.y, -1.5, 1.5)
	var shift := DEVERS_SHIFT * clampf(_side_lean / DEVERS_LEAN, -2.0, 2.0) * _push_weight
	var surge := sin(cycle * 2.0) * 0.025 * effort
# Avancée à l'horizontale : le pivot est penché, son axe -Z plonge vers le sol.
	var heading := Basis(Vector3.UP, global_rotation.y)
	var offset := global_basis.inverse() * (heading * Vector3(shift, 0.0, -_reach - _close_in * _push_weight - surge) + Vector3(0.0, drop - crouch, 0.0))
	body.transform = Transform3D(lean * Basis(Vector3.UP, PI).scaled(Vector3.ONE * BODY_SCALE), offset)
	_begin_pose()
	_apply_push_pose()
	_apply_run_pose(phase == "descent", delta)
	_apply_head()
	_plant_feet(crouch)
	_plant_hands(delta, cycle, effort)
	_end_pose()
	skirt.step(delta)
	_update_sweat(delta)
	_follow_pivots()


## La sueur monte avec la fatigue et sèche lentement : peau luisante, étoffe foncée.
func _update_sweat(delta: float) -> void:
	var target := clampf(float(_fatigue["breath_volume"]) * 1.2, 0.0, 1.0)
	_sweat = move_toward(_sweat, target, delta * (0.25 if target > _sweat else 0.05))
	if absf(_sweat - _shown_sweat) < 0.02:
		return
	_shown_sweat = _sweat
	var skin_node := skeleton.get_node_or_null("BodyMesh") as MeshInstance3D
	var skin_material := skin_node.mesh.surface_get_material(0) as StandardMaterial3D if skin_node != null else null
	if skin_material != null:
		skin_material.roughness = lerpf(SKIN_ROUGHNESS, 0.5, _sweat)
		skin_material.metallic_specular = lerpf(0.42, 0.62, _sweat)
	var cloth := skeleton.get_node_or_null("Exomis") as MeshInstance3D
	if cloth != null:
		(cloth.material_override as ShaderMaterial).set_shader_parameter("wet", _sweat * 0.7)


## Hauteur du chemin visible sous le personnage.
func _ground_at(world_z: float) -> float:
	if is_instance_valid(host) and host.has_method("_surface_y"):
		return float(host.call("_surface_y", world_z))
	return global_position.y


## Une piste d'animation constante n'est pas réécrite par l'AnimationPlayer à chaque
## image : on repart alors de la pose d'avant nos retouches, sinon elles s'accumuleraient.
func _begin_pose() -> void:
	for key in _bones:
		var bone: int = _bones[key]
		if bone < 0:
			continue
		var pose := skeleton.get_bone_pose_rotation(bone)
		if _written.has(bone) and pose.is_equal_approx(_written[bone]):
			skeleton.set_bone_pose_rotation(bone, _base_pose[bone])
		else:
			_base_pose[bone] = pose


func _end_pose() -> void:
	for key in _bones:
		var bone: int = _bones[key]
		if bone >= 0:
			_written[bone] = skeleton.get_bone_pose_rotation(bone)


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


## Rotation ajoutée à un os après l'animation, autour d'un axe de l'espace du
## squelette (face +Z, X = gauche du personnage).
func _rotate_bone(bone: int, axis: Vector3, angle: float, roll := 0.0) -> void:
	if bone < 0 or (absf(angle) < 0.0001 and absf(roll) < 0.0001):
		return
	_turn_bone(bone, Basis(Vector3.BACK, roll) * Basis(axis, angle))


## Tourne un os (et ce qu'il porte) d'une rotation donnée dans l'espace du squelette.
func _turn_bone(bone: int, turn: Basis) -> void:
	var parent := skeleton.get_bone_parent(bone)
	var parent_basis := skeleton.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis()
	var local := parent_basis.inverse() * turn * parent_basis
	skeleton.set_bone_pose_rotation(bone, (local * Basis(skeleton.get_bone_pose_rotation(bone))).get_rotation_quaternion())


## Cinématique inverse à deux os : amène le bout du membre sur target (espace du
## squelette) en gardant le plan du coude ou du genou donné par l'animation.
func _reach_for(upper: int, lower: int, tip: int, target: Vector3) -> void:
	var a := skeleton.get_bone_global_pose(upper).origin
	var b := skeleton.get_bone_global_pose(lower).origin
	var c := skeleton.get_bone_global_pose(tip).origin
	var la := a.distance_to(b)
	var lb := b.distance_to(c)
	var span := clampf(a.distance_to(target), absf(la - lb) + 0.02, (la + lb) * 0.998)
	var dir := (target - a).normalized()
	var pole := (b - a) - dir * (b - a).dot(dir)
	if pole.length_squared() < 0.000001 or la < 0.001:
		return
	var cosine := clampf((la * la + span * span - lb * lb) / (2.0 * la * span), -1.0, 1.0)
	var joint := a + dir * la * cosine + pole.normalized() * la * sqrt(1.0 - cosine * cosine)
	_turn_bone(upper, Basis(Quaternion((b - a).normalized(), (joint - a).normalized())))
	b = skeleton.get_bone_global_pose(lower).origin
	c = skeleton.get_bone_global_pose(tip).origin
	_turn_bone(lower, Basis(Quaternion((c - b).normalized(), (a + dir * span - b).normalized())))


## Pieds sur la pente : l'animation marche à plat, chaque cheville suit le chemin et
## la semelle en prend l'inclinaison.
func _plant_feet(crouch: float) -> void:
	var xf := skeleton.global_transform
	var inverse := xf.affine_inverse()
	# Dans l'animation de poussée, les semelles restent 5,5 cm au-dessus du sol.
	var flat := _ground_y - crouch + 0.055 * _push_weight
	for side in ["l", "r"]:
		var foot: int = _bones["foot_" + side]
		if foot < 0:
			continue
		var pose := skeleton.get_bone_global_pose(foot)
		var ankle := xf * pose.origin
		var ground := _ground_at(ankle.z)
		var tilt := atan((_ground_at(ankle.z - 0.5) - ground) / 0.5)
		var lift := maxf(ankle.y - flat, 0.07)
		_reach_for(_bones["thigh_" + side], _bones["calf_" + side], foot, inverse * Vector3(ankle.x, ground + lift, ankle.z))
		# Le pied garde l'orientation de l'animation, plus la pente.
		var now := skeleton.get_bone_global_pose(foot).basis.orthonormalized()
		var slope := inverse.basis.orthonormalized() * Basis(Vector3.RIGHT, tilt) * inverse.basis.orthonormalized().inverse()
		_turn_bone(foot, slope * pose.basis.orthonormalized() * now.inverse())


## Paumes sur le rocher : un rayon part de chaque épaule vers la pierre, la main se
## pose sur le point touché, à plat sur la roche, et glisse un peu à chaque foulée.
func _plant_hands(delta: float, cycle: float, effort: float) -> void:
	var rock := _rock()
	var found := 0
	var gap := 0.0
	var xf := skeleton.global_transform
	var inverse := xf.affine_inverse()
	var arm_ratio := lerpf(0.9, 0.7, clampf(float(_fatigue["knee"]) / 0.5, 0.0, 1.0))
	for side in ["l", "r"]:
		var sign_x := -1.0 if side == "l" else 1.0
		var upper: int = _bones["upperarm_" + side]
		var lower: int = _bones["lowerarm_" + side]
		var hand: int = _bones["hand_" + side]
		var hit := {}
		if rock != null and _push_weight > 0.05 and upper >= 0 and hand >= 0:
			var shoulder := xf * skeleton.get_bone_global_pose(upper).origin
			var toward := rock.global_transform * rock.get_aabb().get_center() - shoulder
			toward.y = 0.0
			toward = (toward.normalized() - global_basis.z.normalized() * 1.6).normalized()
			var across := toward.cross(Vector3.UP).normalized()
			var slide := sin(cycle + (0.0 if side == "l" else PI)) * 0.045 * effort
			var from_point := shoulder + across * sign_x * 0.04 - toward * 0.25
			from_point.y = _ground_y + PALM_HEIGHT - 0.35 * float(_fatigue["lean"]) + slide
			hit = _touch(rock, from_point, toward)
		var state: Dictionary = _palms[side]
		if hit.is_empty() or (hit.position as Vector3).distance_to(global_position) > 3.0:
			state.weight = move_toward(float(state.weight), 0.0, delta * 4.0)
		else:
			var local_p := to_local(hit.position)
			var local_n: Vector3 = global_basis.inverse() * (hit.normal as Vector3)
			var k := 1.0 if float(state.weight) <= 0.0 else clampf(delta * 9.0, 0.0, 1.0)
			state.point = (state.point as Vector3).lerp(local_p, k)
			state.normal = (state.normal as Vector3).lerp(local_n, k).normalized()
			state.weight = move_toward(float(state.weight), 1.0, delta * 3.0)
		var weight := float(state.weight) * _push_weight
		if weight < 0.01 or upper < 0 or hand < 0:
			continue
		var point := inverse * to_global(state.point)
		var normal: Vector3 = (inverse.basis * (global_basis * (state.normal as Vector3))).normalized()
		# Doigts vers le haut, un peu vers l'extérieur, couchés sur la roche.
		var up := (inverse.basis * Vector3.UP).normalized() + Vector3(-sign_x * 0.35, 0.0, 0.0)
		var fingers := (up - normal * up.dot(normal)).normalized()
		var wrist := point + normal * 0.045 - fingers * 0.085
		var from := skeleton.get_bone_global_pose(hand)
		_reach_for(upper, lower, hand, from.origin.lerp(wrist, weight))
		# Main au repos (pose en T) : doigts le long de X, paume vers le bas.
		var rest := skeleton.get_bone_global_rest(hand).basis.orthonormalized()
		var rest_fingers := Vector3(-sign_x, 0.0, 0.0)
		var rest_frame := Basis(rest_fingers, Vector3.UP, rest_fingers.cross(Vector3.UP))
		var wanted_frame := Basis(fingers, normal, fingers.cross(normal))
		var wanted := (wanted_frame * rest_frame.inverse() * rest).orthonormalized()
		var now := skeleton.get_bone_global_pose(hand).basis.orthonormalized()
		var turned := Basis(from.basis.orthonormalized().get_rotation_quaternion().slerp(wanted.get_rotation_quaternion(), weight))
		_turn_bone(hand, turned * now.inverse())
		var shoulder_now := skeleton.get_bone_global_pose(upper).origin
		var reach := skeleton.get_bone_global_pose(lower).origin
		var arm := shoulder_now.distance_to(reach) + reach.distance_to(skeleton.get_bone_global_pose(hand).origin)
		gap += shoulder_now.distance_to(wrist) - arm * arm_ratio
		found += 1
	# Bras trop tendus ou trop pliés : tout le corps se rapproche ou recule.
	if found > 0:
		gap /= float(found)
		var ahead := -global_basis.z.normalized()
		var head := xf * (skeleton.get_bone_global_pose(_bones["Head"]) * Vector3(0.0, 0.1, 0.0))
		var face := _touch(rock, head - ahead * 0.6, ahead)
		if not face.is_empty():
			gap = minf(gap, (face.position as Vector3).distance_to(head - ahead * 0.6) - 0.6 - HEAD_ROOM)
		_close_in = clampf(_close_in + gap * clampf(delta * 4.0, 0.0, 1.0), -0.5, 0.6)
	else:
		_close_in = lerpf(_close_in, 0.0, clampf(delta * 2.0, 0.0, 1.0))


## Maillage visible du rocher (sous le pivot de push_feedback.gd).
func _rock() -> MeshInstance3D:
	if is_instance_valid(_rock_node):
		return _rock_node
	var boulder := host.get("boulder") as Node3D if is_instance_valid(host) else null
	if boulder == null:
		return null
	for node in boulder.find_children("*", "MeshInstance3D", true, false):
		var mesh := (node as MeshInstance3D).mesh
		if mesh is ArrayMesh and mesh.get_aabb().size.length() > 2.0:
			_rock_node = node
			_rock_faces = mesh.generate_triangle_mesh()
			return _rock_node
	return null


func _touch(rock: MeshInstance3D, from: Vector3, toward: Vector3) -> Dictionary:
	if _rock_faces == null:
		return {}
	var inverse := rock.global_transform.affine_inverse()
	var hit := _rock_faces.intersect_ray(inverse * from, (inverse.basis * toward).normalized())
	if hit.is_empty():
		return {}
	var normal := (inverse.basis.transposed() * (hit.normal as Vector3)).normalized()
	if normal.dot(toward) > 0.0:
		normal = -normal
	return {"position": rock.global_transform * (hit.position as Vector3), "normal": normal}


## Redescente : en courant dans la pente, le buste se retient en arrière.
func _apply_run_pose(descending: bool, delta: float) -> void:
	var target := 0.0
	if descending:
		target = {"Sprint": 0.3, "Jog_Fwd": 0.16, "Walk": 0.05}.get(current, 0.0)
	_hold_back = lerpf(_hold_back, target, clampf(delta * 4.0, 0.0, 1.0))
	_rotate_bone(_bones.get("spine_01", -1), Vector3.RIGHT, -_hold_back * 0.6)
	_rotate_bone(_bones.get("spine_03", -1), Vector3.RIGHT, -_hold_back * 0.4)
	_rotate_bone(_bones.get("neck_01", -1), Vector3.RIGHT, _hold_back * 0.5)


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


## Buste de la poussée : redressé face au rocher, penché par la fatigue et le Dévers,
## soulevé par le souffle.
func _apply_push_pose() -> void:
	var lean := float(_fatigue["lean"]) * _push_weight
	# Souffle : la poitrine se soulève, plus fort quand il est à bout.
	var breath := sin(_breath_phase) * (0.012 + 0.05 * float(_fatigue["breath_volume"]))
	# Dévers : roulis autour de l'avant du squelette (+Z), positif vers x > 0 du monde.
	var roll := _side_lean * _push_weight
	_rotate_bone(_bones.get("spine_01", -1), Vector3.RIGHT, PUSH_BACK_BEND * _push_weight + lean * 0.55, roll * 0.55)
	_rotate_bone(_bones.get("spine_02", -1), Vector3.RIGHT, lean * 0.45, roll * 0.45)
	_rotate_bone(_bones.get("spine_03", -1), Vector3.RIGHT, -breath)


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


## Habillage du corps : vêtements taillés hors ligne, matières, cheveux.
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
		var source := body_node.mesh
		# Sommets du corps, toutes surfaces confondues.
		var all := []
		for s in source.get_surface_count():
			all.append(source.surface_get_arrays(s))

		var garment: Skin = GARMENT_SKIN
		var covered: PackedByteArray = garment.get_meta("covered", PackedByteArray())
		var body_mesh := ArrayMesh.new()
		for s in all.size():
			var arrays: Array = all[s]
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var colors := PackedColorArray()
			colors.resize(verts.size())
			for i in verts.size():
				colors[i] = _skin_tint(verts[i])
			arrays[Mesh.ARRAY_COLOR] = colors
			tuck(arrays, covered, true)
			var flags: int = source.surface_get_format(s) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
			body_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
			body_mesh.surface_set_material(s, _skin_material(source.surface_get_material(s)))
		body_node.mesh = body_mesh
		# V16.04 : vêtements taillés hors ligne (tools/couture) : étoffe simulée sur ce
		# corps, ceinture nouée, sandales lacées, brassards de cuir.
		for part_name in GARMENTS:
			var node := MeshInstance3D.new()
			node.name = part_name
			node.mesh = GARMENTS[part_name]
			node.material_override = garment_material(part_name)
			skeleton.add_child(node)
			node.skin = garment
			node.skeleton = NodePath("..")
		_hair(skeleton)

	## Peau cachée par l'étoffe : rentrée (1,5 cm au buste, 4,5 cm aux cuisses que la
	## foulée soulève), ou retirée sous un chiton long (drop) : elle ne perce jamais.
	static func tuck(arrays: Array, covered: PackedByteArray, drop := false) -> void:
		# Couleurs et UV supplémentaires du kit : inutiles, et leur format ne se recopie pas.
		for extra in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3]:
			arrays[extra] = null
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		if covered.size() != verts.size():
			return
		for i in verts.size():
			if covered[i] == 1:
				verts[i] -= normals[i] * (0.015 + 0.03 * smoothstep(0.55, 0.72, verts[i].y) * (1.0 - smoothstep(0.9, 1.0, verts[i].y)))
		arrays[Mesh.ARRAY_VERTEX] = verts
		if not drop:
			return
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var kept := PackedInt32Array()
		for t in range(0, indices.size(), 3):
			if covered[indices[t]] + covered[indices[t + 1]] + covered[indices[t + 2]] < 3:
				kept.append_array(indices.slice(t, t + 3))
		arrays[Mesh.ARRAY_INDEX] = kept

	static func garment_material(part_name: String) -> Material:
		if part_name == "Leather":
			return leather_material(LEATHER)
		var cloth := ShaderMaterial.new()
		cloth.shader = CLOTH_SHADER
		if part_name == "Sash":
			cloth.set_shader_parameter("tint", SASH)
			cloth.set_shader_parameter("shade", SASH.darkened(0.6))
			cloth.set_shader_parameter("band_amount", 0.0)
			cloth.set_shader_parameter("dust_amount", 0.25)
			cloth.set_shader_parameter("thread", 300.0)
		else:
			cloth.set_shader_parameter("tint", LINEN)
			cloth.set_shader_parameter("shade", LINEN_SHADE)
			cloth.set_shader_parameter("band", SASH.darkened(0.1))
		return cloth

	## Cuir : la couleur de sommet (rouge) donne la valeur de chaque pièce.
	static func leather_material(color: Color) -> ShaderMaterial:
		var leather := ShaderMaterial.new()
		leather.shader = LEATHER_SHADER
		leather.set_shader_parameter("tint", color)
		return leather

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
		material.roughness = SKIN_ROUGHNESS
		material.subsurf_scatter_enabled = true
		material.subsurf_scatter_strength = 0.3
		material.subsurf_scatter_skin_mode = true
		material.rim_enabled = true
		material.rim = 0.14
		material.rim_tint = 0.55
		material.cull_mode = BaseMaterial3D.CULL_BACK
		return material

	## Teinte multipliée par la texture de peau : poussière des chemins sur les mollets.
	static func _skin_tint(v: Vector3) -> Color:
		var color := Color.WHITE
		if v.y < 0.45:
			color = color.lerp(SKIN_DUST, clampf((0.45 - v.y) / 0.35, 0.0, 1.0))
		# Mains et avant-bras poudrés de calcaire (bras en T au repos).
		color = color.lerp(SKIN_DUST, smoothstep(0.66, 0.8, absf(v.x)) * 0.6)
		return color

	## Cheveux et barbe du kit (portés par l'os de la tête), teints en brun
	## sombre comme les sourcils.
	static func _hair(skeleton: Skeleton3D) -> void:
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
			mesh_node.material_override = _hair_material(mesh_node.get_active_material(0), BEARD if part_name == "Beard" else HAIR)
		var brows := skeleton.find_child("Eyebrows", false, false) as MeshInstance3D
		if brows:
			brows.material_override = _hair_material(brows.get_active_material(0), HAIR)

	static func _hair_material(imported: Material, color: Color) -> StandardMaterial3D:
		var material: StandardMaterial3D
		if imported is StandardMaterial3D:
			material = (imported as StandardMaterial3D).duplicate() as StandardMaterial3D
		else:
			material = StandardMaterial3D.new()
		material.albedo_color = color
		material.roughness = 0.78
		material.metallic = 0.0
		material.metallic_specular = 0.3
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		return material

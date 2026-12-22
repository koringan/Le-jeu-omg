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
const Gestures = preload("res://scripts/sisyphus_gestures.gd")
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
## Durée d'un pas pendant les gestes (s).
const STEP_TIME := 0.22
## Redescente : rotation du corps dans un écart (rad) et distance de freinage (m).
const SWERVE_TURN := 0.42
const BRAKE_DISTANCE := 9.0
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
## Geste en cours au sommet : "", "ward", "aside", "rest" ou "shove" (sisyphus_gestures.gd).
var gesture := ""
var _gesture_from := Transform3D()
## Corps à l'image précédente : main.gd déplace le personnage d'un coup au changement de phase.
var _last_body := Transform3D()
var _last_rig := Transform3D()
## Position du rocher au début du geste.
var _rock_home := Vector3.ZERO
var _yaw := 0.0
var _rest_time := 0.0
var _clock := 0.0
## Temps depuis que le rocher s'est écrasé (s).
var _echo := 0.0
## Pieds verrouillés au sol pendant les gestes : chaque pied fait son pas quand il est trop loin.
var _soles := {}
## Redescente : vitesse latérale lissée (m/s) et freinage à l'arrivée (0-1).
var _swerve := 0.0
var _brake := 0.0
## Chantier (sisyphus_worker.gd) : prend le corps en main tant qu'il est actif.
var _worker: RefCounted
## Hauteur du sol sous ses pieds par rapport à la pente du chemin (m).
var ground_offset := 0.0
var _base_pose := {}
var _written := {}

## Bibliothèque recalée, partagée par toutes les instances.
static var _library: AnimationLibrary


## La cinématique de fin, quand elle joue (ending_scene.gd) : elle choisit le geste et l'allure.
var _scene: Object = null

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
	_scene = _host_value("ending", null)
	if _scene != null and (not is_instance_valid(_scene) or not _scene.active):
		_scene = null
	if _scene != null and _scene.body_phase != "":
		phase = _scene.body_phase
	var effort := float(_host_value("push_animation_blend", 0.0))
	var cycle := float(_host_value("climb_cycle", 0.0))
	var cycle_rate := wrapf(cycle - _last_cycle, -PI, PI) / delta
	_last_cycle = cycle
	var flat := global_position - _last_pos
	flat.y = 0.0
	_last_pos = global_position
	_update_descent(delta, phase == "descent", flat.x / delta)
	_speed = lerpf(_speed, minf(flat.length() / delta, 12.0), clampf(delta * 6.0, 0.0, 1.0))

	if _worker != null and _worker.active:
		_worker.perform(delta)
		return
	if _update_gesture(phase):
		_perform(delta, cycle, effort)
		return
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
	# Redescente : le corps se tourne vers là où il va.
	var heading_yaw := PI + clampf(_swerve / 4.2, -1.0, 1.0) * SWERVE_TURN
	body.transform = Transform3D(lean * Basis(Vector3.UP, heading_yaw).scaled(Vector3.ONE * BODY_SCALE), offset)
	_begin_pose()
	_apply_push_pose()
	_apply_run_pose(phase == "descent", delta)
	_apply_head()
	_plant_feet(crouch)
	_plant_hands(delta, cycle, effort)
	_finish_pose(delta)


## Sisyphe au chantier, créé à la première demande. Chargé ici et non en tête : les deux
## scripts se connaissent.
func worker() -> RefCounted:
	if _worker == null:
		_worker = load("res://scripts/sisyphus_worker.gd").new(self)
	return _worker


func begin_work(heading: float) -> void:
	gesture = ""
	_soles.clear()
	_yaw = heading
	_push_weight = 0.0
	_reach = 0.0


func turn_toward(heading: float, delta: float, rate: float) -> float:
	_yaw = lerp_angle(_yaw, heading, 1.0 - exp(-delta * rate))
	return _yaw


## Où sont ses pieds dans le monde : pendant un geste, il ne suit plus son pivot.
func standing_spot() -> Vector3:
	return _last_body.origin


func _finish_pose(delta: float) -> void:
	_end_pose()
	skirt.step(delta)
	_update_sweat(delta)
	_follow_pivots()
	_last_body = body.global_transform
	_last_rig = global_transform


## Choisit le geste de la phase en cours ; faux quand la pose ordinaire suffit.
func _update_gesture(phase: String) -> bool:
	var wanted := ""
	if phase == "summit_wait":
		wanted = "rest"
	elif phase == "fall":
		if gesture == "ward" or gesture == "aside" or gesture == "shove":
			wanted = gesture
		elif gesture == "rest":
			# Poussé avant d'avoir fait le tour du rocher : il s'écarte seulement.
			wanted = "shove" if _rest_time > 0.0 else "aside"
		else:
			wanted = "ward"
	if _scene != null and _scene.gesture != "":
		wanted = _scene.gesture
	if wanted == gesture:
		return wanted != ""
	if wanted != "":
		if gesture == "":
			_soles.clear()
		_gesture_from = (_last_body if _last_body != Transform3D() else body.global_transform).orthonormalized()
		var rock := host.get("boulder") as Node3D if is_instance_valid(host) else null
		_rock_home = rock.global_position if rock != null else global_position + Vector3(0.92, 0.0, -2.2)
		_yaw = _gesture_from.basis.get_euler().y - PI
		# Les paumes restent sur la roche malgré le déplacement du personnage.
		var moved := global_transform.affine_inverse() * _last_rig
		for side in _palms:
			_palms[side].point = moved * (_palms[side].point as Vector3)
			_palms[side].normal = (moved.basis * (_palms[side].normal as Vector3)).normalized()
	gesture = wanted
	_rest_time = 0.0
	_clock = 0.0
	_echo = 0.0
	return wanted != ""


## Joue le geste : place le corps dans le monde, puis pose buste, tête, pieds et bras.
func _perform(delta: float, cycle: float, effort: float) -> void:
	var t: float = float(_host_value("phase_timer", 0.0)) if _scene == null else _scene.gesture_time
	var rock := _rock()
	var rock_now := rock.global_transform * rock.get_aabb().get_center() if rock != null else _rock_home
	var start := _gesture_from.origin
	if gesture == "ward" or gesture == "aside":
		var passed := rock_now.z > start.z + 0.4
		_clock = _clock + delta if passed or _clock + delta < Gestures.PASSING else maxf(_clock, Gestures.PASSING - 0.001)
		_echo = _echo + delta if bool(_host_value("fall_impacted", false)) else 0.0
		if gesture == "ward" and _echo < Gestures.ECHO:
			_clock = minf(_clock, Gestures.CRASH)
		t = _clock
	var spot := start
	var walking := false
	var pose := {}
	var wanted_yaw := _gesture_from.basis.get_euler().y - PI
	match gesture:
		"rest":
			var from := start - _rock_home
			from.y = 0.0
			var u := (t - Gestures.WALK_START) / Gestures.WALK_TIME
			walking = u > 0.0 and u < 1.0
			spot = _rock_home + Gestures.walk_point(from, u)
			var ahead := Gestures.walk_point(from, u + 0.04) - Gestures.walk_point(from, u - 0.04)
			if walking and ahead.length() > 0.01:
				wanted_yaw = atan2(-ahead.x, -ahead.z)
			elif u >= 1.0:
				# Face à la vallée, le rocher à main gauche.
				wanted_yaw = PI - 0.25
				_rest_time = t - Gestures.WALK_START - Gestures.WALK_TIME
			else:
				wanted_yaw = _yaw
			pose = Gestures.sample(Gestures.REST, _rest_time)
			# Il lâche la roche mains devant lui.
			pose["guard"] = smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.15, 0.6, t))
			pose["brow"] = Gestures.brow_weight(_rest_time)
		"shove":
			pose = Gestures.sample(Gestures.SHOVE, t)
			spot = start.lerp(_rock_home + Gestures.FLANK, float(pose["away"]))
		"doubt":
			pose = Gestures.sample(Gestures.DOUBT, t)
		"aside":
			pose = Gestures.sample(Gestures.STAND_ASIDE, t)
			spot = start.lerp(Vector3(_rock_home.x + Gestures.ASIDE_X, 0.0, start.z), float(pose["away"]))
		_:
			pose = Gestures.sample(Gestures.WARD, t)
			spot = start.lerp(Vector3(_rock_home.x + Gestures.ASIDE_X, 0.0, start.z), float(pose["away"]))
	var to_rock := rock_now - spot
	to_rock.y = 0.0
	if gesture != "rest":
		wanted_yaw = lerp_angle(wanted_yaw, atan2(-to_rock.x, -to_rock.z), float(pose["turn"]))
	_yaw = lerp_angle(_yaw, wanted_yaw, 1.0 - exp(-delta * 9.0))
	var facing := Basis(Vector3.UP, _yaw)
	var push := float(pose.get("push", 0.0))
	_push_weight = move_toward(_push_weight, push, delta * 5.0)
	spot -= facing.z * (float(pose.get("lunge", 0.0)) + _close_in * _push_weight * float(gesture == "shove"))

	if walking:
		_play("Walk", 0.2, 1.25)
	elif push > 0.5:
		_play("Push", 0.25, 0.25)
	else:
		_play("Idle", 0.3, 1.0)
	_reach = 0.0
	_hold_back = 0.0
	_update_side_lean(delta)
	_update_fatigue(delta)
	_ground_y = _ground_at(spot.z)
	var crouch := float(pose.get("crouch", 0.0)) + 0.035 * _push_weight
	var settle := smoothstep(0.0, 0.25, t)
	spot.y = lerpf(start.y, _ground_y - crouch, settle)
	crouch = _ground_y - spot.y
	var upright := Basis(Vector3.UP, _yaw + PI)
	var tilted := Basis(_gesture_from.basis.get_rotation_quaternion().slerp(upright.get_rotation_quaternion(), settle))
	body.global_transform = Transform3D(tilted.scaled(Vector3.ONE * BODY_SCALE), spot)

	_begin_pose()
	var breath := sin(_breath_phase) * (0.015 + (0.05 if gesture == "rest" and _rest_time < 4.0 else 0.0))
	var bend := float(pose.get("bend", 0.0))
	var lean := float(pose.get("lean", 0.0))
	_rotate_bone(_bones["spine_01"], Vector3.RIGHT, bend * 0.45 + PUSH_BACK_BEND * _push_weight, lean * 0.5)
	_rotate_bone(_bones["spine_02"], Vector3.RIGHT, bend * 0.35, lean * 0.5)
	_rotate_bone(_bones["spine_03"], Vector3.RIGHT, bend * 0.2 - breath)
	if not walking:
		var valley := global_position + Vector3(-6.0, -6.0, 40.0)
		_look_at(valley if gesture == "rest" else rock_now, bend, float(pose.get("nod", 0.0)), 1.0 - 0.7 * _push_weight)
	_plant_feet(crouch, delta, not walking)
	_plant_hands(delta, cycle, effort)
	_pose_arms(pose, rock, rock_now)
	_finish_pose(delta)


## Tourne le cou et la tête vers un point, dans la limite d'un cou.
func _look_at(target: Vector3, bend: float, nod: float, weight: float) -> void:
	var inverse := skeleton.global_transform.affine_inverse()
	var dir := (inverse * target - skeleton.get_bone_global_pose(_bones["Head"]).origin).normalized()
	var yaw := clampf(atan2(dir.x, dir.z), -1.0, 1.0)
	if dir.z < 0.0:
		yaw *= clampf(1.0 + dir.z, 0.0, 1.0)
	var pitch := clampf(-asin(clampf(dir.y, -1.0, 1.0)), -0.4, 0.45) + nod - bend * 0.8
	var turn := (Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)).get_rotation_quaternion()
	var half := Basis(Quaternion().slerp(turn, 0.5 * weight))
	_turn_bone(_bones["neck_01"], half)
	_turn_bone(_bones["Head"], half)


## Bras des gestes : chaque geste donne un point pour le poignet, une direction de coude
## et une orientation de main ; les poids se mélangent.
func _pose_arms(pose: Dictionary, rock: MeshInstance3D, rock_now: Vector3) -> void:
	var xf := skeleton.global_transform
	var inverse := xf.affine_inverse()
	var chest := _turned("spine_03")
	var head := _turned("Head")
	var pelvis := _turned("pelvis")
	for side in ["l", "r"]:
		var s := 1.0 if side == "l" else -1.0
		var upper: int = _bones["upperarm_" + side]
		var lower: int = _bones["lowerarm_" + side]
		var hand: int = _bones["hand_" + side]
		var shoulder := skeleton.get_bone_global_pose(upper).origin
		var now := skeleton.get_bone_global_pose(hand)
		var length := shoulder.distance_to(skeleton.get_bone_global_pose(lower).origin) + skeleton.get_bone_global_pose(lower).origin.distance_to(now.origin)
		# [poids, poignet, coude, doigts, dos de la main]
		var moves := []
		var guard := float(pose.get("guard", 0.0))
		if guard > 0.0:
			moves.append([guard, chest * Vector3(s * 0.2, 0.14, 0.46), chest.basis * Vector3(s, -0.8, 0.0), chest.basis * Vector3(-s * 0.15, 1.0, 0.1), chest.basis * Vector3(s * 0.1, 0.0, -1.0)])
		var reach := float(pose.get("reach", 0.0)) * (1.0 if side == "l" or gesture == "shove" else 0.45)
		if reach > 0.0:
			var dir := (inverse * (rock_now + Vector3(0.0, 0.4, 0.0)) - shoulder).normalized()
			dir = (dir + Vector3(s * 0.12, 0.0, 0.25)).normalized()
			moves.append([reach, shoulder + dir * length * 0.985, Vector3(s * 0.6, -1.0, 0.0), dir, Vector3(0.0, 1.0, 0.2)])
		var hold := float(pose.get("head", 0.0))
		if hold > 0.0:
			moves.append([hold, head * Vector3(s * 0.135, 0.1, 0.085), chest.basis * Vector3(s, -0.25, 0.7), head.basis * Vector3(-s * 0.35, 0.8, -0.45), head.basis * Vector3(s, 0.35, 0.2)])
		var knees := float(pose.get("knees", 0.0))
		if knees > 0.0:
			var knee := skeleton.get_bone_global_pose(_bones["calf_" + side]).origin
			var hip := skeleton.get_bone_global_pose(_bones["thigh_" + side]).origin
			moves.append([knees, knee.lerp(hip, 0.24) + Vector3(s * 0.02, 0.05, 0.075), Vector3(s, 0.1, -0.35), (knee - hip).normalized() + Vector3(-s * 0.3, 0.0, 0.0), Vector3(s * 0.2, 0.35, 1.0)])
		var hips := float(pose.get("hips", 0.0))
		if hips > 0.0:
			moves.append([hips, pelvis * Vector3(s * 0.215, 0.07, 0.0), Vector3(s, 0.0, -0.55), pelvis.basis * Vector3(-s * 0.25, -0.35, 0.9), pelvis.basis * Vector3(s, 0.4, 0.1)])
		var brow := float(pose.get("brow", 0.0)) if side == "r" else 0.0
		if brow > 0.0:
			moves.append([brow, head * Vector3(-0.1, 0.13, 0.15), chest.basis * Vector3(-1.0, -0.2, 0.5), head.basis * Vector3(1.0, 0.15, 0.05), head.basis * Vector3(0.0, 0.5, 1.0)])
		var touch := float(pose.get("touch", 0.0)) if side == "l" else 0.0
		if touch > 0.0 and rock != null:
			var from := xf * shoulder
			from.y = _ground_y + 1.22
			var toward := rock_now - from
			toward.y = 0.0
			var hit := _touch(rock, from, (toward.normalized() + Vector3(0.0, 0.0, 0.25)).normalized())
			if not hit.is_empty():
				var normal: Vector3 = (inverse.basis * (hit.normal as Vector3)).normalized()
				var fingers := (Vector3(0.0, 0.8, 0.6) - normal * Vector3(0.0, 0.8, 0.6).dot(normal)).normalized()
				moves.append([touch, inverse * (hit.position as Vector3) + normal * 0.045 - fingers * 0.085, Vector3(0.5, -1.0, -0.4), fingers, normal])
		if not moves.is_empty():
			blend_arm(side, moves)


## Pose un bras sur la moyenne de plusieurs gestes : [poids, poignet, coude, doigts, dos de la main].
func blend_arm(side: String, moves: Array) -> void:
	var s := 1.0 if side == "l" else -1.0
	var upper: int = _bones["upperarm_" + side]
	var lower: int = _bones["lowerarm_" + side]
	var hand: int = _bones["hand_" + side]
	var shoulder := skeleton.get_bone_global_pose(upper).origin
	var now := skeleton.get_bone_global_pose(hand)
	var total := 0.0
	var strongest := 0.0
	var wrist := Vector3.ZERO
	var elbow := Vector3.ZERO
	var fingers_to := Vector3.ZERO
	var back_to := Vector3.ZERO
	for move in moves:
		total += move[0]
		strongest = maxf(strongest, move[0])
		wrist += (move[1] as Vector3) * float(move[0])
		elbow += (move[2] as Vector3).normalized() * float(move[0])
		fingers_to += (move[3] as Vector3).normalized() * float(move[0])
		back_to += (move[4] as Vector3).normalized() * float(move[0])
	var weight := minf(1.0, total)
	var bent := skeleton.get_bone_global_pose(lower).origin - shoulder
	_reach_for(upper, lower, hand, now.origin.lerp(wrist / total, weight), bent.normalized().lerp(elbow.normalized(), weight))
	_face_hand(hand, s, fingers_to.normalized(), back_to.normalized(), now, weight)


## Repère d'un os sans son orientation de repos : X = gauche, Y = haut, Z = avant.
func _turned(bone: String) -> Transform3D:
	var pose := skeleton.get_bone_global_pose(_bones[bone])
	return Transform3D(pose.basis.orthonormalized() * skeleton.get_bone_global_rest(_bones[bone]).basis.orthonormalized().inverse(), pose.origin)


## Oriente une main (repos : pose en T, doigts le long de X, dos vers le haut).
func _face_hand(hand: int, s: float, fingers: Vector3, back: Vector3, from: Transform3D, weight: float) -> void:
	var normal := (back - fingers * back.dot(fingers)).normalized()
	if fingers.length_squared() < 0.5 or normal.length_squared() < 0.5:
		return
	var rest_fingers := Vector3(s, 0.0, 0.0)
	var rest_frame := Basis(rest_fingers, Vector3.UP, rest_fingers.cross(Vector3.UP))
	var wanted := (Basis(fingers, normal, fingers.cross(normal)) * rest_frame.inverse() * skeleton.get_bone_global_rest(hand).basis.orthonormalized()).orthonormalized()
	var now := skeleton.get_bone_global_pose(hand).basis.orthonormalized()
	var turned := Basis(from.basis.orthonormalized().get_rotation_quaternion().slerp(wanted.get_rotation_quaternion(), weight))
	_turn_bone(hand, turned * now.inverse())


## Redescente : écarts de trajectoire et freinage devant le rocher.
func _update_descent(delta: float, descending: bool, side_speed: float) -> void:
	var k := clampf(delta * 7.0, 0.0, 1.0)
	_swerve = lerpf(_swerve, clampf(side_speed, -4.2, 4.2) if descending else 0.0, k)
	var left := float(_host_value("descent_to_z", INF)) - global_position.z
	_brake = lerpf(_brake, 1.0 - smoothstep(1.5, BRAKE_DISTANCE, left) if descending else 0.0, k)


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
		return float(host.call("_surface_y", world_z)) + ground_offset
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
## squelette) en gardant le plan du coude ou du genou donné par l'animation, ou en
## tournant le coude vers elbow.
func _reach_for(upper: int, lower: int, tip: int, target: Vector3, elbow := Vector3.ZERO) -> void:
	var a := skeleton.get_bone_global_pose(upper).origin
	var b := skeleton.get_bone_global_pose(lower).origin
	var c := skeleton.get_bone_global_pose(tip).origin
	var la := a.distance_to(b)
	var lb := b.distance_to(c)
	var span := clampf(a.distance_to(target), absf(la - lb) + 0.02, (la + lb) * 0.998)
	var dir := (target - a).normalized()
	var bent := b - a if elbow == Vector3.ZERO else elbow
	var pole := bent - dir * bent.dot(dir)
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
func _plant_feet(crouch: float, delta := 0.0, locked := false) -> void:
	var xf := skeleton.global_transform
	var inverse := xf.affine_inverse()
	# Dans l'animation de poussée, les semelles restent 5,5 cm au-dessus du sol.
	var flat := _ground_y - crouch + 0.055 * _push_weight
	if not locked:
		_soles.clear()
	for side in ["l", "r"]:
		var foot: int = _bones["foot_" + side]
		if foot < 0:
			continue
		var pose := skeleton.get_bone_global_pose(foot)
		var ankle := xf * pose.origin
		var lift := maxf(ankle.y - flat, 0.07)
		var pivot := Basis()
		if locked:
			var sole := _step_sole(side, ankle, delta)
			ankle = Vector3(sole.at.x, ankle.y, sole.at.z)
			lift = 0.1 + float(sole.up)
			pivot = Basis(Vector3.UP, float(sole.yaw) - _yaw)
		var ground := _ground_at(ankle.z)
		var tilt := atan((_ground_at(ankle.z - 0.5) - ground) / 0.5)
		_reach_for(_bones["thigh_" + side], _bones["calf_" + side], foot, inverse * Vector3(ankle.x, ground + lift, ankle.z))
		# Le pied garde l'orientation de l'animation, plus la pente.
		var now := skeleton.get_bone_global_pose(foot).basis.orthonormalized()
		var slope := inverse.basis.orthonormalized() * Basis(Vector3.RIGHT, tilt) * pivot * inverse.basis.orthonormalized().inverse()
		_turn_bone(foot, slope * pose.basis.orthonormalized() * now.inverse())


## Un pied reste où il est posé ; quand le corps s'est trop éloigné ou tourné, il fait un
## pas, l'un après l'autre.
func _step_sole(side: String, wanted: Vector3, delta: float) -> Dictionary:
	if not _soles.has(side):
		_soles[side] = {"at": wanted, "from": wanted, "yaw": _yaw, "from_yaw": _yaw, "t": 1.0, "up": 0.0}
	var sole: Dictionary = _soles[side]
	var other: Dictionary = _soles.get("r" if side == "l" else "l", {})
	var gap := wanted - (sole.at as Vector3)
	gap.y = 0.0
	var twist := absf(angle_difference(float(sole.yaw), _yaw))
	if float(sole.t) >= 1.0:
		var other_busy := not other.is_empty() and float(other.t) < 0.7
		if (gap.length() > 0.13 or twist > 0.45) and (not other_busy or gap.length() > 0.5):
			sole.t = 0.0
			sole.from = sole.at
			sole.from_yaw = sole.yaw
	if float(sole.t) < 1.0:
		sole.t = minf(1.0, float(sole.t) + delta / STEP_TIME)
		var u := smoothstep(0.0, 1.0, float(sole.t))
		sole.at = (sole.from as Vector3).lerp(wanted, u)
		sole.yaw = lerp_angle(float(sole.from_yaw), _yaw, u)
		sole.up = sin(PI * float(sole.t)) * 0.09
	else:
		sole.up = 0.0
	return sole


## Paumes sur le rocher : un rayon part de chaque épaule vers la pierre, la main se
## pose sur le point touché, à plat sur la roche, et glisse un peu à chaque foulée.
func _plant_hands(delta: float, cycle: float, effort: float) -> void:
	var rock := _rock()
	var found := 0
	var gap := 0.0
	var xf := skeleton.global_transform
	var inverse := xf.affine_inverse()
	var back := global_basis.z.normalized() if gesture == "" else Basis(Vector3.UP, _yaw).z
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
			toward = (toward.normalized() - back * 1.6).normalized()
			var across := toward.cross(Vector3.UP).normalized()
			var slide := sin(cycle + (0.0 if side == "l" else PI)) * 0.045 * effort
			var from_point := shoulder + across * sign_x * 0.04 - toward * 0.25
			from_point.y = _ground_y + PALM_HEIGHT - 0.35 * float(_fatigue["lean"]) + slide
			hit = _touch(rock, from_point, toward)
		var state: Dictionary = _palms[side]
		if hit.is_empty() or (hit.position as Vector3).distance_to(body.global_position) > 3.0:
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
		var ahead := -back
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
		target = {"Sprint": 0.3, "Jog_Fwd": 0.16, "Walk": 0.05}.get(current, 0.0) + 0.2 * _brake
	_hold_back = lerpf(_hold_back, target, clampf(delta * 4.0, 0.0, 1.0))
	# Il se penche dans l'écart, bras ouverts pour l'équilibre, et se rejette en arrière
	# pour s'arrêter devant le rocher.
	var bank := -clampf(_swerve / 4.2, -1.0, 1.0) * 0.2
	_rotate_bone(_bones.get("spine_01", -1), Vector3.RIGHT, -_hold_back * 0.6, bank)
	_rotate_bone(_bones.get("spine_03", -1), Vector3.RIGHT, -_hold_back * 0.4)
	_rotate_bone(_bones.get("neck_01", -1), Vector3.RIGHT, _hold_back * 0.5)
	var spread := absf(bank) * 1.6 + 0.5 * _brake
	if spread > 0.001:
		_turn_bone(_bones["upperarm_l"], Basis(Vector3.BACK, spread))
		_turn_bone(_bones["upperarm_r"], Basis(Vector3.BACK, -spread))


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
	## Peau retirée sous la jupe (hauteurs au repos ; l'ourlet est à 0,52 m).
	const SKIRT_LOW := 0.64
	const SKIRT_HIGH := 1.0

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
			var under := covered.duplicate()
			for i in verts.size():
				colors[i] = _skin_tint(verts[i])
				# Haut des cuisses et bassin : toujours sous la jupe, quelle que soit la foulée.
				if under.size() == verts.size() and absf(verts[i].x) < 0.35 and verts[i].y > SKIRT_LOW and verts[i].y < SKIRT_HIGH:
					under[i] = 1
			arrays[Mesh.ARRAY_COLOR] = colors
			tuck(arrays, under, true)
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

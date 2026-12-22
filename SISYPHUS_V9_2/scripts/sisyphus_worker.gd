extends RefCounted
## Sisyphe au chantier : marche libre, frappe à mains nues, pioche, pierre portée, charrette.
## Se branche sur le corps de sisyphus_rig.gd et le remplace tant qu'il est actif.
##
##   var worker = sisyphus.worker()
##   worker.stand(point_au_sol, cap)            à chaque image ; -Z du cap = devant lui
##   worker.act("fists", point_touche)          coup ; aussi "pick", "lift", "drop"
##   worker.hit.connect(func(kind, point): …)   à l'instant exact du contact
##   worker.stop()                              rend le corps à la montée
##
## Chaque canal de la pose suit sa propre partition [[temps, valeur], …] en partant de sa
## valeur du moment : deux coups qui se suivent s'enchaînent sans retour au repos.

signal hit(kind: String, point: Vector3)

const WorkTools = preload("res://scripts/work_tools.gd")
const Rig = preload("res://scripts/sisyphus_rig.gd")

## Temps entre l'appel et le contact, à vitesse 1 (s).
const HIT_TIME := {"fists": 0.2, "pick": 0.36, "lift": 0.36, "drop": 0.42}
## Au bout de ce temps, un nouveau geste peut partir (s) ; un appel plus tôt est gardé.
const READY_TIME := {"fists": 0.3, "pick": 0.5, "lift": 0.75, "drop": 0.75}
## Distance entre ses pieds et le point touché (m) : il avance ou recule pour l'avoir.
const STANCE := {"fists": 0.54, "pick": 1.05, "lift": 0.6, "drop": 0.6}
const MAX_SHIFT := 0.45
## Ramasser ou poser en marchant : il se penche à peine, sans s'arrêter (s).
const PASSING_HIT := 0.16
const PASSING_READY := 0.36
## Pierre portée contre le ventre, et brancards de la charrette (repère du corps, -Z devant).
const CARRY_AT := Vector3(0.0, 1.03, -0.33)
const SHAFT_AT := Vector3(0.27, 0.94, -0.3)
## Vitesse au-delà de laquelle il marche (m/s).
const WALKING := 0.25
const FINGERS := ["index", "middle", "ring", "pinky"]
## Pioche sur l'épaule droite : talon (m), angle (rad, 0 = manche dressé), roulis.
const REST := {
	"bend": 0.0, "twist": 0.0, "crouch": 0.0, "cock_l": 0.0, "cock_r": 0.0, "smash_l": 0.0, "smash_r": 0.0,
	"pick_x": 0.2, "pick_y": 1.12, "pick_z": -0.3, "pick_a": 0.82, "pick_roll": 0.0, "slide": 0.16, "grip": 0.0, "bite": 0.0,
	"stoop": 0.0, "hold": 0.0,
}

var rig: Rig
var active := false
## Accélère les gestes (améliorations) ; le contact arrive d'autant plus tôt.
var tempo := 1.0
var has_pickaxe := false:
	set(value):
		has_pickaxe = value
		_show_pickaxe()
## Pousse la charrette : mains sur les brancards, à SHAFT_AT de chaque côté.
var hauling := false
## Pierre tenue : le nœud suit ses mains ; null quand elles sont vides.
var stone: Node3D

var _pose := REST.duplicate()
var _tracks := {}
var _spot := Vector3.ZERO
var _yaw_wanted := 0.0
var _speed := 0.0
var _last := Vector3.ZERO
var _shift := Vector3.ZERO
var _kind := ""
var _clock := 0.0
var _hit_at := 0.0
var _ready_at := 0.0
var _landed := true
var _target := Vector3.ZERO
var _left_next := false
var _queued := {}
var _incoming: Node3D
var _cart := 0.0
var _pickaxe: MeshInstance3D
var _fingers := {}


func _init(owner: Rig) -> void:
	rig = owner


## Place ses pieds (point au sol, monde) et son cap. Le premier appel prend la main.
func stand(ground: Vector3, heading: float) -> void:
	_spot = ground
	_yaw_wanted = heading
	if not active:
		active = true
		_last = ground
		_speed = 0.0
		_shift = Vector3.ZERO
		rig.begin_work(heading)
		_show_pickaxe()


func stop() -> void:
	if not active:
		return
	active = false
	_kind = ""
	_queued = {}
	_tracks.clear()
	_pose = REST.duplicate()
	rig.ground_offset = 0.0
	stone = null
	_incoming = null
	_curl("l", 0.3)
	_curl("r", 0.3)
	_show_pickaxe()


func busy() -> bool:
	return _kind != ""


## Un coup est parti et n'a pas encore touché.
func striking() -> bool:
	return not _landed and (_kind == "fists" or _kind == "pick")


## Lance un geste sur un point du monde. Pendant un autre geste, le dernier appel attend
## son tour. « lift » prend en plus la pierre à soulever. Rend faux si le geste est impossible.
func act(kind: String, point: Vector3, node: Node3D = null) -> bool:
	if not active or not HIT_TIME.has(kind):
		return false
	var full := stone != null or _incoming != null
	if (kind == "drop") != full or hauling or (kind == "pick" and not has_pickaxe):
		return false
	if _kind != "" and _clock < _ready_at:
		_queued = {"kind": kind, "point": point, "node": node}
		return true
	_start(kind, point, node)
	return true


func _start(kind: String, point: Vector3, node: Node3D) -> void:
	_kind = kind
	_clock = 0.0
	_landed = false
	_target = point
	_hit_at = HIT_TIME[kind]
	_ready_at = READY_TIME[kind]
	if _speed > WALKING and (kind == "lift" or kind == "drop"):
		_pass_by(kind, node)
		return
	match kind:
		"fists":
			# Du tranchant du poing, un bras après l'autre.
			var side := "l" if _left_next else "r"
			var turn := -1.0 if _left_next else 1.0
			_left_next = not _left_next
			_run("cock_" + side, [[0.12, 1.0], [0.2, 0.0]])
			_run("smash_" + side, [[0.11, 0.0], [0.2, 1.0], [0.27, 1.0], [0.55, 0.0]])
			_run("twist", [[0.12, 0.42 * turn], [0.2, -0.3 * turn], [0.3, -0.25 * turn], [0.62, 0.0]])
			_run("bend", [[0.12, 0.08], [0.2, 0.6], [0.3, 0.52], [0.75, 0.0]])
			_run("crouch", [[0.12, 0.03], [0.2, 0.13], [0.3, 0.12], [0.75, 0.0]])
		"pick":
			_run("grip", [[0.12, 1.0], [0.62, 1.0], [0.85, 0.0]])
			_run("slide", [[0.16, 0.56], [0.36, 0.24], [0.62, 0.3], [0.85, REST.slide]])
			_run("pick_a", [[0.18, 0.75], [0.36, -1.62], [0.42, -1.62], [0.56, -1.0], [0.9, REST.pick_a]])
			_run("pick_x", [[0.18, 0.04], [0.56, 0.03], [0.9, REST.pick_x]])
			_run("pick_y", [[0.18, 1.5], [0.36, 1.05], [0.56, 1.02], [0.9, REST.pick_y]])
			_run("pick_z", [[0.18, -0.26], [0.36, -0.42], [0.56, -0.4], [0.9, REST.pick_z]])
			_run("pick_roll", [[0.18, -0.35], [0.34, 0.0], [0.9, 0.0]])
			_run("bite", [[0.25, 0.0], [0.36, 1.0], [0.43, 1.0], [0.58, 0.0]])
			_run("twist", [[0.18, 0.3], [0.36, -0.12], [0.45, -0.1], [0.8, 0.0]])
			_run("bend", [[0.18, -0.16], [0.36, 0.5], [0.45, 0.46], [0.9, 0.0]])
			_run("crouch", [[0.18, 0.0], [0.36, 0.14], [0.45, 0.13], [0.9, 0.0]])
		"lift":
			_incoming = node
			_run("hold", [[0.3, 1.0]])
			_run("stoop", [[0.34, 1.0], [0.42, 1.0], [0.85, 0.0]])
			_run("bend", [[0.34, 1.0], [0.42, 1.0], [0.85, -0.08]])
			_run("crouch", [[0.34, 0.5], [0.42, 0.5], [0.85, 0.02]])
		"drop":
			_run("stoop", [[0.4, 1.0], [0.48, 1.0], [0.85, 0.0]])
			_run("hold", [[0.48, 1.0], [0.75, 0.0]])
			_run("bend", [[0.4, 1.0], [0.48, 1.0], [0.9, 0.0]])
			_run("crouch", [[0.4, 0.5], [0.48, 0.5], [0.9, 0.0]])


## En marchant : la pierre vient à ses mains, ou les quitte pour le point visé.
func _pass_by(kind: String, node: Node3D) -> void:
	_hit_at = PASSING_HIT
	_ready_at = PASSING_READY
	_run("bend", [[PASSING_HIT, 0.6], [0.45, 0.0]])
	_run("crouch", [[PASSING_HIT, 0.16], [0.45, 0.0]])
	if kind == "lift":
		_incoming = node
		_run("hold", [[PASSING_HIT, 1.0]])
		_run("stoop", [[PASSING_HIT, 1.0], [0.42, 0.0]])
	else:
		_run("stoop", [[PASSING_HIT, 1.0], [0.42, 0.0]])
		_run("hold", [[PASSING_HIT, 1.0], [0.4, 0.0]])


func _run(channel: String, keys: Array) -> void:
	_tracks[channel] = {"t": 0.0, "from": float(_pose[channel]), "keys": keys}


func _advance(delta: float) -> void:
	for channel in _tracks.keys():
		var track: Dictionary = _tracks[channel]
		track.t += delta * tempo
		var from_t := 0.0
		var from_v: float = track.from
		var done := true
		for key in track.keys:
			if track.t < float(key[0]):
				from_v = lerpf(from_v, float(key[1]), smoothstep(from_t, float(key[0]), track.t))
				done = false
				break
			from_t = key[0]
			from_v = key[1]
		_pose[channel] = from_v
		if done:
			_tracks.erase(channel)
	if _kind == "":
		return
	_clock += delta * tempo
	if not _landed and _clock >= _hit_at:
		_landed = true
		if _kind == "lift":
			stone = _incoming
			_incoming = null
		elif _kind == "drop":
			_set_down()
		hit.emit(_kind, _target)
	if _kind != "" and _clock >= _ready_at:
		_kind = ""
		if not _queued.is_empty():
			var next := _queued
			_queued = {}
			act(next.kind, next.point, next.node)


## La pierre reste où elle a été posée ; l'appelant en fait ce qu'il veut.
func _set_down() -> void:
	if is_instance_valid(stone):
		stone.global_position = _target
	stone = null


## Appelé par sisyphus_rig.gd à la place de la pose ordinaire.
func perform(delta: float) -> void:
	_advance(delta)
	var step := _spot - _last
	step.y = 0.0
	_last = _spot
	_speed = lerpf(_speed, minf(step.length() / delta, 12.0), 1.0 - exp(-delta * 12.0))
	var walking := _speed > WALKING
	_cart = move_toward(_cart, 1.0 if hauling else 0.0, delta * 4.0)

	# Face au point travaillé, à la bonne distance.
	var shift := Vector3.ZERO
	var working := _kind != "" and not walking
	if working:
		var to := _target - _spot
		to.y = 0.0
		if to.length() > 0.05:
			_yaw_wanted = atan2(-to.x, -to.z)
			shift = (to.normalized() * (to.length() - float(STANCE[_kind]))).limit_length(MAX_SHIFT)
	elif not walking and _tracks.size() > 0:
		shift = _shift
	_shift = _shift.lerp(shift, 1.0 - exp(-delta * (24.0 if working else 5.0)))
	var yaw := rig.turn_toward(_yaw_wanted, delta, 16.0)

	_walk(walking)
	var facing := Basis(Vector3.UP, yaw)
	var spot := _spot + _shift
	# Hors du chemin, le sol n'est pas à la hauteur de la pente : l'écart suit ses pieds.
	rig.ground_offset = 0.0
	rig.ground_offset = _spot.y - rig._ground_at(_spot.z)
	var ground := rig._ground_at(spot.z)
	var crouch := float(_pose.crouch)
	rig._ground_y = ground
	spot.y = ground - crouch
	rig.body.global_transform = Transform3D((facing * Basis(Vector3.UP, PI)).scaled(Vector3.ONE * Rig.BODY_SCALE), spot)
	var frame := Transform3D(facing, Vector3(spot.x, ground, spot.z))

	rig._begin_pose()
	rig._update_fatigue(delta)
	var bend := float(_pose.bend) + 0.16 * _cart - 0.1 * float(_pose.hold) * (1.0 - float(_pose.stoop))
	var twist := float(_pose.twist)
	var breath := sin(rig._breath_phase) * 0.02
	for part in [["spine_01", 0.4], ["spine_02", 0.35], ["spine_03", 0.25]]:
		rig._turn_bone(rig._bones[part[0]], Basis(Vector3.UP, -twist * float(part[1])) * Basis(Vector3.RIGHT, bend * float(part[1]) - breath * 0.4))
	if working:
		rig._look_at(_target, bend, 0.0, 0.9)
	rig._plant_feet(crouch, delta, not walking)
	_place_tools(frame)
	_place_arms(frame)
	rig._finish_pose(delta)


func _walk(walking: bool) -> void:
	if not walking:
		rig._play("Idle", 0.2, 1.0)
	elif _speed > 4.6 and _cart < 0.5:
		rig._play("Sprint", 0.2, clampf(_speed / Rig.SPRINT_REF, 0.7, 1.9))
	elif _speed > 2.2 and _cart < 0.5:
		rig._play("Jog_Fwd", 0.2, clampf(_speed / Rig.JOG_REF, 0.6, 1.8))
	else:
		rig._play("Walk", 0.2, clampf(_speed / Rig.WALK_REF, 0.5, 2.0))


func _place_tools(frame: Transform3D) -> void:
	if is_instance_valid(_pickaxe):
		var in_hand := frame * _pickaxe_pose(frame)
		_pickaxe.global_transform = in_hand if hold_weight() <= 0.0 else in_hand.interpolate_with(_slung(), hold_weight())
	var held := stone if is_instance_valid(stone) else null
	if held != null:
		held.global_transform = Transform3D(frame.basis.scaled(held.global_basis.get_scale()), _stone_at(frame))


## Pioche dans le repère du corps ; au contact, sa pointe est sur le point visé.
func _pickaxe_pose(frame: Transform3D) -> Transform3D:
	var turn := Basis(Vector3.BACK, float(_pose.pick_roll)) * Basis(Vector3.RIGHT, float(_pose.pick_a))
	var free := Vector3(_pose.pick_x, _pose.pick_y, _pose.pick_z)
	var aimed := frame.affine_inverse() * _target - turn * WorkTools.PICK_TIP
	return Transform3D(turn, free.lerp(aimed, float(_pose.bite)))


## Les mains prises, la pioche passe dans son dos, le fer à plat contre l'épaule.
func _slung() -> Transform3D:
	var handle := Vector3(-0.35, 0.94, 0.0).normalized()
	var iron := Vector3(0.94, 0.35, 0.0).normalized()
	var chest := rig._turned("spine_03")
	return (rig.skeleton.global_transform * chest * Transform3D(Basis(handle.cross(-iron), handle, -iron), Vector3(0.14, -0.42, -0.19))).orthonormalized()


func _stone_at(frame: Transform3D) -> Vector3:
	return (frame * CARRY_AT).lerp(_target, float(_pose.stoop))


func _place_arms(frame: Transform3D) -> void:
	var skeleton := rig.skeleton
	var inverse := skeleton.global_transform.affine_inverse()
	var to_body := inverse * frame
	var chest := rig._turned("spine_03")
	var head := rig._turned("Head")
	for side in ["l", "r"]:
		var s := 1.0 if side == "l" else -1.0
		# [poids, poignet, coude, doigts, dos de la main], dans l'espace du squelette.
		var moves := []
		var cock := float(_pose["cock_" + side])
		if cock > 0.0:
			moves.append([cock, head * Vector3(s * 0.27, 0.2, -0.02), chest.basis * Vector3(s, 0.1, 0.35), chest.basis * Vector3(-s * 0.1, 0.8, -0.5), chest.basis * Vector3(s, 0.1, 0.1)])
		var smash := float(_pose["smash_" + side])
		if smash > 0.0:
			var fist := inverse * _target + Vector3(s * 0.04, 0.055, -0.08)
			moves.append([smash, fist, Vector3(s, 0.2, -0.2), Vector3(-s * 0.1, -0.1, 1.0), Vector3(s, 0.25, 0.1)])
		if hold_weight() > 0.0:
			var at := inverse * _stone_at(frame)
			# Pierre prise au passage, à côté ou derrière lui : ses mains restent devant.
			at.z = maxf(at.z, 0.2)
			at.x = clampf(at.x, -0.35, 0.35)
			moves.append([hold_weight(), at + Vector3(s * 0.2, -0.07, -0.02), Vector3(s, -0.7, -0.5), Vector3(-s * 0.45, -0.15, 1.0), Vector3(s, -0.55, 0.1)])
		if _cart > 0.0:
			var shaft := to_body * Vector3(-s * SHAFT_AT.x, SHAFT_AT.y, SHAFT_AT.z)
			moves.append([_cart, shaft + Vector3(0.0, 0.03, -0.09), Vector3(s * 0.6, -0.3, -1.0), Vector3(0.0, -0.1, 1.0), Vector3(s * 0.2, 1.0, 0.0)])
		var tight := maxf(maxf(cock, smash), _cart)
		var on_pick := (1.0 if side == "r" else float(_pose.grip)) if has_pickaxe and is_instance_valid(_pickaxe) and _pickaxe.visible else 0.0
		if on_pick > 0.0:
			var tool := inverse * _pickaxe.global_transform
			var shaft_dir := tool.basis.y.normalized()
			var palm := tool * Vector3(0.0, float(_pose.slide) if side == "r" else 0.07, 0.0)
			# Le manche traverse la paume, pouce vers le fer : doigts en travers du manche.
			var out := (Vector3(s, 0.0, 0.0) - shaft_dir * shaft_dir.x * s).normalized()
			var fingers := shaft_dir.cross(out).normalized() * -s
			on_pick *= 1.0 - hold_weight()
			moves.append([on_pick, palm + out * 0.03 - fingers * 0.085, Vector3(s, -0.8, -0.25), fingers, out])
			tight = maxf(tight, on_pick)
		_curl(side, lerpf(0.3, 1.0, tight) if hold_weight() < 0.5 else 0.35)
		if not moves.is_empty():
			rig.blend_arm(side, moves)


func hold_weight() -> float:
	return float(_pose.hold)


## Referme les doigts (0 : main ouverte, 1 : poing).
func _curl(side: String, amount: float) -> void:
	var skeleton := rig.skeleton
	if not _fingers.has(side):
		var s := 1.0 if side == "l" else -1.0
		var list := []
		for finger in FINGERS + ["thumb"]:
			for joint in 3:
				var bone := skeleton.find_bone("%s_0%d_%s" % [finger, joint + 1, side])
				if bone < 0:
					continue
				var parent := skeleton.get_bone_global_rest(skeleton.get_bone_parent(bone)).basis.orthonormalized()
				var rest := skeleton.get_bone_rest(bone).basis.orthonormalized()
				# Repos : bras en croix, paume vers le bas.
				var turn := Basis(Vector3.BACK, -s * [1.35, 1.6, 1.0][joint])
				if finger == "thumb":
					turn = Basis(Vector3.RIGHT, [0.5, 0.2, 0.2][joint]) * Basis(Vector3.UP, s * [0.1, 0.5, 0.7][joint])
				list.append([bone, rest.get_rotation_quaternion(), (parent.inverse() * turn * parent * rest).get_rotation_quaternion()])
		_fingers[side] = list
	for item in _fingers[side]:
		skeleton.set_bone_pose_rotation(item[0], (item[1] as Quaternion).slerp(item[2], amount))


func _show_pickaxe() -> void:
	if has_pickaxe and active and not is_instance_valid(_pickaxe):
		_pickaxe = WorkTools.pickaxe()
		_pickaxe.top_level = true
		rig.add_child(_pickaxe)
	if is_instance_valid(_pickaxe):
		_pickaxe.visible = has_pickaxe and active

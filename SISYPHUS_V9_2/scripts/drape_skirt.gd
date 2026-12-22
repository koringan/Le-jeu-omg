extends RefCounted
## Jupe vivante des vêtements taillés hors ligne (tools/couture) : 12 colonnes de deux
## segments portées par la taille. Chaque colonne tombe sous son poids, traîne un peu
## derrière le mouvement, reste hors des cuisses et des mollets et tient à ses voisines.
## Les os skirt_<colonne>_<0|1> sont ajoutés au squelette du kit à l'exécution.

const DAMPING := 0.9
const GRAVITY := 9.8
const SHAPE := 0.09
## Part de la jambe du même côté dans la forme de repos d'une colonne latérale.
const FOLLOW := 0.75
## [os du haut, os du bas, rayon en haut, rayon en bas]
const LIMBS := [["thigh_l", "calf_l", 0.135, 0.135], ["thigh_r", "calf_r", 0.135, 0.135], ["calf_l", "foot_l", 0.135, 0.08], ["calf_r", "foot_r", 0.135, 0.08]]
## Rayon de l'appui entre les deux cuisses.
const LAP := 0.13
## Au-delà de ce saut entre deux images (m), la jupe est reposée au lieu de traîner.
const TELEPORT := 0.8

var skeleton: Skeleton3D
var columns := 0
var wind := Vector3.ZERO
## Passes de contraintes par pas (3 pour Sisyphe, moins pour la procession).
var passes := 3
var _rest := PackedVector3Array()
var _bones := PackedInt32Array()
var _pelvis := -1
var _pelvis_rest_inv := Transform3D()
var _limbs := []
var _points := PackedVector3Array()
var _previous := PackedVector3Array()
var _last_xf := Transform3D()
var _center := Vector3.ZERO
var _ready := false


func setup(target: Skeleton3D, skin: Skin) -> void:
	skeleton = target
	_rest = skin.get_meta("skirt_rest", PackedVector3Array())
	columns = _rest.size() / 3
	_pelvis = skeleton.find_bone("pelvis")
	if columns == 0 or _pelvis < 0:
		columns = 0
		return
	_pelvis_rest_inv = skeleton.get_bone_global_rest(_pelvis).affine_inverse()
	for c in columns:
		_center += _rest[c * 3] / float(columns)
		for k in 2:
			var bone_name := "skirt_%d_%d" % [c, k]
			var bone := skeleton.find_bone(bone_name)
			if bone < 0:
				bone = skeleton.add_bone(bone_name)
				skeleton.set_bone_rest(bone, Transform3D(Basis(), _rest[c * 3 + k]))
				skeleton.reset_bone_pose(bone)
			_bones.append(bone)
	for limb in LIMBS:
		var a := skeleton.find_bone(limb[0])
		var b := skeleton.find_bone(limb[1])
		if a >= 0 and b >= 0:
			_limbs.append([a, b, limb[2], limb[3], skeleton.get_bone_global_rest(a).affine_inverse()])
	_points.resize(columns * 2)
	_previous.resize(columns * 2)


## Repose la jupe d'un coup (statues, premier affichage).
func settle(steps := 60) -> void:
	_ready = false
	for i in steps:
		step(1.0 / 60.0)


func step(delta: float) -> void:
	if columns == 0:
		return
	var xf := skeleton.global_transform if skeleton.is_inside_tree() else Transform3D()
	var scale := maxf(xf.basis.get_scale().x, 0.001)
	var inverse := xf.affine_inverse()
	var hips := skeleton.get_bone_global_pose(_pelvis) * _pelvis_rest_inv
	hips.basis = hips.basis.orthonormalized()
	var dt := clampf(delta, 0.001, 1.0 / 20.0)
	if not _ready or xf.origin.distance_to(_last_xf.origin) > TELEPORT:
		for c in columns:
			for k in 2:
				_points[c * 2 + k] = hips * _rest[c * 3 + k + 1]
				_previous[c * 2 + k] = _points[c * 2 + k]
		_ready = true
	else:
		# Points gardés dans l'espace du squelette : on retire le mouvement du corps,
		# l'étoffe garde donc son inertie.
		var carry := inverse * _last_xf
		for i in _points.size():
			_points[i] = carry * _points[i]
			_previous[i] = carry * _previous[i]
	_last_xf = xf
	var pull := inverse.basis * ((Vector3.DOWN * GRAVITY + wind) * dt * dt)
	var heads := PackedVector3Array()
	var tails := PackedVector3Array()
	var carried: Array[Transform3D] = []
	for limb in _limbs:
		var pose := skeleton.get_bone_global_pose(limb[0])
		carried.append(Transform3D(pose.basis.orthonormalized(), pose.origin) * (limb[4] as Transform3D))
		heads.append(skeleton.get_bone_global_pose(limb[0]).origin)
		tails.append(skeleton.get_bone_global_pose(limb[1]).origin)
	# Entre les deux cuisses, l'étoffe reste tendue de l'une à l'autre.
	var between := _limbs.size() == 4
	var lap_from := (heads[0] + heads[1]) * 0.5 if between else Vector3.ZERO
	var lap_to := (tails[0] + tails[1]) * 0.5 if between else Vector3.ZERO
	var keep := pow(DAMPING, dt * 60.0)
	var center := hips * _center
	for i in _points.size():
		var p := _points[i]
		var moved := ((p - _previous[i]) * keep).limit_length(0.06 / scale)
		_previous[i] = p
		var rest := _rest[(i / 2) * 3 + (i % 2) + 1]
		var shape := hips * rest
		if carried.size() == 4:
			var facing := (_rest[(i / 2) * 3] - _center).normalized()
			var sideways := facing.x
			# Le genou plié recule le mollet : seul le dos de l'étoffe le suit.
			var limb_index := (0 if sideways > 0.0 else 1) + (2 if i % 2 == 1 and facing.z < -0.2 else 0)
			shape = shape.lerp(carried[limb_index] * rest, FOLLOW * smoothstep(0.1, 0.55, absf(sideways)))
		_points[i] = p + moved + pull + (shape - p) * SHAPE
	for pass_index in passes:
		for c in columns:
			var origin := hips * _rest[c * 3]
			var length_a := _rest[c * 3].distance_to(_rest[c * 3 + 1])
			var length_b := _rest[c * 3 + 1].distance_to(_rest[c * 3 + 2])
			var i := c * 2
			var out := hips.basis * (_rest[c * 3] - _center).normalized()
			# Voisines : l'étoffe entraîne l'étoffe.
			var left := ((c + columns - 1) % columns) * 2
			var right := ((c + 1) % columns) * 2
			for k in 2:
				var span := (_points[left + k] + _points[right + k]) * 0.5
				var bulge := hips.basis * (_rest[c * 3 + k + 1] - (_rest[(left / 2) * 3 + k + 1] + _rest[(right / 2) * 3 + k + 1]) * 0.5)
				_points[i + k] = _points[i + k].lerp(span + bulge, 0.22)
			for l in _limbs.size():
				var limb: Array = _limbs[l]
				var push := _outside((origin + _points[i]) * 0.5, heads[l], tails[l], limb[2], limb[3], out)
				_points[i] += push * 1.6
				_points[i] += _outside(_points[i], heads[l], tails[l], limb[2], limb[3], out)
				push = _outside((_points[i] + _points[i + 1]) * 0.5, heads[l], tails[l], limb[2], limb[3], out)
				_points[i] += push * 0.5
				_points[i + 1] += push
				_points[i + 1] += _outside(_points[i + 1], heads[l], tails[l], limb[2], limb[3], out)
			if between:
				_points[i] += _outside(_points[i], lap_from, lap_to, LAP, LAP, out)
				_points[i + 1] += _outside(_points[i + 1], lap_from, lap_to, LAP, LAP, out)
			# Jamais de l'autre côté du corps.
			for k in 2:
				var side := (_points[i + k] - center).dot(out)
				if side < 0.03:
					_points[i + k] += out * (0.03 - side)
			_points[i] = origin + (_points[i] - origin).normalized() * length_a
			_points[i + 1] = _points[i] + (_points[i + 1] - _points[i]).normalized() * length_b
	for c in columns:
		var origin := hips * _rest[c * 3]
		_aim(_bones[c * 2], origin, hips.basis, _rest[c * 3 + 1] - _rest[c * 3], _points[c * 2] - origin)
		_aim(_bones[c * 2 + 1], _points[c * 2], hips.basis, _rest[c * 3 + 2] - _rest[c * 3 + 1], _points[c * 2 + 1] - _points[c * 2])


## Déplacement qui sort un point d'une cuisse ou d'un mollet (capsule effilée). La
## poussée suit l'extérieur de la colonne, à angle droit du membre : l'étoffe passe
## par-dessus la cuisse levée au lieu de glisser de part et d'autre en s'ouvrant.
func _outside(p: Vector3, a: Vector3, b: Vector3, ra: float, rb: float, out: Vector3) -> Vector3:
	var axis := b - a
	var length_sq := maxf(axis.length_squared(), 0.0001)
	var t := clampf((p - a).dot(axis) / length_sq, 0.0, 1.0)
	# Cuisse levée vers la colonne : l'étoffe repose dessus, on la pousse aussi vers le haut.
	var raised := 0.0 if rb < ra else smoothstep(0.3, 0.8, out.dot(axis) / sqrt(length_sq))
	var lift := out + Vector3.UP * 0.6 * raised
	var away := lift - axis * (lift.dot(axis) / length_sq)
	if away.length_squared() < 0.01:
		return Vector3.ZERO
	away = away.normalized()
	var d := p - (a + axis * t)
	var radius := lerpf(ra, rb, t)
	var along := d.dot(away)
	var across := (d - away * along).length_squared() * 0.7
	if across >= radius * radius:
		return Vector3.ZERO
	return away * clampf(sqrt(radius * radius - across) - along, 0.0, 0.2)


func _aim(bone: int, origin: Vector3, hips_basis: Basis, rest_dir: Vector3, dir: Vector3) -> void:
	var from := (hips_basis * rest_dir).normalized()
	var to := dir.normalized()
	var rotation := Quaternion(from, to) if from.dot(to) > -0.999 else Quaternion()
	skeleton.set_bone_pose_position(bone, origin)
	skeleton.set_bone_pose_rotation(bone, rotation * hips_basis.get_rotation_quaternion())

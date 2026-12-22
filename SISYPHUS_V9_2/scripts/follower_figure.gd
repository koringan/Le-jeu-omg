extends Node3D
## V15.94 : un Fidèle de la procession (DA « Une journée d'Hellade »).
##
## Avant : une robe en cylindre, une tête en sphère et une boule de feu (primitives
## nues, construites dans main.gd). Maintenant : le corps CC0 de Sisyphe (Quaternius
## « Universal Base Characters »), une femme sur deux, avec le chiton long d'une
## couleur de la procession, une coiffure du kit, et une torche de bois tenue droite
## dont la flamme est une carte animée (RuinsKit.flame). Le Fidèle marche quand la
## procession avance et reste debout sinon.
## main.gd ne fait que le placer : FollowerFigure.new(index) au lieu des primitives.

const SisyphusRig = preload("res://scripts/sisyphus_rig.gd")
const RuinsKit = preload("res://scripts/ruins_kit.gd")
const MALE := preload("res://assets/characters/ubc/Superhero_Male_FullBody.gltf")
const FEMALE := preload("res://assets/characters/ubc/Superhero_Female_FullBody.gltf")
const HAIRS := {
	"male": [preload("res://assets/characters/ubc/Hair_Buzzed.gltf"), preload("res://assets/characters/ubc/Hair_SimpleParted.gltf")],
	"female": [preload("res://assets/characters/ubc/Hair_Long.gltf"), preload("res://assets/characters/ubc/Hair_Buns.gltf")],
}
const BEARD := preload("res://assets/characters/ubc/Hair_Beard.gltf")
## Couleurs de la procession (les mêmes qu'avant, en laine teinte).
const ROBES := [Color("d9cfb8"), Color("b88a5a"), Color("8c4939"), Color("c9b27c"), Color("7a6a55")]
const HAIR_TONES := [Color("3b2a1f"), Color("5a3f2a"), Color("2a1f18"), Color("6b5038")]
## main.gd pose la racine 0,42 m sous la surface du chemin (ancien gabarit).
const FOOT_OFFSET := 0.42
const ANIMS := ["Walk", "Idle"]
const WALK_SPEED := 1.4

var index := 0
var female := false
var skeleton: Skeleton3D
var player: AnimationPlayer
var torch: Node3D
var _hand := -1
var _last := Vector3.ZERO
var _speed := 0.0
var _animated := true

static var _libraries := {}
## Chiton par corps (géométrie, plis en couleurs de sommet), teint par matériau.
static var _chitons := {}
static var _robe_materials := {}


## animated = false (V15.96) : corps vêtu sans animation, pour les statues des gardiens.
func _init(i: int = 0, animated: bool = true) -> void:
	index = i
	_animated = animated
	name = "Fidele%d" % i
	# Une femme sur deux, et des deux côtés du chemin (main.gd range les Fidèles par paires).
	female = (i + i / 2) % 2 == 1
	_build()


func _build() -> void:
	var body := (FEMALE if female else MALE).instantiate() as Node3D
	body.name = "Body"
	add_child(body)
	var height := 0.95 + 0.03 * float((index * 7) % 3)
	body.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3.ONE * height), Vector3(0.0, FOOT_OFFSET, 0.0))
	skeleton = body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var kind := "female" if female else "male"
	if _animated:
		player = AnimationPlayer.new()
		player.name = "AnimationPlayer"
		body.add_child(player)
		player.root_node = NodePath("..")
		if not _libraries.has(kind):
			_libraries[kind] = SisyphusRig.retarget_for(skeleton, ANIMS)
		player.add_animation_library("", _libraries[kind])
		for anim_name in ANIMS:
			if player.has_animation(anim_name):
				player.get_animation(anim_name).loop_mode = Animation.LOOP_LINEAR
		player.play("Idle")
		# Pas tous au même pas.
		player.seek(fmod(float(index) * 0.37, 1.0), true)
	_dress()
	_add_hair(kind)
	_add_torch()


## Chiton long : coque sur le buste, jupe jusqu'au mollet, d'une couleur de la procession.
func _dress() -> void:
	var body_node: MeshInstance3D = null
	for child in skeleton.get_children():
		if child is MeshInstance3D:
			var mesh_node := child as MeshInstance3D
			if body_node == null or mesh_node.mesh.get_faces().size() > body_node.mesh.get_faces().size():
				body_node = mesh_node
	if body_node == null:
		return
	body_node.name = "BodyMesh"
	var key := "female" if female else "male"
	if not _chitons.has(key):
		var binds := {}
		var skin := body_node.skin
		for i in skin.get_bind_count():
			var bind_name := String(skin.get_bind_name(i))
			if bind_name.is_empty():
				bind_name = skeleton.get_bone_name(skin.get_bind_bone(i))
			binds[bind_name] = i
		var all := []
		for s in body_node.mesh.get_surface_count():
			all.append(body_node.mesh.surface_get_arrays(s))
		var waist := _rest_y("pelvis", 1.0) + 0.06
		var neck := _rest_y("neck_01", waist + 0.5) - 0.03
		var arm := absf(_rest_x("upperarm_l", 0.2)) + 0.07
		var top := SisyphusRig.SisyphusDress._shell(all, 0.01,
			func(v: Vector3, _n: Vector3) -> bool: return _in_chiton(v, waist, neck, arm),
			func(v: Vector3, _n: Vector3) -> Color: return _wool(v))
		var skirt := _skirt(all, binds, waist)
		_chitons[key] = [top, skirt]
	var robe_index := index % ROBES.size()
	if not _robe_materials.has(robe_index):
		var cloth := StandardMaterial3D.new()
		cloth.albedo_color = ROBES[robe_index]
		cloth.vertex_color_use_as_albedo = true
		cloth.vertex_color_is_srgb = true
		cloth.roughness = 0.93
		cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
		_robe_materials[robe_index] = cloth
	var parts: Array = _chitons[key]
	for k in 2:
		var mesh: ArrayMesh = parts[k]
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		var node := MeshInstance3D.new()
		node.name = "Chiton" if k == 0 else "ChitonSkirt"
		node.mesh = mesh
		node.material_override = _robe_materials[robe_index]
		skeleton.add_child(node)
		node.skin = body_node.skin
		node.skeleton = NodePath("..")


## Repères du corps au repos (squelette du kit, pose en T).
func _rest_y(bone: String, fallback: float) -> float:
	var i := skeleton.find_bone(bone)
	return skeleton.get_bone_global_rest(i).origin.y if i >= 0 else fallback


func _rest_x(bone: String, fallback: float) -> float:
	var i := skeleton.find_bone(bone)
	return skeleton.get_bone_global_rest(i).origin.x if i >= 0 else fallback


## Buste vêtu : de la taille à la base du cou, manches courtes.
static func _in_chiton(v: Vector3, waist: float, neck: float, arm: float) -> bool:
	if v.y < waist - 0.06 or v.y > neck:
		return false
	var ax := absf(v.x)
	if ax > arm:
		return false
	# Encolure.
	if v.y > neck - 0.05 and ax < 0.09:
		return false
	return true


## Plis en gris (multipliés par la teinte de la robe).
static func _wool(v: Vector3) -> Color:
	var angle := atan2(v.x, v.z)
	var fold := 0.5 + 0.5 * sin(angle * 8.0 + v.y * 2.5)
	return Color.WHITE.lerp(Color(0.7, 0.7, 0.7), fold * 0.5)


## Jupe tubulaire de la taille au mollet : bassin en haut, cuisses puis mollets en bas.
func _skirt(all: Array, binds: Dictionary, waist: float) -> ArrayMesh:
	var hips: int = binds.get("pelvis", 0)
	var thigh_l: int = binds.get("thigh_l", hips)
	var thigh_r: int = binds.get("thigh_r", hips)
	var calf_l: int = binds.get("calf_l", thigh_l)
	var calf_r: int = binds.get("calf_r", thigh_r)
	var rings := 9
	var sides := 28
	var y_top := waist
	var y_bottom := waist * 0.3
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var indices := PackedInt32Array()
	var widest := {"rx": 0.0, "rz": 0.0, "cz": 0.0}
	for k in rings:
		var t := float(k) / float(rings - 1)
		var y := lerpf(y_top, y_bottom, t)
		var ext: Dictionary = SisyphusRig.SisyphusDress._extent_at(all, minf(y, waist * 0.72) if t > 0.5 else y)
		# Le tissu tombe droit sous les hanches : jamais plus étroit qu'au-dessus.
		widest.rx = maxf(float(widest.rx), float(ext.rx))
		widest.rz = maxf(float(widest.rz), float(ext.rz))
		if k == 0:
			widest.cz = ext.cz
		var margin := lerpf(0.02, 0.07, t)
		var rx: float = float(widest.rx) + margin
		var rz: float = float(widest.rz) + margin * 0.8
		for s in sides + 1:
			var a := TAU * float(s) / float(sides)
			var pleat := 1.0 + sin(a * 10.0) * 0.04 * t
			var x := sin(a) * rx * pleat
			var z: float = float(widest.cz) + cos(a) * rz * pleat
			verts.append(Vector3(x, y, z))
			normals.append(Vector3(sin(a) / rx, 0.0, cos(a) / rz).normalized())
			var shade := 0.5 + 0.5 * sin(a * 10.0)
			# Plis en gris, poussière vers l'ourlet.
			colors.append(Color.WHITE.lerp(Color(0.7, 0.7, 0.7), shade * (0.25 + 0.4 * t)).lerp(Color(0.78, 0.7, 0.6), 0.3 * t * t))
			var side := clampf(x / maxf(rx, 0.01) * 1.6, -1.0, 1.0)
			var w_hips := 1.0 - smoothstep(0.0, 0.45, t)
			var w_calf := smoothstep(0.5, 1.0, t)
			var w_thigh := 1.0 - w_hips - w_calf
			var l := 0.5 + 0.5 * side
			bones.append_array(PackedInt32Array([hips, thigh_l if l >= 0.5 else thigh_r, calf_l if l >= 0.5 else calf_r, thigh_r if l >= 0.5 else thigh_l]))
			var main_side := maxf(l, 1.0 - l)
			weights.append_array(PackedFloat32Array([w_hips, w_thigh * main_side, w_calf, w_thigh * (1.0 - main_side)]))
	for k in rings - 1:
		for s in sides:
			var a := k * (sides + 1) + s
			var b := a + sides + 1
			indices.append_array(PackedInt32Array([a, a + 1, b, a + 1, b + 1, b]))
	return SisyphusRig.SisyphusDress._array_mesh(verts, normals, colors, bones, weights, indices)


func _add_hair(kind: String) -> void:
	var tone: Color = HAIR_TONES[(index * 3) % HAIR_TONES.size()]
	var hair := StandardMaterial3D.new()
	hair.albedo_color = tone
	hair.roughness = 0.8
	hair.cull_mode = BaseMaterial3D.CULL_DISABLED
	var scenes: Array = [HAIRS[kind][(index / 2) % 2]]
	if kind == "male" and index % 4 == 0:
		scenes.append(BEARD)
	for scene_res in scenes:
		var scene: Node = (scene_res as PackedScene).instantiate()
		var found := scene.find_children("*", "MeshInstance3D", true, false)
		if found.is_empty():
			scene.free()
			continue
		var mesh_node := found[0] as MeshInstance3D
		mesh_node.get_parent().remove_child(mesh_node)
		scene.free()
		mesh_node.name = "Hair" if scene_res != BEARD else "Beard"
		skeleton.add_child(mesh_node)
		mesh_node.skeleton = NodePath("..")
		if hair.albedo_texture == null and mesh_node.get_active_material(0) is StandardMaterial3D:
			hair.albedo_texture = (mesh_node.get_active_material(0) as StandardMaterial3D).albedo_texture
		mesh_node.material_override = hair
	var brows := skeleton.find_child("Eyebrows", false, false) as MeshInstance3D
	if brows:
		brows.material_override = hair


## Torche de bois tenue droite dans la main droite, flamme en carte animée.
func _add_torch() -> void:
	_hand = skeleton.find_bone("hand_r")
	torch = Node3D.new()
	torch.name = "Torch"
	add_child(torch)
	var stick := MeshInstance3D.new()
	stick.name = "Stick"
	stick.mesh = RuinsKit.drum(0.62, 0.022, 0.03, false)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("4a3322")
	wood.roughness = 0.9
	stick.material_override = wood
	stick.position = Vector3(0.0, 0.12, 0.0)
	torch.add_child(stick)
	var flame := RuinsKit.flame(0.2, 0.34, float(index) * 0.61, 1.6)
	flame.position = Vector3(0.0, 0.43, 0.0)
	torch.add_child(flame)


func _process(delta: float) -> void:
	if player == null:
		return
	# Marche quand la procession avance (main.gd la fait glisser derrière Sisyphe).
	var moved := (global_position - _last).length() / maxf(delta, 0.0001)
	_last = global_position
	_speed = lerpf(_speed, moved, clampf(delta * 4.0, 0.0, 1.0))
	var walking := _speed > 0.25
	var wanted := "Walk" if walking else "Idle"
	if player.current_animation != wanted and player.has_animation(wanted):
		player.play(wanted, 0.35)
	player.speed_scale = clampf(_speed / WALK_SPEED, 0.6, 1.6) if walking else 1.0
	if _hand >= 0 and is_instance_valid(torch):
		var hand := skeleton.global_transform * skeleton.get_bone_global_pose(_hand)
		torch.global_transform = Transform3D(Basis(), hand.origin)

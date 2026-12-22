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
const DrapeSkirt = preload("res://scripts/drape_skirt.gd")
## V16.04 : chitons, cordelières et sandales taillés hors ligne sur chaque corps (tools/couture).
const WARDROBE := {
	"male": {
		"skin": preload("res://assets/characters/vetements/fidele_m_skin.res"),
		"Chiton": preload("res://assets/characters/vetements/fidele_m_chiton.res"),
		"ChitonBelt": preload("res://assets/characters/vetements/fidele_m_chiton_belt.res"),
		"Sandals": preload("res://assets/characters/vetements/fidele_m_leather.res"),
	},
	"female": {
		"skin": preload("res://assets/characters/vetements/fidele_f_skin.res"),
		"Chiton": preload("res://assets/characters/vetements/fidele_f_chiton.res"),
		"ChitonBelt": preload("res://assets/characters/vetements/fidele_f_chiton_belt.res"),
		"Sandals": preload("res://assets/characters/vetements/fidele_f_leather.res"),
	},
}
## Dix têtes modelées (tools/couture/visages.gd) sur deux corps communs.
const Looks = preload("res://scripts/follower_looks.gd")
const BODIES := {
	"male": preload("res://assets/characters/visages/corps_m.res"),
	"female": preload("res://assets/characters/visages/corps_f.res"),
}
const FACES := [
	preload("res://assets/characters/visages/fidele_0.res"),
	preload("res://assets/characters/visages/fidele_1.res"),
	preload("res://assets/characters/visages/fidele_2.res"),
	preload("res://assets/characters/visages/fidele_3.res"),
	preload("res://assets/characters/visages/fidele_4.res"),
	preload("res://assets/characters/visages/fidele_5.res"),
	preload("res://assets/characters/visages/fidele_6.res"),
	preload("res://assets/characters/visages/fidele_7.res"),
	preload("res://assets/characters/visages/fidele_8.res"),
	preload("res://assets/characters/visages/fidele_9.res"),
]
const HAIR_TEXTURES := {
	"male": preload("res://assets/characters/ubc/T_Hair_1_BaseColor.png"),
	"female": preload("res://assets/characters/ubc/T_Hair_2_BaseColor.png"),
}
const RuinsKit = preload("res://scripts/ruins_kit.gd")
const MALE := preload("res://assets/characters/ubc/Superhero_Male_FullBody.gltf")
const FEMALE := preload("res://assets/characters/ubc/Superhero_Female_FullBody.gltf")
## Couleurs de la procession (les mêmes qu'avant, en laine teinte).
const ROBES := [Color("d9cfb8"), Color("b88a5a"), Color("8c4939"), Color("c9b27c"), Color("7a6a55")]
## Galon tissé à l'ourlet, d'une teinte qui répond à celle de la robe.
const BANDS := [Color("7d3a2c"), Color("4a2f22"), Color("d2b070"), Color("6d3b2b"), Color("c9b58a")]
## main.gd pose la racine 0,42 m sous la surface du chemin (ancien gabarit).
const FOOT_OFFSET := 0.42
const ANIMS := ["Walk", "Idle"]
const WALK_SPEED := 1.4
## Le rocher de 2,6 m passe au milieu du chemin : bords laissés libres (x du monde).
const CLEAR_LEFT := -2.1
const CLEAR_RIGHT := 2.15

var index := 0
var female := false
## Traits, couleurs et coiffe de cette personne (follower_looks.gd).
var look := {}
var skeleton: Skeleton3D
var player: AnimationPlayer
var torch: Node3D
var _hand := -1
var _last := Vector3.ZERO
var _speed := 0.0
var _animated := true

## Pas de côté quand le rocher dévale (m, dans le repère du Fidèle) et angle vers lui.
var _aside := 0.0
var _gaze := 0.0

var skirt: DrapeSkirt
var _skirt_delta := 0.0

static var _libraries := {}
static var _belt_material: ShaderMaterial
static var _robe_materials := {}


## animated = false (V15.96) : corps vêtu sans animation, pour les statues des gardiens.
func _init(i: int = 0, animated: bool = true) -> void:
	index = i
	_animated = animated
	name = "Fidele%d" % i
	# Une femme sur deux, et des deux côtés du chemin (main.gd range les Fidèles par paires).
	female = (i + i / 2) % 2 == 1
	look = Looks.LOOKS[Looks.look_index(i)]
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
	_add_torch()


## Chiton long d'une couleur de la procession, cordelière et sandales.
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
	var wardrobe: Dictionary = WARDROBE["female" if female else "male"]
	var garment: Skin = wardrobe.skin
	var imported := body_node.mesh.surface_get_material(0)
	body_node.mesh = BODIES["female" if female else "male"]
	_add_face(body_node, imported)
	var robe_index := index % ROBES.size()
	if not _robe_materials.has(robe_index):
		_robe_materials[robe_index] = _robe_material(ROBES[robe_index], BANDS[robe_index])
	if _belt_material == null:
		_belt_material = SisyphusRig.SisyphusDress.leather_material(Color("8a6a45"))
	for part_name in ["Chiton", "ChitonBelt", "Sandals"]:
		var node := MeshInstance3D.new()
		node.name = part_name
		node.mesh = wardrobe[part_name]
		node.material_override = _robe_materials[robe_index] if part_name == "Chiton" else _belt_material
		skeleton.add_child(node)
		node.skin = garment
		node.skeleton = NodePath("..")
	skirt = DrapeSkirt.new()
	skirt.setup(skeleton, garment)
	skirt.passes = 1


static func _robe_material(color: Color, band: Color) -> ShaderMaterial:
	var cloth := ShaderMaterial.new()
	cloth.shader = SisyphusRig.CLOTH_SHADER
	cloth.set_shader_parameter("tint", color)
	cloth.set_shader_parameter("shade", color.darkened(0.55))
	cloth.set_shader_parameter("band", band)
	cloth.set_shader_parameter("dust_amount", 0.4)
	return cloth


## Tête de cette personne : peau, sourcils, yeux, cheveux, barbe et coiffe.
func _add_face(body_node: MeshInstance3D, imported: Material) -> void:
	var kit_eyes := skeleton.find_child("Eyes", false, false) as MeshInstance3D
	var eyes: Material = kit_eyes.get_active_material(0) if kit_eyes else null
	for part_name in ["Eyes", "Eyebrows"]:
		var part := skeleton.find_child(part_name, false, false)
		if part:
			skeleton.remove_child(part)
			part.free()
	var skin_material := imported.duplicate() as StandardMaterial3D
	skin_material.albedo_color = look.skin
	skin_material.roughness = minf(1.0, skin_material.roughness * float(look.rough))
	skin_material.normal_scale = lerpf(0.8, 1.7, float(look.age))
	body_node.material_override = skin_material
	var hair := StandardMaterial3D.new()
	hair.albedo_color = look.tone
	hair.albedo_texture = HAIR_TEXTURES["female" if female else "male"]
	hair.roughness = 0.8
	hair.cull_mode = BaseMaterial3D.CULL_DISABLED
	var face := MeshInstance3D.new()
	face.name = "Face"
	face.mesh = FACES[Looks.look_index(index)]
	skeleton.add_child(face)
	face.skin = body_node.skin
	face.skeleton = NodePath("..")
	for s in face.mesh.get_surface_count():
		match (face.mesh as ArrayMesh).surface_get_name(s):
			"skin":
				face.set_surface_override_material(s, skin_material)
			"eyes":
				face.set_surface_override_material(s, eyes)
			"gear":
				var cloth := _robe_material(look.gear, look.gear)
				cloth.set_shader_parameter("band_amount", 0.0)
				cloth.set_shader_parameter("thread", 150.0 if look.headgear == "petasos" else 420.0)
				face.set_surface_override_material(s, cloth)
			_:
				face.set_surface_override_material(s, hair)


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


## Pendant la chute, le Fidèle s'écarte du passage et suit le rocher des yeux.
## Rend la vitesse du pas de côté (m/s).
func _make_way(delta: float) -> float:
	var host := get_parent()
	var falling: bool = host != null and "ascent_phase" in host and host.ascent_phase == "fall"
	if not falling and is_zero_approx(_aside) and is_zero_approx(_gaze):
		return 0.0
	var aside := 0.0
	var gaze := 0.0
	if falling:
		var x := global_position.x
		aside = minf(0.0, CLEAR_LEFT - x) if x < -1.2 else maxf(0.0, CLEAR_RIGHT - x)
		var rock := host.get("boulder") as Node3D
		if rock != null:
			var to_rock := rock.global_position - global_position
			gaze = atan2(-(to_rock.x - _aside), -to_rock.z)
	var before := _aside
	_aside = move_toward(_aside, aside, delta * 2.6)
	_gaze = lerp_angle(_gaze, gaze, 1.0 - exp(-delta * 5.0))
	if not falling and absf(_gaze) < 0.01:
		_gaze = 0.0
	var body := get_node("Body") as Node3D
	body.position.x = _aside
	body.basis = Basis(Vector3.UP, PI + _gaze).scaled(Vector3.ONE * body.basis.get_scale().x)
	return absf(_aside - before) / maxf(delta, 0.0001)


func _process(delta: float) -> void:
	if player == null:
		return
	# Marche quand la procession avance (main.gd la fait glisser derrière Sisyphe).
	var moved := (global_position - _last).length() / maxf(delta, 0.0001)
	_last = global_position
	moved += _make_way(delta)
	_speed = lerpf(_speed, moved, clampf(delta * 4.0, 0.0, 1.0))
	var walking := _speed > 0.25
	var wanted := "Walk" if walking else "Idle"
	if player.current_animation != wanted and player.has_animation(wanted):
		player.play(wanted, 0.35)
	player.speed_scale = clampf(_speed / WALK_SPEED, 0.6, 1.6) if walking else 1.0
	if _hand >= 0 and is_instance_valid(torch):
		var hand := skeleton.global_transform * skeleton.get_bone_global_pose(_hand)
		torch.global_transform = Transform3D(Basis(), hand.origin)
	# Dix Fidèles au plus : chacun ne refait sa jupe qu'une image sur trois, à tour de rôle.
	_skirt_delta += delta
	if (Engine.get_process_frames() + index) % 3 == 0:
		skirt.step(_skirt_delta)
		_skirt_delta = 0.0

extends RefCounted
## Statues des quatre gardiens (DA « Une journée d'Hellade »), refaites en V16.26.
##
## - Atlas, bronze patiné, un genou à terre, porte la sphère céleste aux constellations d'or ;
## - Cerbère, molosse assis en basalte, trois gueules ouvertes, crinière et queue de serpent ;
## - la Sentinelle d'Athéna, Minerve antique en marbre, lance et bouclier de bronze ;
## - le Gardien du Tartare, reine voilée et enchaînée en pierre noire, entre deux lampes à flamme bleue.
## Les modèles et leurs textures sont façonnés hors ligne par tools/gardiens (sources dans assets/CREDITS.md).
## Chaque partie est un enfant direct de la statue (set_guardian_defeated les grise une à une)
## avec son propre matériau StandardMaterial3D ; maillages et textures sont partagés.

const RuinsKit = preload("res://scripts/ruins_kit.gd")
const DIR := "res://assets/guardians/"

## Dessus du socle, par rapport à la racine (elle-même 0,65 m au-dessus du sol).
const BASE_TOP := 0.2
## file = modèle ; name = inscription du socle ; scale et shift = mise en place sur le socle.
const SPECS := {
	"Atlas": {"file": "atlas", "name": "Nom_Atlas", "scale": 1.75, "shift": Vector3(0.0, -0.26, 0.0)},
	"Cerberus": {"file": "cerbere", "name": "Nom_Cerbere", "scale": 1.42, "shift": Vector3(0.0, 0.0, -0.05)},
	"AthenaSentinel": {"file": "athena", "name": "Nom_Athena", "scale": 2.05, "shift": Vector3(0.0, 0.0, -0.1)},
	"TartarusWarden": {"file": "tartare", "name": "Nom_Tartare", "scale": 1.62, "shift": Vector3(0.0, 0.03, 0.0)},
}
const GILT := Color("e0b05c")
## Lampes du Tartare : deux angles avant du socle.
const LAMP_SPOTS := [Vector3(-0.98, 0.0, 1.0), Vector3(0.98, 0.0, 1.0)]
const LAMP_SCALE := 1.15

## fichier → { nom du nœud : [Mesh, Transform3D] }
static var _meshes := {}


## Construit la statue `id` sous `statue` (déjà dans l'arbre) ; `side` = côté du chemin (-1 ou 1).
## Renvoie les parties animées (dictionnaires de guardian_animated_parts, sans la clé "guardian").
static func build(id: String, statue: Node3D, side: float, sigil: Color) -> Array:
	var animated := []
	var spec: Dictionary = SPECS[id]
	var top := Transform3D(Basis(), Vector3(0.0, BASE_TOP, 0.0))
	# Le socle est aligné sur le chemin ; la statue se tourne un peu vers ceux qui montent.
	var figure := top * Transform3D(Basis(Vector3.UP, deg_to_rad(30.0 * side)).scaled(Vector3.ONE * float(spec.scale)), Vector3.ZERO)
	figure = figure.translated_local((spec.shift as Vector3) / float(spec.scale))
	var base := _load_meshes("socle")
	_part(statue, "Plinth", base["Socle"], top, _stone("socle"))
	var frieze := _gilt()
	frieze.emission = sigil
	frieze.emission_energy_multiplier = 0.35
	_part(statue, "SigilFrieze", base["Frise"], top, frieze, false)
	_part(statue, "Inscription", base[spec.name], top, _gilt(), false)
	var parts := _load_meshes(str(spec.file))
	match id:
		"Atlas":
			_part(statue, "Statue_Body", parts["Atlas"], figure, _stone("atlas"))
			var sky := _stone("atlas_globe")
			sky.emission_enabled = true
			sky.emission = Color.BLACK
			sky.emission_texture = _texture("atlas_globe_or")
			sky.emission_energy_multiplier = 0.45
			_part(statue, "Statue_Globe", parts["Globe"], figure, sky)
		"AthenaSentinel":
			_part(statue, "Statue_Body", parts["Athena"], figure, _stone("athena"))
			_part(statue, "Statue_Arms", parts["Armes"], figure, _stone("armes"))
		"Cerberus":
			_part(statue, "Statue_Body", parts["Cerbere"], figure, _stone("cerbere"))
			for k in 3:
				var ember := StandardMaterial3D.new()
				ember.albedo_color = sigil.darkened(0.3)
				ember.roughness = 0.3
				ember.emission_enabled = true
				ember.emission = sigil
				ember.emission_energy_multiplier = 2.2
				var eyes := _part(statue, "Statue_Eyes_%d" % k, parts["Yeux_%d" % k], figure, ember, false)
				animated.append({"node": eyes, "kind": "pulse", "base_scale": eyes.scale, "phase": float(k) * 0.9})
		"TartarusWarden":
			_part(statue, "Statue_Body", parts["Tartare"], figure, _stone("tartare"))
			for k in LAMP_SPOTS.size():
				var spot := top * Transform3D(Basis().scaled(Vector3.ONE * LAMP_SCALE), LAMP_SPOTS[k])
				_part(statue, "Statue_Lamp_%d" % k, parts["Lampe"], spot, _stone("lampe", false))
				var flame := RuinsKit.flame(0.30, 0.55, 1.4 + float(k) * 2.3, 1.8)
				flame.name = "Statue_Flame_%d" % k
				var flame_material := flame.material_override as ShaderMaterial
				flame_material.set_shader_parameter("core_color", Color("a8c2ff"))
				flame_material.set_shader_parameter("edge_color", Color("2f48d0"))
				flame.position = spot * Vector3(0.0, 0.33, 0.0)
				statue.add_child(flame)
				animated.append({"node": flame, "kind": "pulse", "base_scale": flame.scale, "phase": 1.4 + float(k)})
	return animated


static func _part(statue: Node3D, part_name: String, source: Array, xf: Transform3D, material: Material, shadow := true) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = part_name
	node.mesh = source[0]
	node.transform = xf * (source[1] as Transform3D)
	node.material_override = material
	if not shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	statue.add_child(node)
	return node


## Matière cuite : couleur, normales, et ombre / rugosité / métal dans une seule image.
static func _stone(file: String, with_normal := true, metal := 0.6) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_texture = _texture(file + "_couleur")
	if with_normal:
		material.normal_enabled = true
		material.normal_texture = _texture(file + "_normale")
	var orm := _texture(file + "_orm")
	material.ao_enabled = true
	material.ao_texture = orm
	material.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	material.ao_light_affect = 0.25
	material.roughness_texture = orm
	material.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	# Bronze moins métallique que nature : la scène a peu de reflets, il virerait au noir.
	material.metallic = metal
	material.metallic_texture = orm
	material.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	return material


static func _gilt() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = GILT
	material.metallic = 0.45
	material.roughness = 0.42
	material.emission_enabled = true
	material.emission = GILT
	material.emission_energy_multiplier = 0.12
	return material


static func _texture(file: String) -> Texture2D:
	return load(DIR + file + ".jpg")


static func _load_meshes(file: String) -> Dictionary:
	if _meshes.has(file):
		return _meshes[file]
	var out := {}
	var scene: Node = (load(DIR + file + ".glb") as PackedScene).instantiate()
	for child in scene.find_children("*", "MeshInstance3D", true, false):
		var node := child as MeshInstance3D
		out[String(node.name)] = [node.mesh, node.transform]
	scene.free()
	_meshes[file] = out
	return out

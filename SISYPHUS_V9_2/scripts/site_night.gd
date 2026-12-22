extends Node3D

# La nuit au col (prototype « chantier libre »). Sisyphe s'y promène où il veut, souvent
# juste après la chute, donc à minuit : la lumière le suit, au lieu de suivre le rocher.
# - un rai de lune large et doux autour de Sisyphe, sans ombre ;
# - deux torches au chantier des Fidèles : on voit de loin où porter les pierres
#   (night_lamps.gd leur donne une vraie lumière) ;
# - un liseré froid sur les blocs à casser, un halo d'or sur les pierres à ramasser.
# Lit pass_site.gd sans rien y changer ; de jour, tout est éteint.

const RuinsKit = preload("res://scripts/ruins_kit.gd")
const HALO_SHADER := preload("res://shaders/night_halo.gdshader")

const MOON_ENERGY := 4.5
const TORCH_HEIGHT := 1.8 # sommet des poteaux du chantier
const STONE_HALO := 1.1
const BLOCK_HALO := 2.6

var site: Node
var moon: SpotLight3D
var _stone_halo: ShaderMaterial
var _block_halo: ShaderMaterial

func _init() -> void:
	name = "SiteNight"
	moon = SpotLight3D.new()
	moon.name = "MoonOnWalker"
	moon.light_color = Color("c9d4ff")
	moon.light_specular = 0.2
	moon.spot_range = 30.0
	moon.spot_angle = 36.0
	moon.spot_angle_attenuation = 1.8
	moon.spot_attenuation = 0.5
	moon.shadow_enabled = false
	moon.visible = false
	add_child(moon)
	_stone_halo = _halo(Color("f1b95a"), 1.0)
	_block_halo = _halo(Color("9fb4f0"), 2.6)

func _halo(color: Color, pull: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = HALO_SHADER
	material.set_shader_parameter("halo_color", color)
	material.set_shader_parameter("strength", 0.0)
	material.set_shader_parameter("pull", pull)
	return material

# `night` : 0 le jour, 1 en pleine nuit.
func update(pass_site: Node, night: float) -> void:
	site = pass_site
	var working: bool = is_instance_valid(site) and bool(site.active)
	moon.visible = working and night > 0.01
	if not working:
		return
	_dress_depot()
	_stone_halo.set_shader_parameter("strength", 0.6 * night)
	_block_halo.set_shader_parameter("strength", 0.16 * night)
	if not moon.visible:
		return
	moon.light_energy = MOON_ENERGY * night
	var at: Vector3 = site.walker
	moon.look_at_from_position(at + Vector3(2.0, 14.0, 6.0), at, Vector3.FORWARD)
	for block in site.blocks:
		if not bool(block.broken):
			_mark(block.node, BLOCK_HALO, _block_halo)
	for stone in site.stones:
		_mark(stone.node, STONE_HALO, _stone_halo)

# Les torches brûlent jour et nuit ; elles n'éclairent que la nuit.
func _dress_depot() -> void:
	var depot: Node3D = site._depot
	if not is_instance_valid(depot) or depot.has_node("Torche0"):
		return
	for i in range(2):
		var flame := RuinsKit.flame(0.34, 0.55, 0.3 + i * 0.7, 1.6)
		flame.name = "Torche%d" % i
		flame.position = Vector3(-0.9 if i == 0 else 0.9, TORCH_HEIGHT, -0.7)
		depot.add_child(flame)

func _mark(node, size: float, material: ShaderMaterial) -> void:
	if not is_instance_valid(node) or node.has_node("NightHalo"):
		return
	var card := MeshInstance3D.new()
	card.name = "NightHalo"
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	card.mesh = quad
	card.material_override = material
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(card)
	# Taille en mètres à l'écran, quelle que soit l'échelle du modèle de pierre.
	var scale_now: Vector3 = node.global_basis.get_scale()
	card.scale = Vector3.ONE * size / scale_now.max(Vector3.ONE * 0.01)

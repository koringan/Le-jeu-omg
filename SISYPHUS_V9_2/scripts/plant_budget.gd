extends Node

# Budget de la végétation par préréglage graphique : portée des herbes et des
# buissons, part des touffes gardées, portée des arbres. Les plantes sont posées
# par mountain_zone.gd ; ce script ne règle que leur affichage, à chaque nouvel
# habillage de zone et à chaque changement de préréglage.
#
# Les touffes sont repliées par le shader (uniforms `reach` et `density`) : elles
# rapetissent en approchant de leur portée au lieu de disparaître par blocs.

# Moitié d'un tronçon de buissons de mountain_zone.gd (400 m), marge comprise. Godot
# mesure la portée d'un nœud depuis son centre : en dessous, les buissons
# s'éteignaient autour du joueur à chaque passage d'un tronçon à l'autre.
const SHRUB_HALF_CHUNK := 205.0

# Un réglage par préréglage (Faible, Équilibrée, Élevée).
# grass_reach / shrub_reach : mètres depuis la caméra (0 = sans limite).
# *_range : portée des nœuds, mesurée depuis le centre du tronçon.
const LEVELS := [
	{"density": 0.45, "grass_reach": 42.0, "grass_range": 85.0, "shrub_reach": 60.0, "tree_range": 215.0, "grove_range": 215.0},
	{"density": 0.7, "grass_reach": 62.0, "grass_range": 105.0, "shrub_reach": 95.0, "tree_range": 260.0, "grove_range": 260.0},
	{"density": 1.0, "grass_reach": 0.0, "grass_range": 110.0, "shrub_reach": 140.0, "tree_range": 300.0, "grove_range": 320.0},
]

var host: Node3D
var _quality := -1
var _dressing: Node3D

static func level(quality: int) -> Dictionary:
	return LEVELS[clampi(quality, 0, LEVELS.size() - 1)]

func setup(main_node: Node3D) -> void:
	host = main_node
	name = "PlantBudget"

func _process(_delta: float) -> void:
	refresh()

func refresh() -> void:
	var dressing = host.zone.environment_dressing_root
	if not is_instance_valid(dressing):
		return
	var quality := int(host.quality_preset)
	if quality == _quality and dressing == _dressing:
		return
	_quality = quality
	_dressing = dressing
	var budget := level(quality)
	for child in _dressing.get_children():
		var plants := child as MultiMeshInstance3D
		if plants == null:
			continue
		var kind := String(plants.name)
		if kind.begins_with("Grass_"):
			plants.visibility_range_end = budget.grass_range
			limit(plants.multimesh.mesh.surface_get_material(0), budget.grass_reach, budget.density)
		elif kind.begins_with("Shrubs_"):
			plants.visibility_range_end = SHRUB_HALF_CHUNK + float(budget.shrub_reach)
			limit(plants.multimesh.mesh.surface_get_material(0), budget.shrub_reach, 1.0)
		elif kind.begins_with("Trees_"):
			plants.visibility_range_end = budget.tree_range
		elif kind.begins_with("ValleyGrove_"):
			plants.visibility_range_end = budget.grove_range

static func limit(material: Material, reach: float, density: float) -> void:
	var foliage := material as ShaderMaterial
	if foliage == null:
		return
	foliage.set_shader_parameter("reach", reach)
	foliage.set_shader_parameter("density", density)

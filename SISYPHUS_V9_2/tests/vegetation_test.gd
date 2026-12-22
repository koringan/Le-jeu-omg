extends SceneTree

# Végétation : feuillages en volume (plus de cartes à plat), planches de rameaux
# importées avec des mipmaps qui gardent leur densité au loin, et tapis d'herbe
# (scripts/meadow.gd) semé autour de la caméra, stable et borné.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/vegetation_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]
const Vegetation = preload("res://scripts/vegetation.gd")
const Meadow = preload("res://scripts/meadow.gd")
const PlantBudget = preload("res://scripts/plant_budget.gd")

var failures: Array[String] = []
var game
var frames := 0
var stashed := {}

func _process(_delta: float) -> bool:
	frames += 1
	if frames == 1:
		_stash_player_saves()
		_check_meshes()
		_check_textures()
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
	if frames == 60:
		_check_meadow()
		_check_budget()
		_restore_player_saves()
		for failure in failures:
			printerr("VEGETATION_TEST_FAIL: " + failure)
		if failures.is_empty():
			print("VEGETATION_TEST_OK")
		quit(0 if failures.is_empty() else 1)
	return false

func _triangles(mesh: Mesh) -> int:
	var total := 0
	for i in range(mesh.get_surface_count()):
		total += (mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return total

func _check_meshes() -> void:
	for zone in range(4):
		var tree := Vegetation.build_tree(zone, 4101 + zone * 31)
		_expect(tree.get_surface_count() == (1 if zone == 2 else 2), "zone %d : écorce puis feuilles" % zone)
		_expect(_triangles(tree) < 1500, "zone %d : arbre léger (%d triangles)" % [zone, _triangles(tree)])
		if zone != 2:
			_check_volume(tree, 1, "arbre de la zone %d" % zone)
		_check_volume(Vegetation.build_shrub(5150 + zone), 0, "buisson de la zone %d" % zone)
		_expect(is_zero_approx(float(Vegetation.palette(2).flowers)), "aucune fleur sur la terre brûlée")
	_expect(_triangles(Vegetation.build_turf()) <= 6, "herbe rase à 6 triangles")

# Un volume a des normales dans toutes les directions et un cœur plus sombre.
func _check_volume(mesh: Mesh, surface: int, label: String) -> void:
	var arrays := mesh.surface_get_arrays(surface)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var sides := {}
	for normal in (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array):
		_expect(absf(normal.length() - 1.0) < 0.02, "%s : normale unitaire" % label)
		if Vector2(normal.x, normal.z).length() > 0.3:
			sides[int(floor((atan2(normal.z, normal.x) + PI) / TAU * 7.999))] = true
	_expect(sides.size() == 8, "%s : volume rond (%d secteurs sur 8)" % [label, sides.size()])
	var darkest := 1.0
	var lightest := 0.0
	for color in colors:
		darkest = minf(darkest, color.r)
		lightest = maxf(lightest, color.r)
	_expect(lightest - darkest > 0.3, "%s : cœur plus sombre que les pointes" % label)
	_expect(mesh.get_aabb().size.y > 0.6, "%s : pas une galette" % label)

func _check_textures() -> void:
	for file_name in ["foliage_olive_leaves", "foliage_grass_tuft"]:
		var config := ConfigFile.new()
		_expect(config.load("res://assets/textures/%s.png.import" % file_name) == OK, "%s : import lisible" % file_name)
		_expect(bool(config.get_value("params", "mipmaps/generate", false)), "%s : mipmaps" % file_name)
		_expect(bool(config.get_value("params", "mipmaps/preserve_alpha_test_coverage", false)), "%s : densité gardée au loin" % file_name)

func _check_meadow() -> void:
	var meadow: Node3D = game.find_child("Meadow", true, false)
	_expect(meadow != null, "le tapis d'herbe est dans la scène")
	if meadow == null:
		return
	meadow.set_process(false)
	var zone = game.zone
	meadow.update(-600.0, 10_000_000)
	var first := _snapshot(meadow, 50)
	var total := 0
	for index in range(meadow.strips.size()):
		var strip: MultiMeshInstance3D = meadow.strips[index]
		var tufts: PackedFloat32Array = meadow.sown[index]
		total += tufts.size() / 16
		_expect(strip.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "l'herbe rase ne porte pas d'ombre")
		for i in range(0, tufts.size(), 16 * 41):
			var at := Vector3(tufts[i + 3], tufts[i + 7], tufts[i + 11])
			_expect(absf(at.x) >= meadow.path_edge, "aucune touffe sur le chemin (x = %.2f)" % at.x)
			_expect(absf(at.y - zone._terrain_height_at(at.x, at.z)) < 0.1, "l'herbe est posée sur le talus")
			_expect(strip.custom_aabb.has_point(at), "touffe dans la boîte de sa bande")
	_expect(total > 2000, "le talus est couvert (%d touffes)" % total)
	_expect(total * 6 < 80_000, "tapis borné (%d triangles)" % (total * 6))
	# Aller et retour : la même bande redonne les mêmes herbes.
	meadow.update(-3000.0, 10_000_000)
	_expect(not meadow.slots.has(50), "les bandes lointaines sont recyclées")
	meadow.update(-600.0, 10_000_000)
	_expect(_snapshot(meadow, 50) == first and first.size() > 0, "le décor est le même à l'aller et au retour")
	# Un pas court ne sème qu'un peu à la fois.
	meadow.update(-9000.0, 0)
	_expect(meadow.slots.count(meadow.UNSET) <= 1, "semis étalé sur plusieurs images")

# Moins de plantes, et moins loin, à chaque préréglage plus léger ; jamais de vide
# autour du joueur.
func _check_budget() -> void:
	var meadow: Node3D = game.find_child("Meadow", true, false)
	var budget: Node = game.find_child("PlantBudget", true, false)
	_expect(budget != null, "le budget de végétation est dans la scène")
	if budget == null or meadow == null:
		return
	meadow.update(-600.0, 10_000_000)
	var before: int = game.quality_preset
	var turf: Array[int] = []
	for preset in range(3):
		game.quality_preset = preset
		budget.refresh()
		meadow.update(-600.0, 0)
		var level: Dictionary = PlantBudget.level(preset)
		var shown := 0
		for strip in meadow.strips:
			shown += strip.multimesh.visible_instance_count
		turf.append(shown)
		var seen := {}
		for child in game.zone.environment_dressing_root.get_children():
			if not child is MultiMeshInstance3D:
				continue
			var kind := String(child.name).get_slice("_", 0)
			var material := child.multimesh.mesh.surface_get_material(0) as ShaderMaterial
			seen[kind] = true
			match kind:
				"Grass":
					_expect(is_equal_approx(child.visibility_range_end, level.grass_range), "portée des herbes, qualité %d" % preset)
					_expect(is_equal_approx(material.get_shader_parameter("density"), level.density), "densité des herbes, qualité %d" % preset)
				"Shrubs":
					_expect(child.visibility_range_end > 200.0, "les buissons proches restent dessinés d'un tronçon à l'autre")
				"Trees":
					_expect(child.visibility_range_end > 200.0, "les arbres proches restent dessinés d'un tronçon à l'autre")
			if kind in ["Grass", "Shrubs"]:
				_expect(child.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s : repliées par le shader, donc sans ombre" % kind)
		_expect(seen.has_all(["Grass", "Shrubs", "Trees", "ValleyGrove"]), "toutes les plantes sont réglées (%s)" % [seen.keys()])
	_expect(turf[0] < turf[1] and turf[1] < turf[2], "herbe rase par qualité : %s" % [turf])
	game.quality_preset = before
	budget.refresh()
	meadow.update(-600.0, 0)

func _snapshot(meadow: Node3D, slot: int) -> PackedFloat32Array:
	var i: int = meadow.slots.find(slot)
	if i < 0:
		return PackedFloat32Array()
	return meadow.sown[i]

func _expect(condition: bool, message: String) -> void:
	if not condition and not failures.has(message):
		failures.append(message)

func _stash_player_saves() -> void:
	for path in SAVE_FILES:
		if FileAccess.file_exists(path):
			stashed[path] = FileAccess.get_file_as_bytes(path)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _restore_player_saves() -> void:
	for path in SAVE_FILES:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for path in stashed.keys():
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file:
			file.store_buffer(stashed[path])

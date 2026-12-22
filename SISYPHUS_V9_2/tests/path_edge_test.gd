extends SceneTree

# Test headless (V16.16) : le bord du chemin ne trace plus une ligne droite.
# - Le terrain qui borde le sentier reçoit des langues de terre du chemin (path_spill),
#   de la même teinte que le bord du sentier (spill_color), et les deux shaders
#   calculent la même portée (spill_reach) : sinon les deux bords ne se raccordent pas.
# - Le relief du gravier s'efface avec le bord (NORMAL_MAP_DEPTH).
# - Les étincelles des braseros ont un matériau non éclairé (avant : points noirs).
# Le rendu se juge à l'image ; ici on vérifie les réglages.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/path_edge_test.gd

const PATH_SHADER := preload("res://shaders/path_ground.gdshader")
const TERRAIN_SHADER := preload("res://shaders/mountain_terrain.gdshader")
const MountainZone := preload("res://scripts/mountain_zone.gd")
const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]

var failures: Array[String] = []
var game
var f := 0
var stashed := {}

func _process(_delta: float) -> bool:
	f += 1
	if f == 1:
		var path_code := PATH_SHADER.code
		var terrain_code := TERRAIN_SHADER.code
		# Même portée des langues de terre dans les deux shaders.
		for piece in ["0.2 + 1.9 *", "z * 0.09 +", "z * 0.43 +", "+ 11.0)", "43758.5453", "127.1"]:
			_expect(path_code.contains(piece), "portée des langues de terre dans path_ground (%s)" % piece)
			_expect(terrain_code.contains(piece), "portée des langues de terre dans mountain_terrain (%s)" % piece)
		_expect(path_code.contains("NORMAL_MAP_DEPTH"), "relief du gravier fondu au bord")
		_expect(_uniform_names(PATH_SHADER).has("spill_color"), "réglage spill_color du sentier")
		_expect(_uniform_names(TERRAIN_SHADER).has("path_spill"), "réglage path_spill du terrain")
		var spill := MountainZone.path_spill_color(0)
		_expect(spill.r > spill.g and spill.g > spill.b, "terre du chemin brun chaud (%s)" % str(spill))
		_stash_player_saves()
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
	if f == 20:
		var zone = game.zone
		var expected: Color = MountainZone.path_spill_color(zone.current_zone)
		var path_found := 0
		var terrain_found := 0
		for node in zone.find_children("*", "MeshInstance3D", true, false):
			var material = (node as MeshInstance3D).material_override
			if not (material is ShaderMaterial):
				continue
			var shader_material := material as ShaderMaterial
			if shader_material.shader == PATH_SHADER:
				path_found += 1
				var color = shader_material.get_shader_parameter("spill_color")
				_expect(color is Color and _close(color, expected), "bord du sentier à la teinte des langues de terre")
			elif shader_material.shader == TERRAIN_SHADER and node.name == "ContinuousSmoothedMountainTerrain":
				terrain_found += 1
				var amount = shader_material.get_shader_parameter("path_spill")
				_expect(amount != null and float(amount) > 0.5, "langues de terre actives sur le terrain")
				var color = shader_material.get_shader_parameter("path_spill_color")
				_expect(color is Color and _close(color, expected), "terrain : même teinte que le bord du sentier")
		_expect(path_found >= 1, "sentier rendu par path_ground (%d)" % path_found)
		_expect(terrain_found >= 1, "terrain du bord du chemin trouvé (%d)" % terrain_found)
		# Étincelles des braseros.
		var probe := Node3D.new()
		zone.add_child(probe)
		zone._add_brazier(probe, Vector3.ZERO)
		var embers := 0
		for node in probe.find_children("*", "GPUParticles3D", true, false):
			var particles := node as GPUParticles3D
			if particles.name != "LivingBrazierFlame":
				continue
			embers += 1
			var mesh := particles.draw_pass_1
			var material = mesh.surface_get_material(0) if mesh != null else null
			_expect(material is StandardMaterial3D, "étincelles avec un matériau")
			if material is StandardMaterial3D:
				var standard := material as StandardMaterial3D
				_expect(standard.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED, "étincelles non éclairées")
				_expect(standard.vertex_color_use_as_albedo, "étincelles à la couleur des particules")
		_expect(embers == 1, "un brasero avec ses étincelles (%d)" % embers)
		probe.queue_free()
		_restore_player_saves()
		if failures.is_empty():
			print("PATH_EDGE_TEST_OK")
			quit(0)
		else:
			for failure in failures:
				printerr("PATH_EDGE_TEST_FAIL: " + failure)
			quit(1)
	return false

func _uniform_names(shader: Shader) -> Array:
	var names := []
	for u in shader.get_shader_uniform_list():
		names.append(u.name)
	return names

func _close(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.01 and absf(a.g - b.g) < 0.01 and absf(a.b - b.b) < 0.01

func _expect(condition: bool, message: String) -> void:
	if not condition:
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
		file.store_buffer(stashed[path])

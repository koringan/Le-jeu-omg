extends SceneTree

# Test headless (V16.05) : le sentier (shaders/path_ground.gdshader) porte une trace de
# pas claire qui serpente, du gravier hors de la trace, des taches de poussière et, par
# plaques, des restes de dallage antique. Le rendu se juge à l'image ; ici on vérifie
# les réglages, et que les plaques de dallage couvrent une part raisonnable du sentier
# (même bruit que le shader, recalculé sur le processeur).
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/path_paving_test.gd

const PATH_SHADER := preload("res://shaders/path_ground.gdshader")
const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]

var failures: Array[String] = []
var game
var f := 0
var stashed := {}

func _process(_delta: float) -> bool:
	f += 1
	if f == 1:
		var names := []
		for u in PATH_SHADER.get_shader_uniform_list():
			names.append(u.name)
		for wanted in ["worn_strength", "paving_strength", "paving_color", "rut_tex", "devers_tex", "edge_color"]:
			_expect(names.has(wanted), "réglage %s du sentier" % wanted)
		# Part du sentier couverte de dallage (|x| < 2,5 m, sur les 2,5 premiers km).
		var paved := 0
		var total := 0
		var z := 0.0
		while z > -200.0:
			var x := -2.5
			while x <= 2.5:
				total += 1
				if _patch(Vector2(x, z)) > 0.5:
					paved += 1
				x += 0.5
			z -= 0.5
		var share := float(paved) / float(total)
		print("PATH_PAVING share=%.2f" % share)
		_expect(share > 0.08 and share < 0.4, "dallage par plaques, ni absent ni partout (%.0f %%)" % (share * 100.0))
		_stash_player_saves()
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
	if f == 20:
		var found := 0
		for node in game.zone.find_children("*", "MeshInstance3D", true, false):
			var material = (node as MeshInstance3D).material_override
			if material is ShaderMaterial and (material as ShaderMaterial).shader == PATH_SHADER:
				found += 1
				var paving = (material as ShaderMaterial).get_shader_parameter("paving_strength")
				_expect(paving == null or float(paving) > 0.5, "dallage actif sur le sentier")
		_expect(found >= 1, "sentier rendu par path_ground (%d)" % found)
		_restore_player_saves()
		if failures.is_empty():
			print("PATH_PAVING_TEST_OK")
			quit(0)
		else:
			for failure in failures:
				printerr("PATH_PAVING_TEST_FAIL: " + failure)
			quit(1)
	return false

# Même bruit de valeur que le shader (hash2, value_noise).
func _hash2(p: Vector2) -> float:
	var h := sin(p.dot(Vector2(127.1, 311.7))) * 43758.5453
	return h - floorf(h)

func _value_noise(p: Vector2) -> float:
	var i := p.floor()
	var fr := p - i
	fr = fr * fr * (Vector2(3.0, 3.0) - 2.0 * fr)
	var a := lerpf(_hash2(i), _hash2(i + Vector2(1.0, 0.0)), fr.x)
	var b := lerpf(_hash2(i + Vector2(0.0, 1.0)), _hash2(i + Vector2(1.0, 1.0)), fr.x)
	return lerpf(a, b, fr.y)

func _patch(xz: Vector2) -> float:
	return smoothstep(0.58, 0.68, _value_noise(xz * Vector2(0.11, 0.045) + Vector2(12.5, 12.5)))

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

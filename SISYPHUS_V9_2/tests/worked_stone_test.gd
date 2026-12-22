extends SceneTree

# Test headless (V16.01) : les ruines mises en scène (scripts/stage_set.gd) sont en
# pierre taillée claire, comme le calcaire presque blanc de l'image de référence.
# Avant : la pierre « ridge_light » des falaises, brun-gris, noire à contre-jour.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/worked_stone_test.gd

const StageSet = preload("res://scripts/stage_set.gd")
const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]

var failures: Array[String] = []
var game
var f := 0
var stashed := {}

func _process(_delta: float) -> bool:
	f += 1
	if f == 1:
		_stash_player_saves()
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
	if f == 20:
		var zone = game.zone
		var old_stone: Array = [zone._shared_material("ridge_light"), zone._shared_material("stone")]
		var worked := 0
		var cliff := 0
		for node in zone.stage_root.find_children("*", "MeshInstance3D", true, false):
			var material = (node as MeshInstance3D).material_override
			if old_stone.has(material):
				cliff += 1
			elif StageSet._worked.values().has(material):
				worked += 1
				var lum := (material as StandardMaterial3D).albedo_color.get_luminance()
				_expect(lum > 0.68, "pierre taillée claire au pied de la montagne (%.2f)" % lum)
		_expect(cliff == 0, "plus de pierre de falaise sur les ruines (%d)" % cliff)
		_expect(worked > 20, "ruines en pierre taillée (%d pièces)" % worked)
		_expect(StageSet.WORKED_STONE.size() == 4, "une pierre par zone")
		for row in StageSet.WORKED_STONE:
			_expect((row[1] as Color).get_luminance() < (row[0] as Color).get_luminance(), "les socles un ton plus sombres")
		_expect((StageSet.WORKED_STONE[3][0] as Color).get_luminance() > (StageSet.WORKED_STONE[2][0] as Color).get_luminance(), "marbre du Seuil plus clair que la cendre")
		_restore_player_saves()
		if failures.is_empty():
			print("WORKED_STONE_TEST_OK")
			quit(0)
		else:
			for failure in failures:
				printerr("WORKED_STONE_TEST_FAIL: " + failure)
			quit(1)
	return false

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

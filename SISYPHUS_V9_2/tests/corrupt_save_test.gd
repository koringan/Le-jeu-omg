extends SceneTree

# Robustesse : une sauvegarde JSON valide mais dont UNE clé a un type inattendu
# (édition à la main, bug futur, ancienne version exotique) doit se charger sans
# erreur de script : la clé fautive retombe sur sa valeur par défaut, le reste est gardé.
# Part de tests/fixtures/save_v15_75.json (V15.84 : clés les plus récentes comprises) et abîme chaque clé tour à tour.
# Lancement : godot --headless --path SISYPHUS_V9_2 -s res://tests/corrupt_save_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]

var failures: Array[String] = []
var stashed := {}
var base: Dictionary = {}
var keys: Array = []
var index := -1
var game = null
var frames := 0

func _initialize() -> void:
	for path in SAVE_FILES:
		if FileAccess.file_exists(path):
			stashed[path] = FileAccess.get_file_as_bytes(path)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	base = JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/save_v15_75.json"))
	keys = base.keys()
	keys.sort()

func _bad_value(value):
	match typeof(value):
		TYPE_DICTIONARY: return ["corrompu"]
		TYPE_ARRAY: return {"corrompu": true}
		TYPE_STRING: return {"corrompu": 1}
		_: return "corrompu"

func _process(_delta: float) -> bool:
	if game != null:
		frames += 1
		if frames < 10:
			return false
		if not is_finite(float(game.distance_m)) or float(game.distance_m) < 0.0:
			failures.append("%s : distance invalide après chargement" % keys[index])
		game.queue_free()
		game = null
		return false
	index += 1
	if index >= keys.size():
		_finish()
		return true
	var key: String = keys[index]
	var data := base.duplicate(true)
	data[key] = _bad_value(base[key])
	for path in SAVE_FILES:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	print("CORRUPT_KEY " + key)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	frames = 0
	return false

func _finish() -> void:
	for path in SAVE_FILES:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for path in stashed.keys():
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_buffer(stashed[path])
		f.close()
	if failures.is_empty():
		print("CORRUPT_SAVE_TEST_OK")
		quit(0)
	else:
		for failure in failures:
			printerr("CORRUPT_SAVE_TEST_FAIL: " + failure)
		quit(1)

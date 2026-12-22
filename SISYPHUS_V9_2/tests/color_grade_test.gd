extends SceneTree

# Test headless (V15.99) : couleurs sourdes comme l'image de référence. Chaque heure de
# TimeOfDay (et la nuit, l'aube) porte une saturation appliquée à l'environnement :
# saturation moyenne mesurée sur l'image de référence 0,20, en jeu 0,34 avant, 0,24 après.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/color_grade_test.gd

const TimeOfDay = preload("res://scripts/time_of_day.gd")
const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]

var failures: Array[String] = []
var game
var f := 0
var stashed := {}

func _process(_delta: float) -> bool:
	f += 1
	if f == 1:
		var states: Array = TimeOfDay.KEYS.duplicate()
		states.append(TimeOfDay.NIGHT)
		states.append(TimeOfDay.DAWN)
		states.append(TimeOfDay.MORNING)
		states.append(TimeOfDay.NOON)
		for i in states.size():
			var s: Dictionary = states[i]
			_expect(s.has("saturation"), "état %d : saturation donnée" % i)
			var v := float(s.get("saturation", 1.0))
			_expect(v >= 0.6 and v <= 0.9, "état %d : saturation sourde (%.2f)" % [i, v])
		# Le plein jour est le plus sourd ; le couchant garde ses couleurs.
		_expect(float(TimeOfDay.KEYS[0].saturation) < float(TimeOfDay.KEYS[2].saturation), "couchant plus coloré que 16 h")
		# Le mélange des heures interpole la saturation.
		var mid := TimeOfDay.blend(TimeOfDay.KEYS[0], TimeOfDay.KEYS[1], 0.5)
		_expect(absf(float(mid.saturation) - (float(TimeOfDay.KEYS[0].saturation) + float(TimeOfDay.KEYS[1].saturation)) * 0.5) < 0.001, "saturation mélangée entre deux heures")
		var env := Environment.new()
		TimeOfDay.apply(TimeOfDay.KEYS[0], env, null, null, null)
		_expect(is_equal_approx(env.adjustment_saturation, float(TimeOfDay.KEYS[0].saturation)), "apply règle la saturation")
		_stash_player_saves()
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
	if f == 30:
		var env: Environment = game.world_environment
		_expect(env.adjustment_enabled, "réglage de l'image actif")
		_expect(env.adjustment_saturation < 0.85, "en jeu, au pied de la montagne, couleurs sourdes (%.2f)" % env.adjustment_saturation)
		_restore_player_saves()
		if failures.is_empty():
			print("COLOR_GRADE_TEST_OK")
			quit(0)
		else:
			for failure in failures:
				printerr("COLOR_GRADE_TEST_FAIL: " + failure)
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

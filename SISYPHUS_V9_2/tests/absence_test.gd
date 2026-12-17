extends SceneTree

# Test headless de l'écran « Pendant ton absence » (V15.61) : une sauvegarde vieille de
# 2 h se charge, le panneau raconte la durée, les mètres, la Foi, le sillon et les
# constructions, et une touche le referme sans donner de coup d'épaule.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/absence_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]
const AbsencePanel = preload("res://scripts/absence_panel.gd")

var failures: Array[String] = []
var stashed := {}
var game
var frames := 0

func _initialize() -> void:
	for path in SAVE_FILES:
		if FileAccess.file_exists(path):
			stashed[path] = FileAccess.get_file_as_bytes(path)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_check_rules()

func _process(_delta: float) -> bool:
	frames += 1
	if frames == 1:
		var data := {"distance_m": 900.0, "climb_position_m": 200.0, "summit_count": 1, "effort": 500.0, "stone_fragments": 3,
			"push_power": 3.0, "passive_power": 6.0, "stamina_recovery": 7.0, "passive_knowledge": 0.04, "tutorial_seen": true,
			"constructions": {"altar": true, "altar_fill": 0.2, "reserve": false},
			"saved_at": int(Time.get_unix_time_from_system()) - 7200}
		var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		file.store_string(JSON.stringify(data))
		file.close()
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
		game.tutorial_panel.visible = false
	elif frames == 5:
		_expect(game.absence.is_open(), "le panneau doit s'ouvrir au retour")
		var text: String = game.absence.body.text
		_expect(text.contains("Tu es parti 2 h"), "durée attendue (%s)" % text)
		_expect(text.contains("Foi"), "gain de Foi attendu")
		_expect(text.contains("autel est plein"), "autel plein attendu")
		_expect(text.count("\n") <= 4, "cinq lignes au plus")
		print("ABSENCE\n" + text)
		var ev := InputEventKey.new()
		ev.keycode = KEY_SPACE
		ev.pressed = true
		root.get_viewport().push_input(ev)
	elif frames == 8:
		_expect(not game.absence.is_open(), "ESPACE doit refermer le panneau")
		_expect(game.cadence.last_grade == "", "fermer le panneau ne doit pas donner de coup d'épaule")
	elif frames == 9:
		game.queue_free()
		for path in SAVE_FILES:
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		for path in stashed.keys():
			var file := FileAccess.open(path, FileAccess.WRITE)
			if file:
				file.store_buffer(stashed[path])
		if failures.is_empty():
			print("ABSENCE_TEST_OK")
			quit(0)
		else:
			for f in failures:
				printerr("ABSENCE_TEST_FAIL: " + f)
			quit(1)
	return false

func _check_rules() -> void:
	_expect(AbsencePanel.duration_text(90.0) == "1 min", "durée courte")
	_expect(AbsencePanel.duration_text(7380.0) == "2 h 03", "durée en heures")
	var still := AbsencePanel.lines_for({"elapsed": 600.0, "climbed": 0.0, "faith": 12.0})
	_expect(still[1].contains("n'a pas bougé"), "rocher immobile annoncé")
	var full := AbsencePanel.lines_for({"elapsed": 30000.0, "capped": true, "climbed": 1500.0, "record_gain": 300.0, "faith": 25000.0, "fragments": 3,
		"below_record": true, "memory": 2.4, "reserve_full": true})
	_expect(full[0].contains("8 h"), "plafond de 8 h annoncé")
	_expect(full[1].contains("1500 m") and full[1].contains("300 m au-delà"), "mètres et record (%s)" % full[1])
	_expect(full[3].contains("×2.4") or full[3].contains("×2,4"), "sillon et mémoire (%s)" % full[3])
	_expect(full[4].begins_with("Le treuil"), "constructions (%s)" % full[4])

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

extends SceneTree

# Test headless de sauvegarde/chargement (aller-retour).
# Lancement : godot --headless --path SISYPHUS_V9_2 -s res://tests/save_roundtrip_test.gd
# Une sauvegarde joueur existante est mise de côté puis restaurée à la fin.

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]

var failures: Array[String] = []
var done := false

# Le test tourne à la première frame : la racine est alors prête et
# add_child déclenche immédiatement _ready (donc _load_game).
func _process(_delta: float) -> bool:
	if done:
		return true
	done = true
	_stash_player_saves()
	_run()
	_restore_player_saves()
	if failures.is_empty():
		print("SAVE_ROUNDTRIP_OK")
		quit(0)
	else:
		for failure in failures:
			printerr("SAVE_ROUNDTRIP_FAIL: " + failure)
		quit(1)
	return false

func _run() -> void:
	var scene: PackedScene = load("res://scenes/main.tscn")
	if scene == null:
		failures.append("main.tscn introuvable")
		return

	# 1. Partie neuve : aucune sauvegarde, l'état initial doit être vierge.
	var first = scene.instantiate()
	root.add_child(first)
	_expect(is_equal_approx(first.distance_m, 0.0), "partie neuve : distance non nulle")

	# 2. Progression représentative, stabilisée avant la sauvegarde.
	first.distance_m = 1300.0
	first.effort = 4321.5
	first.knowledge = 987.25
	first.stone_fragments = 42
	first.divine_favor = 3
	first.ascension_count = 2
	first.upgrade_levels["arms"] = 4
	first.upgrade_levels["machinerie"] = 2
	first.quality_preset = 2
	first.tutorial_seen = true
	first._process_milestones()
	first._process_divine_trials()
	first._process_mountain_trials()
	var expected := {
		"distance_m": first.distance_m,
		# V15.35+ : le savoir est fondu dans la Foi au chargement.
		"effort": first.effort + first.knowledge * first.KNOWLEDGE_TO_FAITH,
		"knowledge": 0.0,
		"stone_fragments": first.stone_fragments,
		"divine_favor": first.divine_favor,
		"ascension_count": first.ascension_count,
		"quality_preset": first.quality_preset,
		"tutorial_seen": first.tutorial_seen,
	}
	var expected_levels: Dictionary = first.upgrade_levels.duplicate()
	var expected_milestones: Array = first.milestone_claimed.duplicate()
	first._save_game()
	_expect(FileAccess.file_exists(SAVE_PATH), "aucun fichier de sauvegarde écrit")
	_expect(not FileAccess.file_exists(SAVE_PATH + ".tmp"), "fichier temporaire laissé après la sauvegarde")
	root.remove_child(first)
	first.free()

	# 3. Rechargement dans une nouvelle instance.
	var second = scene.instantiate()
	root.add_child(second)
	for key in expected.keys():
		var got = second.get(key)
		var want = expected[key]
		var same: bool = is_equal_approx(float(got), float(want)) if typeof(want) == TYPE_FLOAT else got == want
		_expect(same, "%s : attendu %s, obtenu %s" % [key, str(want), str(got)])
	for level_key in expected_levels.keys():
		_expect(int(second.upgrade_levels[level_key]) == int(expected_levels[level_key]), "niveau %s non restauré" % level_key)
	_expect(second.milestone_claimed.size() == expected_milestones.size(), "jalons réclamés non restaurés")

	# 4. Sauvegarde principale corrompue : le backup doit prendre le relais.
	second._save_game()
	_expect(FileAccess.file_exists(SAVE_PATH + ".bak"), "aucun backup créé à la seconde sauvegarde")
	root.remove_child(second)
	second.free()
	var corrupt := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	corrupt.store_string("{ sauvegarde corrompue")
	corrupt.close()
	var third = scene.instantiate()
	root.add_child(third)
	_expect(is_equal_approx(third.distance_m, float(expected["distance_m"])), "le backup n'a pas été utilisé après corruption")
	root.remove_child(third)
	third.free()

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

func _stash_player_saves() -> void:
	for path in SAVE_FILES:
		if FileAccess.file_exists(path):
			DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".testkeep"))

func _restore_player_saves() -> void:
	for path in SAVE_FILES:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
		if FileAccess.file_exists(path + ".testkeep"):
			DirAccess.rename_absolute(ProjectSettings.globalize_path(path + ".testkeep"), ProjectSettings.globalize_path(path))

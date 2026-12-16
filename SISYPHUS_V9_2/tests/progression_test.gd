extends SceneTree

# Test headless de l'arbre de la Révolte (V15.6) : coûts, prérequis, effets,
# achat dans la scène, Mémoire du rocher à l'Offrande, sauvegarde des nouveaux nœuds.
# Lancement : godot --headless --path SISYPHUS_V9_2 -s res://tests/progression_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]
const Progression = preload("res://scripts/progression.gd")

var failures: Array[String] = []
var stashed := {}
var done := false

func _process(_delta: float) -> bool:
	if done:
		return true
	done = true
	_stash_player_saves()
	_check_rules()
	_check_scene()
	_restore_player_saves()
	if failures.is_empty():
		print("PROGRESSION_TEST_OK")
		quit(0)
	else:
		for failure in failures:
			printerr("PROGRESSION_TEST_FAIL: " + failure)
		quit(1)
	return false

func _check_rules() -> void:
	var levels := Progression.empty_levels()
	_expect(levels.size() >= 19, "l'arbre doit compter au moins 19 nœuds (%d)" % levels.size())
	for key in Progression.NODES.keys():
		var node: Dictionary = Progression.NODES[key]
		for required_key in node.requires.keys():
			_expect(Progression.NODES.has(required_key), "%s : prérequis inconnu %s" % [key, required_key])
		_expect(Progression.cost(key, 1) > Progression.cost(key, 0), "%s : le coût doit croître" % key)
	_expect(Progression.lock_reason(levels, "obstination") == "", "Obstination doit être achetable d'emblée")
	_expect(Progression.lock_reason(levels, "ferveur") != "", "Ferveur doit être verrouillée au départ")
	_expect(Progression.is_hidden(levels, "rage"), "Rage doit être en silhouette au départ")
	_expect(is_equal_approx(Progression.faith_per_meter_multiplier(levels, 0.0, false), 1.0), "Foi de base : 1 par mètre")
	levels["obstination"] = 10
	_expect(is_equal_approx(Progression.obstination_multiplier(levels), 1.6 * 2.0), "palier ×2 au rang 10 d'Obstination")
	levels["ferveur"] = 2
	var calm := Progression.faith_per_meter_multiplier(levels, 10.0, true)
	var fervent := Progression.faith_per_meter_multiplier(levels, 80.0, true)
	_expect(is_equal_approx(fervent / calm, 1.5), "Ferveur rang 2 : +50 % avec élan haut")
	levels["souffle"] = 4
	_expect(is_equal_approx(Progression.max_stamina(levels), 160.0), "Souffle long : endurance max 160")
	levels["memoire"] = 10
	_expect(Progression.faith_kept_on_prestige(levels) <= 0.30, "Mémoire du rocher plafonnée à 30 %")

func _check_scene() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	_expect(game.upgrade_levels.has("obstination"), "la scène doit utiliser les nœuds de la Révolte")
	game.effort = 100000.0
	game.stone_fragments = 500
	game.upgrade_purchase_mode = "one"
	var before_effort: float = game.effort
	game._buy_upgrade("obstination")
	_expect(int(game.upgrade_levels["obstination"]) == 1, "achat d'Obstination refusé")
	_expect(is_equal_approx(before_effort - game.effort, Progression.cost("obstination", 0)), "Obstination : coût prélevé incorrect")
	game._buy_upgrade("rage")
	_expect(int(game.upgrade_levels["rage"]) == 0, "Rage achetée sans prérequis")
	var push_before: float = game.push_power
	game._buy_upgrade("arms")
	_expect(game.push_power > push_before, "Épaules de titan doit augmenter la poussée active")
	game.upgrade_purchase_mode = "max"
	game._buy_upgrade("priere")
	_expect(int(game.upgrade_levels["priere"]) > 1, "achat MAX de Prière muette")
	var faith_before: float = game.effort
	game._process(1.0)
	_expect(game.effort > faith_before, "la Prière doit produire de la Foi passive")
	# Sauvegarde / rechargement des nouveaux nœuds.
	var expected: Dictionary = game.upgrade_levels.duplicate()
	game._save_game()
	root.remove_child(game)
	game.free()
	var second = load("res://scenes/main.tscn").instantiate()
	root.add_child(second)
	for key in expected.keys():
		_expect(int(second.upgrade_levels[key]) == int(expected[key]), "rang de %s perdu au rechargement" % key)
	# Mémoire du rocher : une part de Foi survit à l'Offrande.
	second.distance_m = 2500.0
	second.effort = 10000.0
	second.upgrade_levels["memoire"] = 2
	second._perform_prestige()
	_expect(is_equal_approx(second.effort, 1000.0), "Mémoire du rocher rang 2 : 10 %% de Foi gardée (%.1f)" % second.effort)
	_expect(int(second.upgrade_levels["memoire"]) == 0, "l'arbre doit être réinitialisé à l'Offrande")
	root.remove_child(second)
	second.free()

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
		if file:
			file.store_buffer(stashed[path])

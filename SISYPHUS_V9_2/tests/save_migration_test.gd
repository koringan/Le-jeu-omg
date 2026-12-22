extends SceneTree

# Test headless de la reprise des anciennes sauvegardes (V15.40).
# Fabrique de faux dossiers « app_userdata/Sisyphus - An Incremental Myth (Vxx) » dans
# user://migration_test/, vérifie le choix (la plus récente), la copie, et qu'une
# sauvegarde déjà présente n'est jamais écrasée. Ne touche à aucune vraie sauvegarde.
# Lancement : godot --headless --path SISYPHUS_V9_2 -s res://tests/save_migration_test.gd

const SaveMigration = preload("res://scripts/save_migration.gd")
const BASE := "user://migration_test"

var failures: Array[String] = []

func _initialize() -> void:
	_expect(ProjectSettings.get_setting("application/config/use_custom_user_dir", false) == true, "user:// doit être un dossier fixe")
	# PROTOTYPE chantier libre : dossier à part pour ne jamais toucher la vraie partie (à remettre à « Sisyphus » sur main).
	_expect(str(ProjectSettings.get_setting("application/config/custom_user_dir_name", "")) == "Sisyphus_Chantier", "nom du dossier fixe du prototype : Sisyphus_Chantier")
	_expect(not str(ProjectSettings.globalize_path("user://")).contains("V15"), "user:// ne contient plus de numéro de version")
	_clean()
	var root_abs := ProjectSettings.globalize_path(BASE + "/app_userdata")
	_write(root_abs + "/Sisyphus - An Incremental Myth (V10.48)/sisyphus_save.json", {"distance_m": 9000.0, "saved_at": 1000})
	_write(root_abs + "/Sisyphus - An Incremental Myth (V15.25)/sisyphus_save.json", {"distance_m": 600.0, "summit_count": 1, "saved_at": 5000})
	_write(root_abs + "/Sisyphus - An Incremental Myth (V15.39)/sisyphus_save.json", {"distance_m": 20.0, "saved_at": 0})
	_write_text(root_abs + "/Sisyphus - An Incremental Myth (V15.30)/sisyphus_save.json", "{pas du json")
	_write(root_abs + "/Autre jeu/sisyphus_save.json", {"distance_m": 1.0, "saved_at": 99999})
	var best := SaveMigration.find_best([root_abs])
	_expect(best.contains("(V15.25)"), "choisit la plus récente (V15.25), pas la plus longue ni un autre jeu : " + best)

	var target := BASE + "/new/sisyphus_save.json"
	var imported := SaveMigration.import_legacy(target, [root_abs])
	_expect(imported.contains("(V15.25)"), "importe V15.25")
	var score := SaveMigration.score_of(ProjectSettings.globalize_path(target))
	_expect(not score.is_empty() and is_equal_approx(float(score[1]), 600.0), "la copie contient la partie à 600 m")
	_expect(FileAccess.file_exists(root_abs + "/Sisyphus - An Incremental Myth (V15.25)/sisyphus_save.json"), "l'original reste en place")

	# Sauvegarde déjà présente : rien n'est écrasé.
	_write(ProjectSettings.globalize_path(target), {"distance_m": 42.0, "saved_at": 1})
	_expect(SaveMigration.import_legacy(target, [root_abs]) == "", "ne remplace jamais une sauvegarde existante")
	_expect(is_equal_approx(float(SaveMigration.score_of(ProjectSettings.globalize_path(target))[1]), 42.0), "sauvegarde existante intacte")

	# Aucun ancien dossier : rien à faire.
	_expect(SaveMigration.find_best([ProjectSettings.globalize_path(BASE + "/vide")]) == "", "aucun ancien dossier : rien")
	_clean()
	if failures.is_empty():
		print("SAVE_MIGRATION_TEST_OK")
		quit(0)
	else:
		for f in failures:
			printerr("SAVE_MIGRATION_TEST_FAIL: " + f)
		quit(1)

func _write(path: String, data: Dictionary) -> void:
	_write_text(path, JSON.stringify(data))

func _write_text(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()

func _clean() -> void:
	_remove_tree(ProjectSettings.globalize_path(BASE))

func _remove_tree(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	for f in dir.get_files():
		DirAccess.remove_absolute(path.path_join(f))
	for d in dir.get_directories():
		_remove_tree(path.path_join(d))
	DirAccess.remove_absolute(path)

func _expect(cond: bool, label: String) -> void:
	if not cond:
		failures.append(label)

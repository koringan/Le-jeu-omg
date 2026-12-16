extends RefCounted

# V15.40 — Sauvegarde dans un dossier fixe.
# Jusqu'à V15.39, user:// dépendait de config/name, qui contient le numéro de version :
# chaque version écrivait dans %APPDATA%\Godot\app_userdata\Sisyphus - An Incremental Myth (V15.xx)\
# et repartait d'une partie vide. Désormais user:// est fixe (application/config/custom_user_dir_name).
# Au premier lancement sans sauvegarde, on COPIE (sans rien effacer) la meilleure sauvegarde
# trouvée dans les anciens dossiers versionnés : la plus récente (saved_at), à égalité
# la plus avancée. (Les très vieilles versions V10 avaient d'autres distances : la
# plus récente est la vraie partie en cours.)

const SAVE_NAME := "sisyphus_save.json"
const LEGACY_PREFIX := "Sisyphus - An Incremental Myth"

# Dossiers où Godot rangeait les anciennes sauvegardes (app_userdata/<config/name>).
static func legacy_roots() -> Array[String]:
	var roots: Array[String] = []
	var data_dir := OS.get_data_dir()
	if data_dir == "":
		return roots
	# Windows : %APPDATA%\Godot\app_userdata ; Linux : ~/.local/share/godot/app_userdata ; macOS : ~/Library/Application Support/Godot/app_userdata
	for godot_dir in ["Godot", "godot"]:
		var root := data_dir.path_join(godot_dir).path_join("app_userdata")
		if DirAccess.dir_exists_absolute(root) and not roots.has(root):
			roots.append(root)
	return roots

# Score d'une sauvegarde : [saved_at, distance, sommets] ; plus grand = préférée. Vide si illisible.
static func score_of(path: String) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return []
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return []
	var data: Dictionary = json.data
	return [int(data.get("saved_at", 0)), float(data.get("distance_m", 0.0)), int(data.get("summit_count", 0))]

static func _better(a: Array, b: Array) -> bool:
	if b.is_empty():
		return true
	for i in range(a.size()):
		if a[i] != b[i]:
			return a[i] > b[i]
	return false

# Cherche la meilleure sauvegarde dans les sous-dossiers « Sisyphus - An Incremental Myth* » des racines.
static func find_best(roots: Array) -> String:
	var best_path := ""
	var best_score: Array = []
	for root in roots:
		var dir := DirAccess.open(str(root))
		if dir == null:
			continue
		for sub in dir.get_directories():
			if not sub.begins_with(LEGACY_PREFIX):
				continue
			var folder := str(root).path_join(sub)
			for candidate in [folder.path_join(SAVE_NAME), folder.path_join(SAVE_NAME + ".bak")]:
				var score := score_of(candidate)
				if not score.is_empty() and _better(score, best_score):
					best_score = score
					best_path = candidate
	return best_path

# Copie la meilleure ancienne sauvegarde vers target_path si aucune sauvegarde n'existe encore.
# Renvoie le chemin importé, ou "" si rien n'a été fait.
static func import_legacy(target_path: String, roots: Array = []) -> String:
	if FileAccess.file_exists(target_path) or FileAccess.file_exists(target_path + ".bak"):
		return ""
	var search := roots if not roots.is_empty() else legacy_roots()
	var source := find_best(search)
	if source == "":
		return ""
	var target_abs := ProjectSettings.globalize_path(target_path)
	DirAccess.make_dir_recursive_absolute(target_abs.get_base_dir())
	if DirAccess.copy_absolute(source, target_abs) != OK:
		return ""
	return source

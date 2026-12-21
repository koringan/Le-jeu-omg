extends SceneTree

# Test headless des Chants de Corinthe (lore.gd, V15.52) : seuils, ordre,
# partie ancienne reconnue en silence, moments d'affichage, sauvegarde.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/lore_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]
const Lore = preload("res://scripts/lore.gd")
const Feats = preload("res://scripts/feats.gd")
const Fates = preload("res://scripts/fates.gd")
const Guardians = preload("res://scripts/guardians.gd")
const Omens = preload("res://scripts/omens.gd")

var failures: Array[String] = []
var stashed := {}
var game
var frame := 0
var stage := 0

func _process(_delta: float) -> bool:
	frame += 1
	if frame == 1:
		_stash_player_saves()
		_check_rules()
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
		game.tutorial_panel.visible = false
		return false
	if stage == 0 and frame >= 3:
		_check_old_save()
		_check_reveal_moments()
		_check_save()
		var registre := "\n".join(game.rites.registre_lines())
		_expect(registre.contains("LES DIEUX ET LEURS RANCUNES") and registre.contains("LES GARDIENS DU CHEMIN"), "rancunes et gardiens dans le Registre")
		_expect(registre.contains(Lore.grudge("thanatos")), "la rancune de Thanatos est lisible")
		# Relecture (V15.70) : le tutoriel parle des touches actuelles, plus de la barre de cadence.
		var tuto := _labels_text(game.tutorial_panel)
		_expect(tuto.contains("Z ou ESPACE") and tuto.contains("Chants de Corinthe"), "tutoriel relu (touches et Chants)")
		_expect(not tuto.contains("aiguille") and not tuto.contains("dans l’or"), "le tutoriel ne parle plus de la barre de cadence")
		stage = 1
		return false
	if stage == 1:
		_restore_player_saves()
		if failures.is_empty():
			print("LORE_TEST_OK")
			quit(0)
		else:
			for failure in failures:
				printerr("LORE_TEST_FAIL: " + failure)
			quit(1)
		stage = 2
	return false

func _check_rules() -> void:
	_expect(Lore.CHANTS.size() == 17, "17 Chants attendus (%d)" % Lore.CHANTS.size())
	var keys := {}
	var stats_known := ["record", "summits", "fates", "guardians", "cries", "vows_kept", "own_fall"]
	for chant in Lore.CHANTS:
		_expect(not keys.has(str(chant.key)), "clé de Chant en double : %s" % chant.key)
		keys[str(chant.key)] = true
		_expect(stats_known.has(str(chant.stat)), "mesure inconnue pour %s : %s" % [chant.key, chant.stat])
		_expect(str(chant.text).length() <= 160, "Chant trop long pour le cartouche : %s" % chant.key)
	var fresh := Lore.newly_earned([], {"record": 1200.0, "summits": 1.0})
	_expect(_same(fresh, ["exil", "source", "sommet", "chaines"]), "Chants d'un record de 1 200 m et d'un sommet (obtenu %s)" % str(fresh))
	_expect(Lore.newly_earned(["exil", "source"], {"record": 600.0}).is_empty(), "rien de neuf quand les Chants sont déjà gravés")
	var bored := Lore.newly_earned([], {"fates": 25.0})
	_expect(bored.has("permission") and not bored.has("a_lui"), "25 rangs brisés ne suffisent plus : le dernier Chant attend la dernière chute (V15.59)")
	var end := Lore.newly_earned([], {"fates": 25.0, "own_fall": 1.0})
	_expect(end.has("a_lui"), "la chute poussée par Sisyphe lui-même grave le dernier Chant")
	_expect(Lore.sanitize(null).is_empty() and Lore.sanitize({"a": 1}).is_empty() and Lore.sanitize("exil").is_empty(), "types inattendus = aucun Chant")
	_expect(_same(Lore.sanitize(["source", "inconnu", "exil", "exil"]), ["exil", "source"]), "clés inconnues et doublons ignorés, ordre des Chants")
	_expect(Lore.banner_text("exil").begins_with("CHANT DE CORINTHE"), "texte du cartouche")
	_expect(Lore.banner_text("inconnu") == "", "Chant inconnu : rien à afficher")
	for god in Fates.GODS.keys():
		_expect(Lore.grudge(god) != "", "rancune manquante pour %s" % god)
	for omen in Omens.ORDER:
		_expect(Lore.offering_line(str(Omens.OMENS[omen].god)) != "", "offrande sans voix : %s" % omen)
	for key in Guardians.ORDER:
		_expect(Lore.guardian_line(key) != "", "ligne manquante pour le gardien %s" % key)

# Partie ancienne (sans clé "chants") : les Chants mérités sont reconnus sans cartouche.
func _check_old_save() -> void:
	var rites = game.rites
	rites.load_from({"vow": "", "feats": []})
	_expect(rites.chants_done.is_empty(), "une sauvegarde sans Chants charge une liste vide")
	game.distance_m = 1600.0
	game.summit_count = 3
	rites.check_chants(false)
	_expect(rites.chants_done.has("merope") and rites.chants_done.has("seuil"), "Chants déjà mérités reconnus")
	_expect(rites.chants_pending.is_empty(), "aucun cartouche pour une partie ancienne")
	_expect(not game.hud_reveal.chant_visible(), "rien d'affiché au chargement")

func _check_reveal_moments() -> void:
	var rites = game.rites
	# Un sommet de plus : Chant gagné pendant la chute, jamais affiché pendant la chute.
	game.summit_count = 5
	game.ascent_phase = "fall"
	rites._update_chant_reveal(0.1, false)
	rites.check_chants(true)
	_expect(_same(rites.chants_pending, ["hermes"]), "Hermès attend son moment (obtenu %s)" % str(rites.chants_pending))
	rites._update_chant_reveal(0.1, false)
	_expect(not game.hud_reveal.chant_visible(), "pas de Chant pendant la chute")
	# Redescente : rien avant la dernière paire de stèles (76 %).
	game.ascent_phase = "descent"
	game.descent_from_z = -100.0
	game.descent_to_z = 0.0
	game.descent_z = -40.0
	rites._update_chant_reveal(0.1, false)
	_expect(not game.hud_reveal.chant_visible(), "pas de Chant pendant les stèles")
	game.descent_z = -22.0
	rites._update_chant_reveal(0.1, false)
	_expect(game.hud_reveal.chant_visible(), "Chant après la dernière paire de stèles")
	_expect(rites.chants_pending.is_empty(), "le Chant quitte la file")
	# Un seul Chant par cycle, même s'il en reste.
	rites.chants_pending.append("cri")
	game.hud_reveal._chant_timer = 0.0
	game.hud_reveal._chant_label.visible = false
	game.ascent_phase = "climb"
	rites._update_chant_reveal(0.1, false)
	_expect(not game.hud_reveal.chant_visible(), "un seul Chant par cycle")
	# Redescente trop courte à 76 % : le Chant attend l'aube, avant le premier coup.
	game.ascent_phase = "fall"
	rites._update_chant_reveal(0.1, false)
	game.ascent_phase = "descent"
	game.descent_from_z = -10.0
	game.descent_to_z = 0.0
	game.descent_z = -1.0
	rites._update_chant_reveal(0.1, false)
	_expect(not game.hud_reveal.chant_visible(), "redescente trop courte : pas de Chant à la fin")
	game.ascent_phase = "climb"
	game.active_push = false
	rites._update_chant_reveal(0.1, true)
	_expect(not game.hud_reveal.chant_visible(), "pas de Chant pendant un panneau (vœu de repli)")
	rites._update_chant_reveal(0.1, false)
	_expect(game.hud_reveal.chant_visible(), "Chant à l'aube, avant le premier coup")
	game.hud_reveal._chant_timer = 0.0
	game.hud_reveal._chant_label.visible = false

func _check_save() -> void:
	game.rites.chants_pending.clear()
	game.rites.chants_pending.append("cri")
	if not game.rites.chants_done.has("cri"):
		game.rites.chants_done.append("cri")
	game._save_game()
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var data = JSON.parse_string(file.get_as_text())
	file.close()
	_expect(typeof(data) == TYPE_DICTIONARY and data.has("rites"), "la sauvegarde doit contenir les rites")
	var other = load("res://scripts/ascent_rites.gd").new()
	other.load_from(data.get("rites", {}))
	_expect(other.chants_done.size() == game.rites.chants_done.size(), "Chants restaurés")
	_expect(_same(other.chants_pending, ["cri"]), "Chant en attente restauré")
	_expect(other.feats_done.size() == game.rites.feats_done.size(), "exploits intacts")
	# Valeurs abîmées : vides, sans erreur.
	other.load_from({"chants": "exil", "chants_pending": {"x": 1}})
	_expect(other.chants_done.is_empty() and other.chants_pending.is_empty(), "types inattendus ignorés")
	other.load_from({"chants": ["exil"], "chants_pending": ["source"]})
	_expect(other.chants_pending.is_empty(), "un Chant en attente non gravé est ignoré")
	other.load_from({})
	other.load_from(null)
	other.free()

func _labels_text(node: Node) -> String:
	var text := ""
	if node is Label:
		text += (node as Label).text
	for child in node.get_children():
		text += _labels_text(child)
	return text

func _same(a: Array, b: Array) -> bool:
	return str(a) == str(b)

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

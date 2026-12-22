extends SceneTree

# V15.52 — Robustesse : de vraies sauvegardes écrites par V15.25, V15.32 et V15.42
# (tests/fixtures/, produites par ces versions) se chargent sur la version actuelle,
# passent toutes les migrations (savoir fondu en Foi, nœuds fusionnés, variantes
# d'outils, clés optionnelles absentes), jouent quelques secondes sans erreur, puis
# se resauvegardent et se rechargent à l'identique.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/legacy_saves_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]
const FIXTURES := ["save_v15_25", "save_v15_32", "save_v15_42", "save_v15_42_bored", "save_v15_42_finie_bored", "save_v15_75", "save_v15_75_gardiens", "save_v15_75_30km"]
const Progression = preload("res://scripts/progression.gd")
const Guardians = preload("res://scripts/guardians.gd")

var failures: Array[String] = []
var stashed := {}
var game
var index := -1
var frames := 0
var old: Dictionary = {}

func _initialize() -> void:
	for path in SAVE_FILES:
		if FileAccess.file_exists(path):
			stashed[path] = FileAccess.get_file_as_bytes(path)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _process(_delta: float) -> bool:
	if game == null:
		index += 1
		if index >= FIXTURES.size():
			_finish()
			return true
		_load_fixture(FIXTURES[index])
		frames = 0
		return false
	frames += 1
	var bored: bool = FIXTURES[index].ends_with("_bored")
	game.active_push = not bored
	if game.event_panel.visible:
		game.event_panel.visible = false
	# V15.59 : partie déjà terminée (gods_bored) sans la clé own_fall → la scène attend au sommet suivant.
	if bored and frames == 90:
		game.boulder.global_position.z = game.BOULDER_START_Z - (game.current_summit_m() + 0.3) * game.WORLD_Z_PER_METER
		game.boulder.linear_velocity = Vector3.ZERO
	if frames == 180:
		_check(FIXTURES[index])
		game.queue_free()
		game = null
	return false

func _load_fixture(name: String) -> void:
	for path in SAVE_FILES:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	var text := FileAccess.get_file_as_string("res://tests/fixtures/%s.json" % name.trim_suffix("_bored").trim_suffix("_finie").trim_suffix("_gardiens").trim_suffix("_30km"))
	old = JSON.parse_string(text)
	if name.ends_with("_bored"):
		var ranks := {}
		for god in ["zeus", "hera", "hades", "hermes", "thanatos"]:
			ranks[god] = 5
		old["fate_ranks"] = ranks
		old["gods_bored"] = true
		old.erase("own_fall")
		# Partie qui a déjà poussé son rocher : la cinématique de fin ne se joue pas seule.
		if name.contains("_finie"):
			old["own_fall"] = true
		text = JSON.stringify(old)
	if name.ends_with("_30km"):
		# Chantier libre : une partie V16.24 à 30 km (10 sommets, gestes V16.12 en cours) se charge
		# sans perte ; tous ses cols sont dégagés, les clés de gestes sont lues puis ignorées.
		old["distance_m"] = 30000.0
		old["summit_count"] = 10
		old["tools"] = {"mains": 3, "pieds": 2, "levier": 2, "harnais": 4}
		old["tool_cooldowns"] = {"mains": 45.0, "pieds": 0.0, "levier": 12.5, "harnais": 200.0}
		old["tool_auto"] = {"harnais": true}
		text = JSON.stringify(old)
	if name.ends_with("_gardiens"):
		# Les Jalons : une partie à 10 km qui a battu Atlas, Cerbère et Athéna (anciennes portes
		# 3 / 6 / 9 km) ne refait aucun combat, même si leurs portes passent à 25 et 56 km.
		old["distance_m"] = 10000.0
		old["guardian_trials_claimed"] = ["atlas", "cerberus", "athena"]
		text = JSON.stringify(old)
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.tutorial_panel.visible = false
	game.cadence_autoplay = not name.ends_with("_bored")

func _check(name: String) -> void:
	var tag := name + " : "
	if name.ends_with("_bored"):
		if name.contains("_finie"):
			_expect(game.gods_bored and game.own_fall and not game.ending.active, tag + "fin déjà vue : la cinématique ne rejoue pas")
		else:
			_expect(game.gods_bored and not game.own_fall and game.ending.active, tag + "partie terminée sans own_fall : la cinématique de fin joue")
		_expect(game.ascent_phase == "summit_wait", tag + "au sommet suivant, le rocher attend Sisyphe (%s)" % game.ascent_phase)
	_expect(absf(game.distance_m - float(old.distance_m)) < 0.5, tag + "record perdu (%.0f / %.0f)" % [game.distance_m, float(old.distance_m)])
	_expect(int(game.summit_count) >= int(old.get("summit_count", 0)), tag + "sommets perdus")
	var faith_floor := float(old.effort) + float(old.get("knowledge", 0.0)) * float(game.KNOWLEDGE_TO_FAITH) - 1.0
	_expect(game.effort >= faith_floor, tag + "Foi perdue (%.0f < %.0f)" % [game.effort, faith_floor])
	_expect(is_zero_approx(game.knowledge), tag + "le savoir doit être fondu en Foi")
	_expect(game.stone_fragments >= int(old.stone_fragments), tag + "éclats perdus")
	_expect(game.revolt >= int(old.get("revolt", 0)), tag + "Révolte perdue")
	for key in Progression.LEGACY_NODES.keys():
		_expect(int(game.upgrade_levels[key]) == 0, tag + "%s doit être converti" % key)
	_expect(int(game.upgrade_levels.atelier) > 0 and int(game.upgrade_levels.machinerie) > 0, tag + "nœuds fusionnés rachetés")
	# Rangs gardés (jamais perdus). L'Obstination peut monter : les Fidèles (V15.72) la rachètent
	# avec la Foi gagnée hors ligne depuis la création de la fixture.
	for key in ["obstination", "arms", "priere"]:
		var kept: bool = int(game.upgrade_levels[key]) >= int(old.upgrade_levels.get(key, 0)) if key == "obstination" else int(game.upgrade_levels[key]) == int(old.upgrade_levels.get(key, 0))
		_expect(kept, tag + "rang de %s changé" % key)
	for slot in old.tools.keys():
		_expect(int(game.tools[slot]) == int(old.tools[slot]), tag + "palier de %s perdu" % slot)
	if old.has("tool_variants"):
		# Sauvegarde récente (V15.75) : aucune conversion, tous les rangs, variantes et charges gardés à l'identique.
		for key in old.upgrade_levels.keys():
			if Progression.NODES.has(key) and key != "obstination":
				_expect(int(game.upgrade_levels[key]) == int(old.upgrade_levels[key]), tag + "rang de %s changé" % key)
		for slot in old.tool_variants.keys():
			_expect(str(game.tool_variants[slot]) == str(old.tool_variants[slot]), tag + "variante de %s changée" % slot)
		_expect(int(game.heroic.charges) == int(old.get("heroic_charges", 0)), tag + "charges héroïques perdues")
		_expect(int(game.fate_ranks.zeus) == int(old.fate_ranks.zeus), tag + "Fatalité de Zeus perdue")
	else:
		_expect(int(game.upgrade_levels.frappe) == 2 * int(old.tools.get("mains", 0)), tag + "mains anciennes → Coup juste gratuit")
	_expect(game.passive_power >= 0.18, tag + "force automatique invalide")
	# Apparition progressive de l'interface : une partie avancée (vétéran) voit tout.
	game.hud_reveal._apply_reveal()
	var tablet = game.hud_reveal.tablet
	var hidden_ui := []
	for id in tablet.tab_buttons.keys():
		if not (tablet.tab_buttons[id] as Control).visible:
			hidden_ui.append("onglet " + str(id))
	for key in ["faith", "fragments", "revolt", "record", "summit"]:
		if not (tablet._bar_labels[key] as Control).visible:
			hidden_ui.append("bandeau " + key)
	if not game.hud_reveal.is_revealed("purchase_bulk"):
		hidden_ui.append("achats ×10")
	print("LEGACY %s interface : sommets %d, cachés %s" % [name, game.summit_count, str(hidden_ui)])
	_expect(hidden_ui.is_empty(), tag + "vétéran : tout doit être visible (%s)" % str(hidden_ui))
	# Outils actifs : une sauvegarde sans tool_cooldowns ni tool_auto donne des gestes prêts et manuels.
	if name.ends_with("_30km"):
		_expect(game.pass_site.open_passes >= 10 and not game.pass_site.needs_work(11), tag + "cols dégagés jusqu'au record, aucun chantier imposé")
		_expect(int(game.summit_count) == 10 and game.distance_m >= 30000.0, tag + "record et sommets gardés")
		for slot in ["mains", "pieds", "levier", "harnais"]:
			_expect(int(game.tools.get(slot, 0)) == int(old.tools[slot]), tag + "outil %s gardé" % slot)
		_expect(not game.gestures.to_save().has("tool_cooldowns"), tag + "clés de gestes plus réécrites")
	for slot in ([] if name.ends_with("_30km") else ["mains", "pieds", "levier", "harnais"]):
		_expect(is_zero_approx(float(game.gestures.cooldowns[slot])) and not bool(game.gestures.auto[slot]), tag + "geste %s : prêt et manuel" % slot)
	# Les Jalons : la victoire est gardée par gardien, jamais recalculée par hauteur.
	for key in old.get("guardian_trials_claimed", []):
		_expect(game.guardian_trials_claimed.has(str(key)), tag + "gardien vaincu %s oublié" % str(key))
	var next_gate: Dictionary = Guardians.next_gate(game.guardian_trials_claimed, game.climb_position_m())
	if name.ends_with("_gardiens"):
		_expect(game.encounter == null, tag + "aucun combat à refaire")
		_expect(str(next_gate.get("key", "")) == "hades" and float(next_gate.get("gate", 0.0)) == 104000.0, tag + "seul Hadès reste, à 104 km (%s)" % str(next_gate))
	elif old.get("guardian_trials_claimed", []).is_empty():
		_expect(str(next_gate.get("key", "")) == "atlas", tag + "Atlas reste à prendre")
	# Alléger l'écran : Serments retirés de l'écran, exploits muets, Chronique dans le Registre.
	for claimed in old.get("milestones_claimed", []):
		_expect(game.milestone_claimed.has(int(claimed)), tag + "serment tenu %s oublié" % str(claimed))
	var old_feats: Array = old.get("rites", {}).get("feats_done", []) if typeof(old.get("rites", {})) == TYPE_DICTIONARY else []
	for feat in old_feats:
		_expect(game.rites.feats_done.has(str(feat)), tag + "exploit %s perdu" % str(feat))
	_expect(game.rites.feats_multiplier() >= 1.0 + 0.03 * old_feats.size() - 0.001, tag + "bonus de Foi des exploits perdu")
	game.hud_reveal._apply_reveal()
	_expect(not game.milestone_label.visible and not game.milestone_bar.visible, tag + "les Serments ne doivent plus s'afficher")
	_expect(not game.chronicle_button.visible, tag + "la Chronique passe dans le Registre : plus de bouton")
	if not game.chronicle_entries.is_empty():
		_expect(game.hud_reveal.registre_text().contains("CHRONIQUE"), tag + "la Chronique doit apparaître dans le Registre")
	# Resauvegarde puis rechargement : aucune seconde migration.
	game._save_game()
	var snapshot := {"effort": game.effort, "atelier": int(game.upgrade_levels.atelier), "frappe": int(game.upgrade_levels.frappe), "passive": game.passive_power, "fragments": game.stone_fragments}
	game.queue_free()
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	_expect(absf(game.effort - float(snapshot.effort)) <= maxf(1.0, float(snapshot.effort) * 0.001), tag + "Foi instable au rechargement")
	_expect(int(game.upgrade_levels.atelier) == int(snapshot.atelier) and int(game.upgrade_levels.frappe) == int(snapshot.frappe), tag + "seconde conversion au rechargement")
	_expect(absf(game.passive_power - float(snapshot.passive)) < 0.001 and game.stone_fragments >= int(snapshot.fragments), tag + "force ou éclats instables au rechargement")
	print("LEGACY %s OK · Foi %.0f · atelier %d · machinerie %d · frappe %d · force auto %.2f" % [name, game.effort, game.upgrade_levels.atelier, game.upgrade_levels.machinerie, game.upgrade_levels.frappe, game.passive_power])

func _finish() -> void:
	for path in SAVE_FILES:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for path in stashed.keys():
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file:
			file.store_buffer(stashed[path])
	if failures.is_empty():
		print("LEGACY_SAVES_TEST_OK")
		quit(0)
	else:
		for f in failures:
			printerr("LEGACY_SAVES_TEST_FAIL: " + f)
		quit(1)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

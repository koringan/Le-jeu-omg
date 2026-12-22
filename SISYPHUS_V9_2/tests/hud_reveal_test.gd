extends SceneTree

# Test headless de l'interface qui se dévoile (hud_reveal.gd) : éléments cachés
# au départ puis révélés, ligne d'objectif, Registre, Chronique et chiffres de Foi.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/hud_reveal_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]

var failures: Array[String] = []
var stashed := {}
var game
var frame := 0

func _initialize() -> void:
	_stash_player_saves()
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	if is_instance_valid(game.tutorial_panel):
		game.tutorial_panel.visible = false

func _process(_delta: float) -> bool:
	frame += 1
	if frame == 3:
		_check_fresh_start()
		game.distance_m = 3020.0
		game.effort = 50.0
		game.stone_fragments = 2
		game.upgrade_levels["obstination"] = 9
		game.summit_count = 2
	elif frame == 4:
		game.upgrade_levels["obstination"] = 10
	elif frame == 60:
		_check_revealed()
		_finish()
		return true
	return false

func _check_fresh_start() -> void:
	var hud = game.hud_reveal
	_expect(is_instance_valid(hud), "le HUD qui se dévoile doit exister")
	_expect(not hud.is_revealed("exchange"), "l'autel d'échange doit être caché au départ")
	_expect(not hud.is_revealed("heroic"), "la poussée héroïque doit être cachée au départ")
	_expect(not hud.is_revealed("registre"), "le Registre doit être caché avant le premier achat")
	_expect(hud.objective_text().contains("Pousse"), "l'objectif de départ doit inviter à pousser")
	_expect(not hud.stats_text().contains("Savoir"), "le savoir ne doit pas s'afficher au départ")

func _check_revealed() -> void:
	var hud = game.hud_reveal
	_expect(hud.is_revealed("exchange"), "l'autel doit apparaître à 2 500 m")
	_expect(game.conversion_status_label.visible, "le texte de l'autel doit être visible")
	_expect(hud.is_revealed("registre"), "le Registre doit apparaître au 2e sommet")
	# V15.36 : la poussée héroïque se déclenche par la série ×10, sans bouton.
	_expect(not game.heroic_burst_button.visible, "la poussée héroïque n'a plus de bouton")
	# HUD de montée en 3 lignes : en montée, position et Foi seulement ;
	# éclats et Révolte hors montée ; tout reste lisible au Registre.
	var phase_before: String = game.ascent_phase
	game.ascent_phase = "climb"
	game.stamina = game._max_stamina()
	game.exhausted = false
	hud._terrain_timer = 0.0
	hud._biome_effect_timer = 0.0
	hud._apply_reveal()
	var climb_text: String = hud.stats_text()
	_expect(not climb_text.contains("Éclats") and not climb_text.contains("Vitesse"), "en montée, ni éclats ni vitesse (%s)" % climb_text)
	_expect(climb_text.split("\n").size() <= 3, "en montée, le bloc de stats tient en 3 lignes au plus (%s)" % climb_text)
	_expect(not game.momentum_bar.visible and not game.biome_bar.visible, "plus de jauge d'élan ni de barre de biome")
	_expect(not game.push_status_label.visible and not game.biome_label.visible, "état de poussée et biome cachés en montée ordinaire")
	game.stamina = 0.0
	game.exhausted = true
	hud._apply_reveal()
	_expect(game.push_status_label.visible, "à bout de forces, l'état de poussée revient")
	game.exhausted = false
	game.stamina = game._max_stamina()
	_expect(hud.registre_text().contains("Vitesse") and hud.registre_text().contains("Éclats"), "le Registre garde toutes les stats")
	game.ascent_phase = "descent"
	_expect(hud.stats_text().contains("Éclats"), "les éclats doivent s'afficher hors montée")
	game.ascent_phase = phase_before
	_expect(hud.objective_text().begins_with("OBJECTIF"), "une ligne d'objectif doit être affichée (%s)" % hud.objective_text())
	# V15.78 : un seul but, stable tant qu'il n'est pas atteint.
	var first: String = hud.objective_text()
	var changes: int = hud.goal_changes
	for i in range(30):
		game.effort += 1.0
		hud.objective_text()
	_expect(hud.goal_changes == changes, "le but ne change pas tant qu'il n'est pas atteint (%d changements)" % (hud.goal_changes - changes))
	if str(hud._goal.kind) == "buy":
		game.upgrade_levels[str(hud._goal.key)] = int(game.upgrade_levels[str(hud._goal.key)]) + 1
		hud.objective_text()
		_expect(hud.goal_changes == changes + 1 and str(hud._goal.kind) == "summit", "achat fait : le but passe au sommet (%s)" % first)
	# V15.78 : la Forge et les constructions restent cachées tant qu'elles ne servent pas.
	game.stone_fragments = 0
	game.effort = 0.0
	for ref_key in game.construction_button_refs.keys():
		var button = game.construction_button_refs[ref_key]
		if not hud._owned(str(ref_key)) and not hud._useful_seen.has(str(button.get_instance_id())):
			_expect(not button.visible, "construction inutilisable cachée (%s)" % ref_key)
	var registre: String = hud.registre_text()
	_expect(registre.contains("Obstination") and registre.contains("FOI SANS POUSSER"), "le Registre doit détailler la Foi")
	var joined := "\n".join(game.chronicle_entries)
	_expect(joined.contains("Obstination rang 10"), "le palier ×2 doit être écrit dans la Chronique")
	_expect(joined.contains("3000 mètres"), "le record d'altitude doit être écrit dans la Chronique")
	_expect(hud._banner_label.visible, "le palier ×2 doit afficher une bannière")

func _finish() -> void:
	if is_instance_valid(game):
		game.queue_free()
	_restore_player_saves()
	if failures.is_empty():
		print("HUD_REVEAL_TEST_OK")
		quit(0)
	else:
		for failure in failures:
			printerr("HUD_REVEAL_TEST_FAIL: " + failure)
		quit(1)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

func _stash_player_saves() -> void:
	for path in SAVE_FILES:
		if FileAccess.file_exists(path):
			stashed[path] = FileAccess.get_file_as_string(path)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _restore_player_saves() -> void:
	for path in SAVE_FILES:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for path in stashed.keys():
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file != null:
			file.store_string(stashed[path])
			file.close()

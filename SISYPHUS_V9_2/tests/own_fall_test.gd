extends SceneTree

# V15.59 — La dernière chute est la sienne.
# Les dieux partis (cinq Fatalités brisées), le rocher reste au sommet : rien ne
# bouge tant que Sisyphe ne frappe pas. Un coup d'Espace le fait rouler ; la scène
# n'est jouée qu'une fois (clé own_fall), puis chaque sommet attend le joueur.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/own_fall_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]
const Lore = preload("res://scripts/lore.gd")

var failures: Array[String] = []
var stashed := {}
var game
var frames := 0
var stamina_at_wait := 0.0
var summits_at_wait := 0

func _initialize() -> void:
	for path in SAVE_FILES:
		if FileAccess.file_exists(path):
			stashed[path] = FileAccess.get_file_as_bytes(path)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _process(_delta: float) -> bool:
	if game == null:
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
		game.tutorial_panel.visible = false
		return false
	frames += 1
	if is_instance_valid(game.event_panel):
		game.event_panel.visible = false
	match frames:
		20:
			# Avant la fin : un sommet fait toujours choir le rocher par les dieux.
			_to_summit()
		40:
			_expect(game.ascent_phase == "fall" and not game.player_fall, "avant l'Ennui des dieux, les dieux font choir le rocher (%s)" % game.ascent_phase)
			game._end_descent()
			for god in game.fate_ranks.keys():
				game.fate_ranks[god] = 4
			game.revolt = 100000
			for god in game.fate_ranks.keys():
				game._break_fate(god)
			_expect(game.gods_bored and not game.own_fall, "cinq Fatalités brisées : les dieux se lassent, la scène reste à jouer")
		50:
			_to_summit()
		60:
			_expect(game.ascent_phase == "summit_wait", "les dieux partis, le rocher attend au sommet (%s)" % game.ascent_phase)
			stamina_at_wait = game.stamina
			summits_at_wait = game.summit_count
		300:
			# 4 s d'attente : rien ne tombe, rien ne s'use.
			_expect(game.ascent_phase == "summit_wait", "sans coup, le rocher reste au sommet")
			_expect(game.summit_count == summits_at_wait, "aucun sommet compté pendant l'attente")
			_expect(game.stamina >= stamina_at_wait - 0.01, "l'endurance ne s'use pas pendant l'attente")
			_expect(not Lore.newly_earned([], game.rites.stats()).has("a_lui"), "le dernier Chant attend la dernière chute")
			# La cinématique (ending_scene.gd) tient la scène jusqu'au choix du joueur (plan 4).
			_expect(game.ending.active, "la cinématique de fin joue au premier sommet sans les dieux")
			game._heave()
			_expect(game.ascent_phase == "summit_wait", "avant le plan 4, un coup ne fait rien")
			game.ending.skip()
			game.ending.shove()
			_expect(game.ascent_phase == "fall" and game.player_fall, "un coup : Sisyphe pousse lui-même le rocher")
			_expect(game.own_fall, "la scène est marquée jouée")
			_expect(game.summit_count == summits_at_wait + 1, "le sommet compte une fois")
			_expect(game.guardian_banner_label.text == "LE ROCHER EST À LUI", "bandeau de fin (%s)" % game.guardian_banner_label.text)
			game._save_game()
			var parsed = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
			_expect(parsed is Dictionary and bool(parsed.get("own_fall", false)), "own_fall sauvegardé")
			game.ending.finish()
			_expect(not game.player_fall, "fin de la redescente : retour à la montée")
		320:
			_to_summit()
		340:
			_expect(game.ascent_phase == "summit_wait", "partie libre : chaque sommet attend le joueur (%s)" % game.ascent_phase)
			_expect(not game.ending.active, "la cinématique ne se rejoue pas seule")
			_expect(game.cadence_gauge.visible and game.cadence_label.text.begins_with("Z / ESPACE"), "la plaque invite à pousser (Z / ESPACE)")
			var banner: String = game.guardian_banner_label.text
			game._heave()
			_expect(game.ascent_phase == "fall" and game.guardian_banner_label.text.contains("SISYPHE LAISSE ROULER"), "partie libre : bandeau sans les dieux (%s)" % game.guardian_banner_label.text)
			_expect(not banner.contains("DIEUX FONT CHOIR"), "plus jamais « les dieux font choir »")
			_finish()
	return false

func _to_summit() -> void:
	game.boulder.freeze = false
	game.boulder.global_position.z = game.BOULDER_START_Z - (game.current_summit_m() + 0.3) * game.WORLD_Z_PER_METER
	game.boulder.linear_velocity = Vector3.ZERO

func _finish() -> void:
	if is_instance_valid(game):
		game.queue_free()
	for path in SAVE_FILES:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for path in stashed.keys():
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file:
			file.store_buffer(stashed[path])
	if failures.is_empty():
		print("OWN_FALL_TEST_OK")
		quit(0)
	else:
		for f in failures:
			printerr("OWN_FALL_TEST_FAIL: " + f)
		quit(1)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

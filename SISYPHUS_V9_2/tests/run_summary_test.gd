extends SceneTree

# V16.33 — Bilan de la montée : à la redescente, un cartouche dit ce que la montée a
# rapporté et combien d'achats sont prêts ; l'Arbre s'ouvre s'il y en a, et se
# referme à la reprise. Sans achat possible, la tablette reste fermée.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/run_summary_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]

var failures: Array[String] = []
var game
var summary
var step := 0
var timer := 0.0
var stashed := {}
var round := 0
var settle := 0.0
var buy_pending := false
var buy_shards := 0
var buy_chron := 0

func _process(delta: float) -> bool:
	match step:
		0:
			_stash_player_saves()
			game = load("res://scenes/main.tscn").instantiate()
			root.add_child(game)
			game.pass_site.open_passes = 99
			game.tutorial_panel.visible = false
			game.cadence_autoplay = false
			summary = game.find_child("RunSummary", true, false)
			_expect(summary != null, "le bilan existe")
			if summary == null:
				step = 9
				return false
			_expect(not summary.visible, "pas de bilan pendant la montée")
			# Première montée : assez de Foi pour acheter.
			game.effort = 1.0e6
			# La tablette est ouverte par défaut sur PC : on la replie pour voir le bilan l'ouvrir.
			game.progression_collapsed = true
			_climb_to(595.0)
			step = 1
		1:
			timer += delta
			_push()
			if game.ascent_phase == "descent":
				settle += delta
			if settle > 0.25:
				settle = 0.0
				_expect(summary.visible, "le bilan s'affiche à la redescente")
				_expect(summary.title_label.text.contains("MONTÉE"), "titre du bilan")
				_expect(summary.last_text.contains("Foi gagnée"), "Foi de la montée affichée")
				_expect(summary.last_text.contains("Révolte +"), "Révolte gagnée affichée")
				_expect(summary.ready_count > 0 and summary.last_text.contains("PRÊT"), "achats prêts annoncés (%d)" % summary.ready_count)
				_expect(summary.ready_count == summary.affordable_count(), "le compte suit l'Arbre")
				_expect(summary.opened_tablet and summary._tablet().is_open(), "l'Arbre s'ouvre à la redescente")
				_expect(str(summary._tablet().current) == "arbre", "c'est l'onglet de l'Arbre")
				# V16.35 : « Tout acheter » (B) dépense la Foi rang par rang, jamais les éclats.
				_expect(summary.buy_button.visible, "bouton Tout acheter visible")
				var shards: int = game.stone_fragments
				var chron: int = game.chronicle_entries.size()
				var ev := InputEventKey.new()
				ev.keycode = KEY_B
				ev.physical_keycode = KEY_B
				ev.pressed = true
				Input.parse_input_event(ev)
				buy_pending = true
				buy_shards = shards
				buy_chron = chron
				timer = 0.0
				step = 2
			elif timer > 40.0:
				failures.append("redescente non atteinte (1)")
				step = 9
		2:
			timer += delta
			if buy_pending:
				buy_pending = false
				_expect(summary.last_bought > 0, "B achète des rangs (%d)" % summary.last_bought)
				_expect(summary.foi_ready_count() == 0, "plus aucun achat de Foi payable après B")
				_expect(game.stone_fragments == buy_shards, "les éclats ne sont pas dépensés")
				_expect(game.chronicle_entries.size() <= buy_chron + 1 and str(game.chronicle_entries[-1]).contains("Tout acheté"), "une seule ligne de Chronique")
				_expect(not summary.buy_button.visible, "bouton caché quand rien n'est payable")
				_expect(summary.buy_all() == 0, "un second appel n'achète rien")
			if game.ascent_phase == "climb":
				settle += delta
			if settle > 0.25:
				settle = 0.0
				_expect(not summary.visible, "le bilan disparaît à la reprise")
				_expect(not summary._tablet().is_open(), "la tablette ouverte par le bilan se referme")
				# Deuxième montée : plus rien à payer, la tablette reste fermée.
				game.effort = 0.0
				game.stone_fragments = 0
				_climb_to(995.0)
				timer = 0.0
				step = 3
			elif timer > 60.0:
				failures.append("reprise non atteinte")
				step = 9
		3:
			timer += delta
			_push()
			game.effort = 0.0
			if game.ascent_phase == "descent":
				settle += delta
			if settle > 0.25:
				if summary.affordable_count() == 0:
					_expect(not summary.opened_tablet, "sans achat possible, la tablette reste fermée")
					_expect(summary.last_text.contains("Rien à acheter"), "le bilan le dit")
				_expect(summary.visible, "deuxième bilan affiché")
				step = 9
			elif timer > 60.0:
				failures.append("redescente non atteinte (2)")
				step = 9
		9:
			_restore_player_saves()
			if failures.is_empty():
				print("RUN_SUMMARY_TEST_OK")
				quit(0)
			else:
				for f in failures:
					printerr("RUN_SUMMARY_TEST_FAIL: " + f)
				quit(1)
			step = 10
	return false

func _push() -> void:
	if game.event_panel.visible:
		game.event_panel.visible = false
	game.stamina = 100000.0
	game.push_momentum = 100.0
	game.active_push = true
	game.cadence_autoplay = game.ascent_phase == "climb"

func _climb_to(distance: float) -> void:
	game.distance_m = maxf(float(game.distance_m), distance)
	var z: float = game.BOULDER_START_Z - distance * game.WORLD_Z_PER_METER
	game.boulder.global_position = Vector3(0.15, 0.6 + (1.0 - z) * game.CLIMB_SLOPE + 0.95, z)
	game.boulder.linear_velocity = Vector3.ZERO
	game.last_boulder_z = z
	game.boulder_peak_z = z
	game.cycle_peak_z = z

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
			file.close()

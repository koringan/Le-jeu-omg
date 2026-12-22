extends SceneTree

# Test headless des outils actifs (tool_gestures.gd) : un geste par outil de la Forge
# (touches 1 à 4), recharge, effets, automate des Fidèles au palier 4, sauvegarde optionnelle.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/tool_gestures_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]
const ToolGestures = preload("res://scripts/tool_gestures.gd")

var failures: Array[String] = []
var game
var step := 0
var frames := 0
var stashed := {}

func _process(_delta: float) -> bool:
	match step:
		0:
			for path in SAVE_FILES:
				if FileAccess.file_exists(path):
					stashed[path] = FileAccess.get_file_as_bytes(path)
					DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
			_check_rules()
			game = load("res://scenes/main.tscn").instantiate()
			root.add_child(game)
			game.tutorial_panel.visible = false
			step = 1
		1:
			frames += 1
			if frames < 30:
				return false
			if game.event_panel.visible:
				game.event_panel.visible = false
			_check_in_game()
			step = 2
			frames = 0
		2:
			# Rechargement : recharges et automates gardés.
			frames += 1
			if frames == 5:
				game._save_game()
				game.queue_free()
				game = load("res://scenes/main.tscn").instantiate()
				root.add_child(game)
				game.tutorial_panel.visible = false
			if frames == 30:
				var g = game.gestures
				_expect(g.cooldowns.mains > 60.0, "la recharge de Briser doit survivre au rechargement (%.0f)" % g.cooldowns.mains)
				_expect(bool(g.auto.harnais), "« confié aux Fidèles » doit survivre au rechargement")
				_expect(not bool(g.auto.mains), "un outil non confié reste manuel")
				step = 9
		9:
			if is_instance_valid(game):
				game.queue_free()
			for path in SAVE_FILES:
				if FileAccess.file_exists(path):
					DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
			for path in stashed.keys():
				var file := FileAccess.open(path, FileAccess.WRITE)
				if file:
					file.store_buffer(stashed[path])
					file.close()
			if failures.is_empty():
				print("TOOL_GESTURES_TEST_OK")
				quit(0)
			else:
				for failure in failures:
					printerr("TOOL_GESTURES_TEST_FAIL: " + failure)
				quit(1)
			step = 10
	return false

func _check_rules() -> void:
	_expect(ToolGestures.anchor_seconds(4) > ToolGestures.anchor_seconds(1), "l'appui dure plus longtemps à chaque palier")
	_expect(is_equal_approx(ToolGestures.harness_multiplier(4), 3.0), "au palier 4, les Fidèles attelés triplent la force automatique")
	_expect(not ToolGestures.can_auto({"harnais": 3}, "harnais") and ToolGestures.can_auto({"harnais": 4}, "harnais"), "l'automate s'ouvre au palier 4")
	for slot in ToolGestures.ORDER:
		_expect(float(ToolGestures.GESTURES[slot].cooldown) >= 60.0, "%s : longue recharge, pas de rythme à tenir" % slot)

func _check_in_game() -> void:
	var g = game.gestures
	_expect(g != null and is_instance_valid(g), "les gestes doivent exister en jeu")
	if g == null:
		return
	_expect(str(game.ascent_phase) == "climb", "le jeu démarre en montée (%s)" % game.ascent_phase)
	# Palier 0 : pas de geste.
	for slot in ToolGestures.ORDER:
		game.tools[slot] = 0
	_expect(not g.trigger("mains"), "un outil au palier 0 n'a pas de geste")
	for slot in ToolGestures.ORDER:
		game.tools[slot] = 4
	game.summit_count = 5
	# 1 — Briser : les éboulis devant deviennent des éclats.
	var z: float = game.boulder.global_position.z
	game.hazards._spawn("rubble", 0.0, z - 20.0 * game.WORLD_Z_PER_METER)
	game.hazards._spawn("rubble", 0.5, z - 300.0 * game.WORLD_Z_PER_METER)
	_expect(g.wants("mains"), "Briser sert quand un éboulis est devant")
	var shards: int = game.stone_fragments
	_expect(g.trigger("mains"), "Briser doit partir")
	var near_done := 0
	var far_done := 0
	for item in game.hazards.items:
		if str(item.kind) == "rubble" and bool(item.done):
			if float(item.z) > z - 100.0 * game.WORLD_Z_PER_METER:
				near_done += 1
			else:
				far_done += 1
	_expect(near_done >= 1 and far_done == 0, "Briser brise l'éboulis à 20 m, pas celui à 300 m (%d/%d)" % [near_done, far_done])
	_expect(game.stone_fragments > shards, "Briser rapporte des éclats")
	_expect(not g.trigger("mains"), "Briser recharge : pas de second coup aussitôt")
	_expect(g.cooldown_ratio("mains") > 0.9, "la recharge de Briser est pleine")
	# 2 — Prendre appui : ni recul ni Dévers.
	_expect(g.trigger("pieds"), "Prendre appui doit partir")
	_expect(g.anchored() and is_zero_approx(game._rollback_multiplier()), "pendant l'appui, le rocher ne recule plus")
	_expect(game.hazards.heroic_holds_line(), "pendant l'appui, le Dévers n'a plus prise")
	# 4 — Atteler les Fidèles : force automatique ×3.
	var before: float = game._passive_force_multiplier()
	_expect(g.trigger("harnais"), "Atteler les Fidèles doit partir")
	_expect(is_equal_approx(game._passive_force_multiplier(), before * 3.0), "force automatique ×3 (%.2f → %.2f)" % [before, game._passive_force_multiplier()])
	# 3 — Pesée face à un gardien : sa jauge recule d'un coup, sans victoire offerte.
	game._start_encounter("athena")
	var gauge: float = game.encounter.gauge
	_expect(g.wants("levier"), "la Pesée sert face à un gardien")
	_expect(g.trigger("levier"), "la Pesée doit partir")
	_expect(game.encounter.gauge >= gauge + ToolGestures.heave_gauge(4) - 0.01 and game.encounter.gauge < 100.0, "la Pesée fait avancer l'épreuve sans la gagner (%.0f)" % game.encounter.gauge)
	game.encounter = null
	# Automate : seulement au palier 4, et il part seul sur son terrain.
	game.tools["harnais"] = 3
	g.set_auto("harnais", true)
	_expect(not bool(g.auto.harnais), "pas d'automate avant le palier 4")
	game.tools["harnais"] = 4
	g.set_auto("harnais", true)
	_expect(bool(g.auto.harnais), "l'automate s'active au palier 4")
	# Barre d'outils (tool_bar.gd) : cinq cases, recharge visible, case « confier aux Fidèles » au palier 4.
	var bar = game.find_child("ToolBar", true, false)
	_expect(bar != null, "la barre d'outils doit exister")
	if bar != null:
		_expect(bar.slots.size() == 5, "cinq cases : 1 à 4 et E")
		_expect(bar.should_show(), "la barre se montre en montée quand un outil est forgé")
		var st: Dictionary = bar.slot_state("mains")
		_expect(not bool(st.ready) and float(st.ratio) > 0.5, "la case de Briser montre sa recharge")
		g.cooldowns.mains = 0.0
		_expect(bool(bar.slot_state("mains").ready), "la case de Briser est prête une fois rechargée")
		g.cooldowns.mains = 90.0
		bar._refresh_auto_boxes()
		_expect(bar.auto_boxes.size() == 4 and bar.auto_boxes.mains.visible, "la case « confier aux Fidèles » apparaît au palier 4")
		bar.auto_boxes.mains.button_pressed = true
		_expect(bool(g.auto.mains), "cocher la case confie Briser aux Fidèles")
		bar.auto_boxes.mains.button_pressed = false
		_expect(not bool(g.auto.mains), "décocher rend Briser au joueur")
		game.tools["levier"] = 2
		bar._refresh_auto_boxes()
		_expect(not bar.auto_boxes.levier.visible, "pas de case avant le palier 4")
		game.tools["levier"] = 4
	# Hors montée : aucun geste.
	g.cooldowns.pieds = 0.0
	var phase: String = game.ascent_phase
	game.ascent_phase = "fall"
	_expect(not g.trigger("pieds"), "aucun geste pendant la chute")
	game.ascent_phase = phase

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

extends SceneTree

# Test headless des gardiens (V15.13) : chaque épreuve se gagne avec le bon geste,
# se perd avec le mauvais, et la porte retient le rocher tant que le gardien n'est pas vaincu.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/guardians_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]
const Guardians = preload("res://scripts/guardians.gd")

var failures: Array[String] = []
var game
var step := 0
var timer := 0.0
var stashed := {}
var encounter_starts := 0
var had_encounter := false

func _process(delta: float) -> bool:
	match step:
		0:
			_stash_player_saves()
			_check_logic()
			game = load("res://scenes/main.tscn").instantiate()
			root.add_child(game)
			game.tutorial_panel.visible = false
			game.cadence_autoplay = true
			game.summit_count = 8
			_place(5990.0)
			step = 1
		1:
			timer += delta
			if game.event_panel.visible:
				game.event_panel.visible = false
			game.stamina = 100000.0
			game.push_momentum = 100.0
			game.active_push = true
			if timer >= 4.0 and game.encounter == null and not game.guardian_trials_claimed.has("atlas"):
				failures.append("Atlas : la rencontre aurait dû commencer à 6 000 m")
				step = 9
			elif game.encounter != null and timer < 4.5:
				_expect(game.climb_position_m() < 6002.0, "la porte d'Atlas doit retenir le rocher (%.1f m)" % game.climb_position_m())
			if game.guardian_trials_claimed.has("atlas"):
				_expect(game.encounter == null, "la rencontre doit se fermer après la victoire")
				timer = 0.0
				step = 2
			elif timer > 40.0:
				failures.append("Atlas n'a pas été vaincu en 40 s de poussée continue")
				step = 9
		2:
			# Le chemin est libre : le rocher dépasse la porte.
			timer += delta
			if game.event_panel.visible:
				game.event_panel.visible = false
			game.stamina = 100000.0
			game.active_push = true
			if timer >= 3.0:
				_expect(game.climb_position_m() > 6005.0, "après Atlas, le rocher doit passer (%.1f m)" % game.climb_position_m())
				# Les Jalons : montée reprise à 30 km, au-dessus de la porte de Cerbère (25 km) jamais prise.
				game.summit_count = 12
				_place(30000.0)
				timer = 0.0
				encounter_starts = 0
				step = 3
		3:
			# La rencontre se déclenche une seule fois, sur place, puis le chemin est libre.
			timer += delta
			if game.event_panel.visible:
				game.event_panel.visible = false
			game.stamina = 100000.0
			game.push_momentum = 100.0
			game.active_push = true
			if game.encounter != null and not had_encounter:
				encounter_starts += 1
			had_encounter = game.encounter != null
			if game.guardian_trials_claimed.has("cerberus") and game.encounter == null:
				_expect(encounter_starts == 1, "Cerbère : la rencontre doit partir une seule fois (%d)" % encounter_starts)
				timer = 0.0
				step = 4
			elif timer > 4.0 and encounter_starts == 0:
				failures.append("porte jamais perdue : la rencontre de Cerbère aurait dû partir à la reprise à 30 km")
				step = 9
			elif timer > 40.0:
				failures.append("Cerbère n'a pas été vaincu en 40 s à la reprise")
				step = 9
		4:
			timer += delta
			game.stamina = 100000.0
			game.active_push = true
			if game.encounter != null and not had_encounter:
				encounter_starts += 1
			had_encounter = game.encounter != null
			if timer >= 3.0:
				_expect(encounter_starts == 1, "après Cerbère, aucune rencontre ne doit repartir en boucle (%d)" % encounter_starts)
				_expect(not game.guardian_trials_claimed.has("athena"), "Athéna attend à 56 km, pas à 30 km")
				_expect(game.climb_position_m() > 30002.0, "après Cerbère, le rocher doit repartir (%.1f m)" % game.climb_position_m())
				step = 9
		9:
			if is_instance_valid(game):
				game.queue_free()
			_restore_player_saves()
			if failures.is_empty():
				print("GUARDIANS_TEST_OK")
				quit(0)
			else:
				for failure in failures:
					printerr("GUARDIANS_TEST_FAIL: " + failure)
				quit(1)
			step = 10
	return false

func _run(key: String, seconds: float, policy: Callable) -> Dictionary:
	var g = Guardians.new()
	g.start(key)
	var t := 0.0
	var setbacks := 0
	while t < seconds:
		var input: Dictionary = policy.call(g, t)
		var out: Dictionary = g.update(1.0 / 60.0, bool(input.push), bool(input.brace), float(input.momentum))
		if float(out.setback_m) > 0.0:
			setbacks += 1
		if str(out.result) == "won":
			return {"won":true, "time":t, "setbacks":setbacks}
		t += 1.0 / 60.0
	return {"won":false, "time":t, "setbacks":setbacks}

func _check_logic() -> void:
	var push_hard := func(_g, _t): return {"push":true, "brace":false, "momentum":100.0}
	var idle := func(_g, _t): return {"push":false, "brace":false, "momentum":0.0}
	var r := _run("atlas", 30.0, push_hard)
	_expect(r.won and r.time < 10.0, "Atlas : pousser à plein élan doit gagner en moins de 10 s")
	r = _run("atlas", 12.0, idle)
	_expect(not r.won and r.setbacks >= 1, "Atlas : rester inactif doit faire reculer le rocher")
	r = _run("cerberus", 30.0, push_hard)
	_expect(r.won and r.time < 15.0, "Cerbère : garder l'élan doit gagner en moins de 15 s")
	r = _run("cerberus", 12.0, idle)
	_expect(not r.won and r.setbacks >= 1, "Cerbère : relâcher doit provoquer une morsure")
	var parry := func(g, _t): return {"push":not g.window_open, "brace":g.window_open, "momentum":60.0}
	r = _run("athena", 40.0, parry)
	_expect(r.won and r.setbacks == 0, "Sentinelle : caler à chaque lance levée doit gagner sans recul")
	r = _run("athena", 12.0, push_hard)
	_expect(not r.won and r.setbacks >= 1, "Sentinelle : pousser lance levée doit être puni")
	r = _run("hades", 30.0, push_hard)
	_expect(r.won and r.time < 25.0, "Tartare : pousser sans relâche doit gagner en moins de 25 s")
	r = _run("hades", 10.0, idle)
	_expect(not r.won and r.setbacks >= 1, "Tartare : l'inaction laisse les ombres tirer le rocher")
	_expect(Guardians.next_gate([], 100.0).key == "atlas", "le premier gardien est Atlas")
	# Les Jalons : plus de fenêtre, une porte non prise n'est jamais perdue.
	_expect(Guardians.next_gate([], 30000.0).key == "atlas", "au-dessus de la porte d'Atlas, Atlas reste à prendre")
	_expect(Guardians.next_gate(["atlas"], 100.0).key == "cerberus", "Atlas vaincu : le suivant est Cerbère")
	_expect(Guardians.next_gate(["atlas", "cerberus", "athena"], 10000.0).key == "hades", "trois vaincus : seul Hadès reste")
	var gates := []
	for key in Guardians.ORDER:
		gates.append(Guardians.gate_of(key))
	_expect(gates == [6000.0, 25000.0, 56000.0, 104000.0], "portes étalées : %s" % str(gates))
	_expect(Guardians.revolt_height_of("atlas") == 3000.0 and Guardians.revolt_height_of("hades") == 12000.0, "la Révolte des gardiens reste celle des anciennes portes")
	_expect(Guardians.next_gate(["atlas", "cerberus", "athena", "hades"], 100.0).is_empty(), "tous vaincus : plus de porte")

func _place(distance: float) -> void:
	game.distance_m = distance
	var z: float = game.BOULDER_START_Z - distance * game.WORLD_Z_PER_METER
	var surface: float = 0.6 + (1.0 - z) * game.CLIMB_SLOPE
	game.boulder.global_position = Vector3(0.15, surface + 0.95, z)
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

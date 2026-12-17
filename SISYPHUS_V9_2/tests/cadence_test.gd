extends SceneTree

# V15.27 — poussée en cadence : règles de la série, puis en jeu,
# (V15.63) en jeu, tenir la poussée fait partir les pas d'épaule tout seuls.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/cadence_test.gd

const PushCadence = preload("res://scripts/push_cadence.gd")
const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]

var failures: Array[String] = []
var stashed := {}
var game
var stage := 0
var t := 0.0
var key_down := false
var hold_distance := 0.0
var started := false

func _logic_checks() -> void:
	var c = PushCadence.new()
	_expect(c.heave() == "start", "premier coup : départ")
	c.update(0.7)
	_expect(c.heave() == "perfect" and c.streak == 1, "coup dans la fenêtre : série 1")
	for i in range(12):
		c.update(0.7)
		c.heave()
	_expect(c.streak == PushCadence.MAX_STREAK, "la série plafonne à %d" % PushCadence.MAX_STREAK)
	c.update(0.2)
	_expect(c.heave() == "early" and c.streak == 0, "coup trop tôt : série perdue")
	c.update(0.7)
	c.heave()
	c.update(PushCadence.LATE_LIMIT + 1.0)
	_expect(c.streak == 0, "rythme rompu : la série retombe")
	_expect(c.force_factor(true) == PushCadence.HOLD_FACTOR, "maintenir seul ne donne que l'appui faible")
	_expect(c.force_factor(false) == 0.0, "sans appui ni coup : aucune force")
	c.heave()
	c.update(PushCadence.PULSE_TIME * 0.5)
	_expect(c.force_factor(false) > 1.5, "au cœur d'un coup, la force dépasse l'appui continu")

func _process(delta: float) -> bool:
	if not started:
		started = true
		_logic_checks()
		_stash()
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
		game.tutorial_panel.visible = false
		return false
	t += delta
	if is_instance_valid(game.event_panel):
		game.event_panel.visible = false
	game.stamina = 100.0
	game.exhausted = false
	if stage == 0:
		# V15.63 — contrôle direct : tenir la poussée suffit, les pas partent seuls.
		# Touche physique W (= Z en AZERTY) enfoncée, comme sur un vrai clavier.
		if t > 0.5 and not key_down:
			key_down = true
			_send_physical_w(true)
		if t >= 8.5:
			hold_distance = game.distance_m
			print("CADENCE hold=%.1f m streak=%d" % [hold_distance, game.cadence.streak])
			_expect(hold_distance > 15.0, "tenir Z fait monter le rocher (%.1f m)" % hold_distance)
			_expect(game.cadence.streak >= 8, "la série monte en tenant la poussée (%d)" % game.cadence.streak)
			_expect(not game.cadence_gauge.visible, "plus de barre de cadence pendant la montée")
			_expect(game.active_push, "la touche physique W/Z tenue active la poussée")
			stage = 1
			t = 0.0
			_send_physical_w(false)
	elif stage == 1:
		# Lâcher : plus de pas, la série retombe.
		if t >= 3.0:
			_expect(not game.active_push, "relâcher Z arrête la poussée")
			_expect(game.cadence.streak == 0, "lâcher la poussée fait retomber la série (%d)" % game.cadence.streak)
			_expect(game.cadence.slope_kind == "pente", "le tempo ne suit plus le tronçon (Souffle de la pente retiré)")
			_finish()
	return false

func _send_physical_w(down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_W
	ev.keycode = KEY_Z
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()

func _expect(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)

func _stash() -> void:
	for path in SAVE_FILES:
		if FileAccess.file_exists(path):
			stashed[path] = FileAccess.get_file_as_bytes(path)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _restore() -> void:
	for path in SAVE_FILES:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for path in stashed.keys():
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_buffer(stashed[path])
		f.close()

func _finish() -> void:
	if is_instance_valid(game):
		game.queue_free()
	_restore()
	if failures.is_empty():
		print("CADENCE_TEST_OK")
		quit(0)
	else:
		for f in failures:
			printerr("CADENCE_TEST_FAIL: " + f)
		quit(1)

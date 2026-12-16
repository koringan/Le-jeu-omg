extends SceneTree

# V15.27 — poussée en cadence : règles de la série, puis en jeu,
# des coups d'épaule en rythme montent plus vite qu'un simple maintien.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/cadence_test.gd

const PushCadence = preload("res://scripts/push_cadence.gd")
const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]

var failures: Array[String] = []
var stashed := {}
var game
var stage := 0
var t := 0.0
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
		# 8 s en maintenant simplement la touche.
		game.active_push = t > 0.5
		if t >= 8.5:
			hold_distance = game.distance_m
			stage = 1
			t = 0.0
			game.active_push = false
			game.boulder.global_position.z = game.boulder_peak_z
			game.boulder.linear_velocity = Vector3.ZERO
			game.push_momentum = 0.0
	elif stage == 1:
		# Repos 1 s, puis 8 s de coups d'épaule en rythme.
		if t > 1.0:
			game.cadence_autoplay = true
			game.active_push = true
		if t >= 9.0:
			var rhythm_distance: float = game.distance_m - hold_distance
			print("CADENCE hold=%.1f m rhythm=%.1f m streak=%d" % [hold_distance, rhythm_distance, game.cadence.streak])
			_expect(rhythm_distance > hold_distance * 1.6, "le rythme devrait battre le maintien (%.1f contre %.1f m)" % [rhythm_distance, hold_distance])
			_expect(game.cadence.streak >= 8, "la série devrait monter en rythme (%d)" % game.cadence.streak)
			_finish()
	return false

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

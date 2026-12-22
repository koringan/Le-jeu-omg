extends SceneTree

# V16.32 — Coup d'épaule frappé. Règles pures (ShoulderStrike), puis en jeu :
# Z tenu pousse, relâcher ESPACE ne coupe pas cette poussée, et ESPACE frappé
# sur le pas fait monter la série plus vite.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/shoulder_strike_test.gd

const ShoulderStrike = preload("res://scripts/shoulder_strike.gd")
const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]

var failures: Array[String] = []
var stashed := {}
var game
var stage := 0
var t := 0.0
var started := false
var streak_before := 0
var strikes_sent := 0
var steps_seen := 0
var last_since := 0.0

func _logic_checks() -> void:
	var s = ShoulderStrike.new()
	# Juste après le pas : frappé.
	_expect(s.press(0.05, 0.7) == "now", "frappe juste après le pas : comptée")
	s.update(0.65)
	# Juste avant le pas suivant : annoncée, comptée au pas.
	_expect(s.press(0.6, 0.7) == "pending", "frappe juste avant le pas : annoncée")
	_expect(s.on_step(), "le pas annoncé est frappé")
	s.update(0.35)
	# Au milieu du pas : raté, et le pas suivant n'est pas annoncé.
	_expect(s.press(0.35, 0.7) == "miss", "frappe à contretemps : ratée")
	_expect(s.press(0.69, 0.7) == "miss", "deux frappes rapprochées : martèlement, raté")
	_expect(not s.on_step(), "après un raté, le pas n'est pas frappé")
	# Marteler (toutes les 0,1 s) ne paie jamais.
	var m = ShoulderStrike.new()
	m.since_press = 0.0
	var hits := 0
	var since := 0.0
	for i in range(200):
		m.update(0.1)
		since += 0.1
		if since >= 0.7:
			since = 0.0
			if m.on_step(): hits += 1
		if m.press(since, 0.7) == "now": hits += 1
	_expect(hits == 0, "marteler ne donne aucun coup frappé (%d)" % hits)
	# Frapper en rythme paie à chaque pas.
	var r = ShoulderStrike.new()
	var ok := 0
	for i in range(10):
		r.update(0.7)
		if r.press(0.03, 0.7) == "now": ok += 1
	_expect(ok == 10, "frapper en rythme : 10 coups sur 10 (%d)" % ok)

func _process(delta: float) -> bool:
	if not started:
		started = true
		_logic_checks()
		_stash()
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
		game.tutorial_panel.visible = false
		game.hazards.enabled = false
		return false
	t += delta
	if is_instance_valid(game.event_panel):
		game.event_panel.visible = false
	game.stamina = game._max_stamina()
	game.exhausted = false
	if stage == 0:
		# Z tenu, puis ESPACE pressé et relâché : la poussée tenue par Z continue.
		if t > 0.5 and t < 0.6:
			_key(KEY_W, KEY_Z, true)
		elif t > 1.5 and t < 1.6:
			_key(KEY_SPACE, KEY_SPACE, true)
		elif t > 1.8 and t < 1.9:
			_key(KEY_SPACE, KEY_SPACE, false)
		elif t > 2.2:
			_expect(game.active_push, "relâcher ESPACE ne coupe pas la poussée tenue par Z")
			stage = 2
			t = 0.0
	elif stage == 2:
		# Coups frappés : juste après chaque pas, la série gagne un cran de plus.
		if t < 0.1:
			game.cadence.streak = 0
			game.strike.reset()
			streak_before = 0
			last_since = 99.0
			return false
		var since: float = game.cadence.since
		if since < last_since:
			steps_seen += 1
			if steps_seen >= 2 and steps_seen <= 4 and game.cadence.last_grade == "perfect":
				game._strike_press()
				strikes_sent += 1
		last_since = since
		if steps_seen >= 5:
			# 4 pas (2 à 5) dont 3 frappés : +4 +3 = 7 crans au moins depuis le pas 1.
			_expect(strikes_sent == 3, "trois frappes envoyées (%d)" % strikes_sent)
			_expect(game.strike.struck >= 3, "trois coups frappés comptés (%d)" % game.strike.struck)
			_expect(game.cadence.streak >= 7, "la série monte plus vite en frappant (%d)" % game.cadence.streak)
			stage = 3
			t = 0.0
	elif stage == 3:
		_key(KEY_W, KEY_Z, false)
		_finish()
	return false

func _key(physical: Key, logical: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = physical
	ev.keycode = logical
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
		print("SHOULDER_STRIKE_TEST_OK")
		quit(0)
	else:
		for f in failures:
			printerr("SHOULDER_STRIKE_TEST_FAIL: " + f)
		quit(1)

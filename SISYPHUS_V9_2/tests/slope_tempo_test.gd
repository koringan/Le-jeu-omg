extends SceneTree

# V15.52 — Souffle de la pente : le tempo de la cadence suit le tronçon.
# Vérifie la largeur des fenêtres, la transition sur deux coups avec sa marge,
# que la force moyenne et la dépense par seconde ne changent pas d'un tronçon
# à l'autre, puis qu'en jeu le tronçon du rocher règle bien la cadence.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/slope_tempo_test.gd

const PushCadence = preload("res://scripts/push_cadence.gd")
const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]

var failures: Array[String] = []
var stashed := {}
var game
var started := false
var frames := 0

# Force moyenne et part du temps passée à pousser, en frappant au centre du temps.
func _steady(kind: String) -> Vector2:
	var c = PushCadence.new()
	c.set_slope(kind)
	var dt := 1.0 / 240.0
	var force := 0.0
	var drain := 0.0
	var total := 0.0
	c.heave()
	for step in range(240 * 30):
		if c.since >= c.center:
			c.heave()
		c.update(dt)
		if step >= 240 * 6:
			force += c.force_factor(false) * dt
			drain += c.drain_factor(false) * dt
			total += dt
	return Vector2(force / total, drain / total)

func _logic_checks() -> void:
	for kind in PushCadence.TEMPO.keys():
		var tempo := PushCadence.tempo_for(kind)
		_expect(float(tempo.half) * 2.0 >= 0.4 - 0.0001, "fenêtre de %s au moins 0,4 s" % kind)
	var replat: float = float(PushCadence.tempo_for("replat").center)
	var pente: float = float(PushCadence.tempo_for("pente").center)
	var raid: float = float(PushCadence.tempo_for("raidillon").center)
	_expect(replat < pente and pente < raid, "replat plus vif, raidillon plus lent")
	_expect(is_equal_approx(pente, PushCadence.BASE_CENTER), "la pente garde le rythme d'origine")

	# Hors du rythme, le tempo se cale aussitôt.
	var c = PushCadence.new()
	c.set_slope("raidillon")
	_expect(is_equal_approx(c.center, raid), "sans série, le tempo du raidillon s'applique tout de suite")
	_expect(c.slope_notice > 0.0 and c.slope_text().begins_with("▲"), "repère « ▲ raidillon » sur la jauge")

	# En rythme, il glisse en deux coups, et la marge garde l'ancienne fenêtre au premier coup.
	c = PushCadence.new()
	c.set_slope("pente")
	c.heave()
	for i in range(4):
		c.update(pente)
		c.heave()
	_expect(c.streak == 4, "série montée sur la pente (%d)" % c.streak)
	c.set_slope("raidillon")
	_expect(c.transition_left == PushCadence.TRANSITION_BEATS, "transition en %d coups" % PushCadence.TRANSITION_BEATS)
	c.update(pente)
	_expect(c.heave() == "perfect", "premier coup au tempo de l'ancienne pente : compté (marge)")
	_expect(c.center > pente and c.center < raid, "le tempo est à mi-chemin après un coup")
	c.update(c.center)
	_expect(c.heave() == "perfect", "second coup au centre du tempo intermédiaire")
	_expect(is_equal_approx(c.center, raid), "tempo du raidillon atteint en deux coups")
	_expect(c.streak == 6, "la série n'est pas cassée par le changement de tronçon (%d)" % c.streak)
	c.update(pente * 0.5)
	_expect(c.heave() == "early", "au raidillon, un pas de replat est trop tôt")

	# Même force moyenne et même dépense par seconde partout (à 3 % près).
	var ref := _steady("pente")
	for kind in ["replat", "raidillon"]:
		var v := _steady(kind)
		print("TEMPO %s force=%.3f drain=%.3f (pente %.3f / %.3f)" % [kind, v.x, v.y, ref.x, ref.y])
		_expect(absf(v.x / ref.x - 1.0) < 0.03, "force moyenne de %s égale à la pente (%.3f contre %.3f)" % [kind, v.x, ref.x])
		_expect(absf(v.y / ref.y - 1.0) < 0.03, "dépense de %s égale à la pente (%.3f contre %.3f)" % [kind, v.y, ref.y])

func _process(_delta: float) -> bool:
	if not started:
		started = true
		_logic_checks()
		_stash()
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
		game.tutorial_panel.visible = false
		return false
	frames += 1
	if frames == 30:
		# Rocher déplacé plus haut sur le chemin : le tronçon change.
		game.boulder.global_position.z = game.BOULDER_START_Z - 172.0 * game.WORLD_Z_PER_METER
		game.boulder.linear_velocity = Vector3.ZERO
	if frames == 36:
		var kind: String = game.current_slope_kind
		# V15.63 : contrôle direct, le pas garde le même tempo sur tous les tronçons.
		_expect(game.cadence.slope_kind == "pente", "en jeu, le tempo ne suit plus le tronçon (%s sur %s)" % [game.cadence.slope_kind, kind])
		_expect(is_equal_approx(game.cadence.center, float(PushCadence.tempo_for("pente").center)), "tempo ordinaire en jeu (%s)" % kind)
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
		print("SLOPE_TEMPO_TEST_OK")
		quit(0)
	else:
		for f in failures:
			printerr("SLOPE_TEMPO_TEST_FAIL: " + f)
		quit(1)

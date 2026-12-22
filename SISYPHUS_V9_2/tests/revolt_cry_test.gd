extends SceneTree

# Test headless du Cri de Révolte (V15.40) : temps de la chute, fenêtre, anti-martèlement,
# Révolte en plus (×1,3 au plus), éclats de Révolte à la redescente, sauvegarde « cry ».
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/revolt_cry_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]
const AscentCycle = preload("res://scripts/ascent_cycle.gd")
const RevoltCry = preload("res://scripts/revolt_cry.gd")

var failures: Array[String] = []
var game
var step := 0
var timer := 0.0
var stashed := {}
var revolt_before := 0
var signals: Array = []
var pressed := 0
var base_shards := 0

func _process(delta: float) -> bool:
	match step:
		0:
			_stash_player_saves()
			_check_rules()
			game = load("res://scenes/main.tscn").instantiate()
			root.add_child(game)
			game.pass_site.open_passes = 99 # prototype chantier libre : cycle classique, cols ouverts
			game.tutorial_panel.visible = false
			game.cadence_autoplay = true
			game.revolt_cry.connect(func(i, ok): signals.append([i, ok]))
			_place(595.0)
			game.stamina = 100000.0
			game.push_momentum = 100.0
			game.active_push = true
			revolt_before = game.revolt
			step = 1
		1:
			timer += delta
			if game.event_panel.visible:
				game.event_panel.visible = false
			game.active_push = true
			if game.ascent_phase == "fall":
				_expect(game.cry.active, "la chute doit ouvrir le Cri")
				_expect(game.cry.beats() >= 1 and game.cry.beats() <= RevoltCry.MAX_BEATS, "nombre de temps hors bornes (%d)" % game.cry.beats())
				base_shards = AscentCycle.shard_count(AscentCycle.descent_world_distance(maxf(0.0, (game.BOULDER_START_Z + 2.2) - (game.summit_z + 2.2))))
				timer = 0.0
				step = 2
			elif timer > 30.0:
				failures.append("le sommet de 600 m n'a pas été atteint en 30 s")
				step = 9
		2:
			timer += delta
			# Joueur parfait : ESPACE exactement à chaque impact.
			if game.ascent_phase == "fall" and pressed < game.cry.beats() and game.phase_timer >= float(game.cry.beat_times[pressed]):
				game.cry.press(float(game.cry.beat_times[pressed]))
				pressed += 1
			if game.ascent_phase == "descent":
				var n: int = game.cry.beats()
				var base := int(game.cry.base_revolt)
				_expect(timer <= AscentCycle.FALL_DURATION + 0.5, "le Cri ne doit pas retarder la chute")
				_expect(signals.size() == n, "revolt_cry doit être émis une fois par temps (%d/%d)" % [signals.size(), n])
				_expect(game.cry.successes == n, "joueur parfait : tous les cris réussis (%d/%d)" % [game.cry.successes, n])
				_expect(game.cry.perfect_falls == 1, "une chute parfaite doit être comptée")
				var gained: int = game.revolt - revolt_before
				_expect(gained == base + RevoltCry.bonus_for(base, n, n), "Révolte : %d attendue, %d reçue" % [base + RevoltCry.bonus_for(base, n, n), gained])
				_expect(gained <= int(ceil(base * 1.3)) + 0, "la série parfaite donne au plus ×1,3")
				var cry_shards := 0
				for s in game.descent_shards:
					if s.has_meta("cry"):
						cry_shards += 1
				_expect(cry_shards == n, "un éclat de Révolte par cri réussi (%d/%d)" % [cry_shards, n])
				_expect(game.descent_total >= base_shards, "le total d'éclats ne doit pas baisser (%d < %d)" % [game.descent_total, base_shards])
				var last_z := -INF
				for s in game.descent_shards:
					_expect(s.global_position.z >= last_z, "les éclats doivent rester dans l'ordre de la descente")
					last_z = s.global_position.z
				game.rites.check_feats(true)
				_expect(game.rites.feats_done.has("chuteparfaite"), "exploit « Chute parfaite » attendu")
				game._save_game()
				var saved: Dictionary = game.cry.to_save()
				game.queue_free()
				game = load("res://scenes/main.tscn").instantiate()
				root.add_child(game)
				game.pass_site.open_passes = 99 # prototype chantier libre : cycle classique, cols ouverts
				_expect(game.cry.to_save() == saved, "sauvegarde « cry » mal restaurée")
				step = 9
			elif timer > 12.0:
				failures.append("la chute ne s'est pas terminée")
				step = 9
		9:
			if is_instance_valid(game):
				game.queue_free()
			_restore_player_saves()
			if failures.is_empty():
				print("REVOLT_CRY_TEST_OK")
				quit(0)
			else:
				for failure in failures:
					printerr("REVOLT_CRY_TEST_FAIL: " + failure)
				quit(1)
			step = 10
	return false

func _check_rules() -> void:
	for length in [600.0, 1000.0, 4000.0, 25000.0, 120000.0]:
		var roll := AscentCycle.fall_roll_duration(length)
		var n := RevoltCry.beat_count(roll, AscentCycle.fall_bounces(length))
		_expect(n >= 1 and n <= RevoltCry.MAX_BEATS, "%.0f m : %d temps" % [length, n])
		var previous := 0.0
		var previous_gap := INF
		for k in range(1, n + 1):
			var t := RevoltCry.beat_time(k, n, AscentCycle.FALL_TEETER, roll)
			if k > 1:
				var gap := t - previous
				_expect(gap >= RevoltCry.MIN_GAP - 0.001, "%.0f m : écart %.2f s < 0,35 s" % [length, gap])
				_expect(gap <= previous_gap + 0.0001, "%.0f m : les intervalles doivent raccourcir" % length)
				previous_gap = gap
			previous = t
			_expect(RevoltCry.bounce_shape(sqrt(float(k) / float(n)), n) < 0.001, "le rebond doit toucher le sol au temps %d" % k)
		_expect(absf(previous - (AscentCycle.FALL_TEETER + roll)) < 0.001, "le dernier temps est l'impact au pied")
	_expect(RevoltCry.bonus_for(10, 0, 5) == 0, "aucun cri : aucun bonus")
	_expect(RevoltCry.bonus_for(10, 5, 5) == 3, "série parfaite : +30 %")
	_expect(RevoltCry.bonus_for(4, 4, 4) >= 1, "série parfaite : au moins +1 Révolte")
	_expect(RevoltCry.bonus_for(100, 2, 5) == 12, "cris partiels : part proportionnelle")
	# Marteler ESPACE ne doit pas réussir les cris.
	var spam = RevoltCry.new()
	spam.begin(20, AscentCycle.FALL_TEETER, 4.0, 6.0)
	var t := 0.0
	while t < AscentCycle.FALL_TEETER + 4.3:
		spam.press(t)
		spam.update(t, 0.05)
		t += 0.05
	_expect(spam.successes <= spam.beats() / 2, "marteler ESPACE réussit trop de cris (%d/%d)" % [spam.successes, spam.beats()])
	# Un appui dans la fenêtre réussit, un manqué ne retire rien.
	var one = RevoltCry.new()
	one.begin(20, 1.0, 4.0, 4.0)
	one.press(float(one.beat_times[0]) + 0.1)
	_expect(one.successes == 1, "appui à +0,1 s : cri réussi")
	one.update(float(one.beat_times[1]) + 0.2, 0.1)
	_expect(one.results[1] == RevoltCry.MISSED and one.successes == 1, "un temps passé sans appui est manqué")
	spam.free()
	one.free()
	# Ancienne sauvegarde sans clé « cry ».
	var fresh = RevoltCry.new()
	fresh.load_from(null)
	_expect(fresh.cries == 0 and fresh.perfect_falls == 0, "sans clé : compteurs à zéro")
	fresh.free()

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

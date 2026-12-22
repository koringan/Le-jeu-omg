extends SceneTree

# La cinématique de fin (ending_scene.gd), jouée en entier puis revue depuis le Registre.
# Elle rend la main au jeu, ne coûte ni ne rapporte rien de plus qu'un sommet ordinaire,
# reprend au sommet si l'on quitte avant de pousser, et la revoir n'écrit rien.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/ending_scene_test.gd

const Ending = preload("res://scripts/ending_scene.gd")
const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]

var failures: Array[String] = []
var stashed := {}
var game
var step := 0
var timer := 0.0
var seen := {}
var before := {}
var saved_text := ""
var nearest_rock := INF

func _initialize() -> void:
	for path in SAVE_FILES:
		if FileAccess.file_exists(path):
			stashed[path] = FileAccess.get_file_as_bytes(path)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _process(delta: float) -> bool:
	timer += delta
	if game == null:
		_check_roll()
		_load()
		return false
	if game.event_panel.visible:
		game.event_panel.visible = false
	var scene = game.ending
	match step:
		0:
			if timer < 0.4:
				return false
			for god in game.fate_ranks.keys():
				game.fate_ranks[god] = 5
			game.gods_bored = true
			game.summit_count = 2
			game.upgrade_levels["procession"] = 6
			_place(float(game.current_summit_m()) + 0.3)
			_next(1)
		1:
			if timer < 0.3:
				return false
			_expect(scene.active and scene.shot == 1, "la scène commence au sommet")
			_expect(not game.ui_label.is_visible_in_tree(), "l'interface s'efface")
			# Quitter avant de pousser : la partie revient au sommet, la scène aussi.
			game._save_game()
			game.free()
			game = null
			_load()
			_next(2)
		2:
			if timer < 1.0:
				return false
			_expect(scene.active and game.ascent_phase == "summit_wait", "après rechargement, la scène reprend au sommet (%s)" % game.ascent_phase)
			before = _wealth()
			_next(3)
		3:
			seen[scene.shot] = true
			if scene.shot == 4 and scene.t > 2.0:
				_expect(game.ascent_phase == "summit_wait" and not game.own_fall, "rien ne tombe tant que le joueur n'a pas poussé")
				_key(KEY_SPACE)
				_next(4)
			elif timer > 25.0:
				_fail_and_finish("le choix du joueur n'arrive jamais")
		4:
			seen[scene.shot] = true
			if scene.shot >= 5 and scene.shot <= 7:
				var gap: Vector3 = game.boulder.global_position - game.sisyphus.body.global_position
				nearest_rock = minf(nearest_rock, Vector2(gap.x, gap.z).length())
			if scene.shot == 5:
				_expect(game.own_fall and game.player_fall, "la touche Espace pousse le rocher")
			if scene.shot == 10 and scene.t > Ending.CONTINUE_AT + 0.2:
				for i in range(1, 11):
					_expect(seen.has(i), "plan %d joué" % i)
				_expect(nearest_rock > 1.2, "le rocher ne traverse pas Sisyphe (%.2f m)" % nearest_rock)
				_expect(scene.summary_text().contains("3 sommets"), "le bilan compte les sommets (%s)" % scene.summary_text())
				_key(KEY_SPACE)
				_next(5)
			elif timer > 60.0:
				_fail_and_finish("la scène ne finit pas (plan %d)" % scene.shot)
		5:
			if timer < 2.2:
				return false
			_expect(not scene.active and game.ascent_phase == "climb" and not game.player_fall, "la montée reprend (%s)" % game.ascent_phase)
			_expect(not game.boulder.freeze, "le rocher est de nouveau libre")
			_expect(game.ui_label.get_canvas_layer_node().visible, "l'interface revient")
			_expect(game.get_node_or_null("EndingLayer") == null, "les bandes noires sont parties")
			_expect(not game.sound_node.in_scene, "la musique du jeu reprend")
			var after := _wealth()
			_expect(after.summits == before.summits + 1, "un seul sommet compté")
			_expect(after.shards > before.shards, "les éclats de la redescente sont acquis")
			_expect(game.rites.chants_done.has("a_lui") and not game.rites.chants_pending.has("a_lui"), "le Chant XVII est gravé, sans second bandeau")
			# Revoir la fin depuis la montée.
			_place(200.0)
			_next(6)
		6:
			if timer < 0.3:
				return false
			_expect(scene.can_replay(), "la fin peut être revue pendant la montée")
			before = _wealth()
			before["z"] = game.boulder.global_position.z
			scene.replay()
			_expect(scene.active and scene.replaying, "la scène se rejoue")
			saved_text = FileAccess.get_file_as_string(SAVE_PATH)
			scene.skip()
			_expect(scene.shot == 4, "passer mène au choix")
			_next(7)
		7:
			if scene.shot == 4 and timer > 0.5:
				scene.shove()
				game._save_game()
				_expect(FileAccess.get_file_as_string(SAVE_PATH) == saved_text, "revoir la fin n'écrit rien")
			if scene.shot == 6 and scene.t > 1.0:
				scene.skip()
				_expect(not scene.active and not scene.replaying, "passer après la poussée finit la scène")
				var now := _wealth()
				_expect(now.summits == before.summits and now.shards == before.shards and now.revolt == before.revolt, "revoir la fin ne rapporte rien")
				_expect(absf(game.boulder.global_position.z - float(before.z)) < 0.01, "le rocher retrouve sa place")
				_next(8)
			elif timer > 15.0:
				_fail_and_finish("la reprise de la scène se bloque")
		8:
			if timer > 2.0:
				_expect(game.ascent_phase == "climb" and game.ui_label.get_canvas_layer_node().visible, "la montée reprend après la reprise de la scène")
				_finish()
	return false

func _check_roll() -> void:
	var last := -1.0
	for i in range(0, 170):
		var offset: float = Ending.roll_offset(i * 0.1)
		_expect(offset >= last, "le rocher ne remonte jamais")
		_expect(Ending.bounce_height(i * 0.1) >= 0.0, "le rocher ne s'enfonce pas")
		last = offset

func _wealth() -> Dictionary:
	return {"summits": int(game.summit_count), "shards": int(game.stone_fragments), "revolt": int(game.revolt)}

func _load() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.tutorial_panel.visible = false
	timer = 0.0

func _place(meters: float) -> void:
	game.distance_m = maxf(float(game.distance_m), meters)
	var z: float = game.BOULDER_START_Z - meters * game.WORLD_Z_PER_METER
	game.boulder.freeze = false
	game.boulder.global_position = Vector3(0.15, game._surface_y(z) + 0.95, z)
	game.boulder.linear_velocity = Vector3.ZERO
	game.last_boulder_z = z
	game.boulder_peak_z = minf(game.boulder_peak_z, z)

func _key(code: Key) -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		root.push_input(event)

func _next(value: int) -> void:
	step = value
	timer = 0.0

func _fail_and_finish(message: String) -> void:
	failures.append(message)
	_finish()

func _finish() -> void:
	step = 99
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
		print("ENDING_SCENE_TEST_OK")
		quit(0)
	else:
		for f in failures:
			printerr("ENDING_SCENE_TEST_FAIL: " + f)
		quit(1)

func _expect(condition: bool, message: String) -> void:
	if not condition and not failures.has(message):
		failures.append(message)

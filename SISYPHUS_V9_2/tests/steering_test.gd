extends SceneTree

# Test headless de la direction du rocher (V15.33) : Q/D le déplacent dans la bande
# du chemin, un éboulis heurté brise la série, une offrande rend du souffle,
# le joueur simulé évite les éboulis, et les compteurs passent dans la sauvegarde.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/steering_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]
const PathHazards = preload("res://scripts/path_hazards.gd")

var failures: Array[String] = []
var stashed := {}
var game
var frame := 0
var stage := 0
var t := 0.0
var start_x := 0.0

func _process(delta: float) -> bool:
	frame += 1
	if frame == 1:
		_stash_player_saves()
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
		game.tutorial_panel.visible = false
		return false
	if frame < 4:
		return false
	if game.event_panel.visible:
		game.event_panel.visible = false
	match stage:
		0:
			# Direction : un axe forcé à droite pendant 2 s doit amener le rocher à la borne droite.
			start_x = game.boulder.global_position.x
			game.hazards.enabled = false
			stage = 1
			t = 0.0
		1:
			t += delta
			game.hazards.steer_axis = 1.0
			game.hazards.physics_step(1.0 / 60.0, true)
			if t > 2.0:
				_expect(game.boulder.global_position.x <= PathHazards.LANE_MAX + 0.001, "le rocher ne doit pas sortir du chemin à droite")
				_expect(game.boulder.global_position.x > start_x + 1.0, "Q/D doivent déplacer le rocher (x %.2f → %.2f)" % [start_x, game.boulder.global_position.x])
				stage = 2
		2:
			# Éboulis posé sur la trajectoire : heurté, il brise la série.
			game.hazards.steer_axis = 0.0
			var pos: Vector3 = game.boulder.global_position
			game.cadence.streak = 7
			game.push_momentum = 80.0
			game.hazards._spawn("rubble", pos.x, pos.z - 0.05)
			game.hazards.last_z = pos.z + 0.1
			game.hazards._check_items(pos)
			_expect(game.cadence.streak == 0, "un éboulis heurté remet la série à zéro")
			_expect(game.push_momentum < 40.0, "un éboulis heurté casse l'élan")
			# Offrande : souffle repris.
			game.stamina = 10.0
			var gifts_before: int = game.rites.omens.caught
			var faith_before: float = game.effort
			game.hazards._spawn("offering", pos.x, pos.z - 0.05)
			game.hazards.last_z = pos.z + 0.1
			game.hazards._check_items(pos)
			_expect(game.stamina > 10.0 + 1.0, "une offrande rend de l'endurance")
			_expect(game.rites.omens.caught == gifts_before + 1, "une offrande porte le don d'un dieu")
			_expect(game.hazards.offerings == 1, "offrande comptée")
			# Alléger l'écran : souffle plein et un peu de Foi, sans bienfait minuté.
			_expect(game.stamina >= 10.0 + game._max_stamina() * 0.39, "une offrande rend du souffle (40 %)")
			_expect(game.effort > faith_before, "une offrande rend un peu de Foi")
			_expect(game.rites.omens.boon == "" and is_equal_approx(game.rites.force_multiplier(), game.rites.force_multiplier() / maxf(0.001, game.rites.omens.force_multiplier())), "une offrande ne donne plus de bienfait nommé")
			# Poussée héroïque : l'éboulis est pulvérisé sans pénalité.
			game.heroic_burst_timer = 3.0
			game.cadence.streak = 5
			game.hazards._spawn("rubble", pos.x, pos.z - 0.05)
			game.hazards.last_z = pos.z + 0.1
			game.hazards._check_items(pos)
			_expect(game.cadence.streak == 5 and game.hazards.smashed == 1, "la poussée héroïque pulvérise l'éboulis")
			game.heroic_burst_timer = 0.0
			game.hazards.clear()
			# Joueur simulé : un éboulis droit devant doit le faire tourner.
			game.hazards._spawn("rubble", pos.x, pos.z - 6.0)
			_expect(absf(game.hazards._autopilot_axis()) > 0.5, "le pilote automatique évite l'éboulis")
			game.hazards.clear()
			_check_save()
			stage = 3
		3:
			_restore_player_saves()
			if failures.is_empty():
				print("STEERING_TEST_OK")
				quit(0)
			else:
				for failure in failures:
					printerr("STEERING_TEST_FAIL: " + failure)
				quit(1)
			stage = 4
	return false

func _check_save() -> void:
	game.hazards.dodges = 12
	game._save_game()
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var data = JSON.parse_string(file.get_as_text())
	file.close()
	_expect(typeof(data) == TYPE_DICTIONARY and data.has("path"), "la sauvegarde doit contenir la clé path")
	var other = PathHazards.new()
	other.load_from(data.get("path", {}))
	_expect(other.dodges == 12 and other.offerings == 1 and other.smashed == 1, "compteurs du chemin restaurés")
	other.load_from(null)
	other.free()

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

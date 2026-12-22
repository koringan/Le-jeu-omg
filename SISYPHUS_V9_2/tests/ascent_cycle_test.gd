extends SceneTree

# Test headless du cycle d'ascension (V15.9) : sommet, chute, redescente,
# mémoire du chemin, hors ligne à 50 % et sauvegarde du cycle.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/ascent_cycle_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]
const AscentCycle = preload("res://scripts/ascent_cycle.gd")
const SlopeProfile = preload("res://scripts/slope_profile.gd")

var failures: Array[String] = []
var game
var step := 0
var timer := 0.0
var mark := 0.0
var faith_mark := 0.0
var stashed := {}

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
			_place(590.0)
			game.stamina = 100000.0
			game.push_momentum = 100.0
			game.active_push = true
			step = 1
		1:
			timer += delta
			if game.event_panel.visible:
				game.event_panel.visible = false
			game.active_push = true
			if game.ascent_phase == "fall":
				_expect(game.summit_count == 1, "sommet : summit_count devrait valoir 1")
				_expect(game.distance_m >= 599.0, "sommet : le record devrait atteindre 600 m")
				mark = game.distance_m
				timer = 0.0
				step = 2
			elif timer > 30.0:
				failures.append("le sommet de 600 m n'a pas été atteint en 30 s")
				step = 9
		2:
			timer += delta
			if game.ascent_phase == "descent":
				_expect(timer <= AscentCycle.FALL_DURATION + 0.5, "la chute dure trop longtemps")
				_expect(game.descent_total >= 6, "la redescente doit proposer au moins 6 éclats")
				timer = 0.0
				step = 3
			elif timer > 10.0:
				failures.append("la chute ne s'est pas terminée")
				step = 9
		3:
			timer += delta
			if game.ascent_phase == "climb":
				_expect(game.climb_position_m() < 2.0, "après la redescente, le rocher doit être au pied (%.1f m)" % game.climb_position_m())
				_expect(is_equal_approx(game.distance_m, mark), "la chute ne doit pas changer le record")
				_expect(game.descent_shards.is_empty(), "les éclats de la redescente doivent être retirés")
				game.stamina = 100000.0
				game.push_momentum = 100.0
				game.active_push = true
				faith_mark = game.effort
				timer = 0.0
				step = 4
			elif timer > 40.0:
				failures.append("la redescente ne s'est pas terminée en 40 s")
				step = 9
		4:
			timer += delta
			game.push_momentum = 100.0
			if game.event_panel.visible:
				game.event_panel.visible = false
			game.active_push = true
			if timer >= 5.0:
				var pos: float = game.climb_position_m()
				_expect(pos > 30.0, "mémoire du chemin : la remontée devrait être nettement plus rapide (%.1f m en 5 s)" % pos)
				_expect(is_equal_approx(game.distance_m, mark), "remonter sous le record ne doit pas augmenter la distance")
				_expect(game.effort > faith_mark, "remonter sous le record doit rapporter de la Foi")
				game.active_push = false
				game._save_game()
				var saved_position := pos
				game.queue_free()
				game = load("res://scenes/main.tscn").instantiate()
				root.add_child(game)
				game.pass_site.open_passes = 99 # prototype chantier libre : cycle classique, cols ouverts
				_expect(game.summit_count == 1, "chargement : summit_count perdu")
				_expect(absf(game.climb_position_m() - saved_position) < 3.0, "chargement : position du cycle perdue (%.1f / %.1f)" % [game.climb_position_m(), saved_position])
				_expect(is_equal_approx(game.boulder_peak_z, -1.15 - game.distance_m * game.WORLD_Z_PER_METER), "chargement : record mal restauré")
				step = 9
		9:
			if is_instance_valid(game):
				game.queue_free()
			_restore_player_saves()
			if failures.is_empty():
				print("ASCENT_CYCLE_TEST_OK")
				quit(0)
			else:
				for failure in failures:
					printerr("ASCENT_CYCLE_TEST_FAIL: " + failure)
				quit(1)
			step = 10
	return false

func _check_rules() -> void:
	_expect(is_equal_approx(AscentCycle.summit_height(0), 600.0), "premier sommet à 600 m")
	_expect(AscentCycle.summit_height(11) > AscentCycle.summit_height(10), "les sommets doivent continuer après la liste")
	_expect(AscentCycle.summits_below(5000.0) == 5, "une sauvegarde à 5 000 m a dépassé 5 sommets")
	_expect(AscentCycle.summits_below(0.0) == 0, "une partie neuve n'a dépassé aucun sommet")
	var capped := SlopeProfile.offline_distance(0.0, 50.0, 28800.0, 600.0)
	_expect(capped <= 600.0 + 0.001, "hors ligne : le sommet du cycle doit plafonner (%.1f)" % capped)
	var half := SlopeProfile.offline_distance(0.0, 3.0, 100.0)
	_expect(half < 3.0 * 0.69 * 100.0 * 0.6, "hors ligne : la vitesse doit être environ la moitié du jeu (%.1f m)" % half)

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

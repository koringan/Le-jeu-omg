extends SceneTree

# Test headless du profil de pente (V15.5) : recul sur raidillon, calage, poussée, hors ligne.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/slope_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]
const SlopeProfile = preload("res://scripts/slope_profile.gd")
const RAIDILLON_M := 320.0

var failures: Array[String] = []
var game
var step := 0
var timer := 0.0
var mark := 0.0
var stashed := {}

func _process(delta: float) -> bool:
	match step:
		0:
			_stash_player_saves()
			_check_profile()
			_check_offline()
			game = load("res://scenes/main.tscn").instantiate()
			root.add_child(game)
			game.tutorial_panel.visible = false
			game.cadence_autoplay = true
			_place(RAIDILLON_M)
			step = 1
		1:
			# Sans pousser ni caler, le rocher recule sur le raidillon.
			timer += delta
			if timer >= 3.0:
				var pos := _position()
				_expect(pos < RAIDILLON_M - 0.5, "raidillon sans poussée : le rocher devrait reculer (position %.2f)" % pos)
				_expect(game.distance_m >= RAIDILLON_M - 0.01, "la distance record ne doit pas baisser")
				_place(RAIDILLON_M)
				game.bracing = true
				timer = 0.0
				step = 2
		2:
			# Calé, il tient.
			timer += delta
			if timer >= 3.0:
				var pos := _position()
				_expect(pos > RAIDILLON_M - 0.3, "rocher calé : il ne devrait pas reculer (position %.2f)" % pos)
				game.bracing = false
				game.stamina = 100000.0
				game.push_momentum = 100.0
				game.active_push = true
				mark = _position()
				timer = 0.0
				step = 3
		3:
			# En poussant, on gravit le raidillon.
			timer += delta
			if timer >= 3.0:
				var pos := _position()
				_expect(pos > mark + 2.0, "poussée sur raidillon : le rocher devrait monter (%.2f → %.2f)" % [mark, pos])
				game.active_push = false
				step = 4
		4:
			game.queue_free()
			_restore_player_saves()
			if failures.is_empty():
				print("SLOPE_TEST_OK")
				quit(0)
			else:
				for failure in failures:
					printerr("SLOPE_TEST_FAIL: " + failure)
				quit(1)
			step = 5
	return false

func _check_profile() -> void:
	_expect(SlopeProfile.kind_at(0.0) == "replat", "le départ doit être un replat")
	_expect(SlopeProfile.kind_at(170.0) == "raidillon", "170 m doit être un raidillon")
	_expect(SlopeProfile.kind_at(RAIDILLON_M) == "raidillon", "320 m doit être un raidillon")
	_expect(SlopeProfile.resistance_at(2170.0) > SlopeProfile.resistance_at(170.0), "les raidillons doivent durcir avec les zones")
	var total := 0.0
	for segment in SlopeProfile.SEGMENTS:
		total += float(segment.length)
	_expect(is_equal_approx(total, SlopeProfile.ZONE_LENGTH), "les tronçons doivent couvrir 500 m")

func _check_offline() -> void:
	var weak := SlopeProfile.offline_distance(0.0, 0.18, 28800.0)
	_expect(weak > 10.0 and weak <= 160.5, "hors ligne faible : arrêt au pied du premier raidillon (%.1f m)" % weak)
	var strong := SlopeProfile.offline_distance(0.0, 3.0, 3600.0)
	_expect(strong > 1500.0 and strong < 3600.0 * 0.69 * 3.0 + 200.0, "hors ligne fort : %.1f m" % strong)

func _place(distance: float) -> void:
	game.distance_m = distance
	var z: float = game.BOULDER_START_Z - distance * game.WORLD_Z_PER_METER
	var surface: float = 0.6 + (1.0 - z) * game.CLIMB_SLOPE
	game.boulder.global_position = Vector3(0.15, surface + 0.95, z)
	game.boulder.linear_velocity = Vector3.ZERO
	game.last_boulder_z = z
	game.boulder_peak_z = z
	game.stamina = 100.0
	game.active_push = false

func _position() -> float:
	return (game.BOULDER_START_Z - game.boulder.global_position.z) / game.WORLD_Z_PER_METER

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

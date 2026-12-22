extends SceneTree

# Test headless du langage des dieux (V15.47, divine_light.gd) : nuit pendant la
# chute, aube à la reprise qui s'efface en montant, éclair froid au sommet et quand
# une Fatalité se brise, rayon d'or pour une offrande, nuage sur le soleil pendant
# un événement, plus d'éclair quand les dieux se sont lassés. V16.07 : l'heure vient
# de l'horloge du monde (day_cycle_test.gd la teste seule).
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/divine_light_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]
const TimeOfDay = preload("res://scripts/time_of_day.gd")

var failures: Array[String] = []
var game
var dl
var step := 0
var timer := 0.0
var stashed := {}
var max_night_fall := 0.0
var bolts_at_summit := 0
var dawn_at_restart := 0.0

func _process(delta: float) -> bool:
	match step:
		0:
			_stash_player_saves()
			_check_shape_rules()
			game = load("res://scenes/main.tscn").instantiate()
			root.add_child(game)
			game.pass_site.open_passes = 99 # prototype chantier libre : cycle classique, cols ouverts
			game.tutorial_panel.visible = false
			game.cadence_autoplay = true
			dl = game.divine_light
			_expect(dl != null, "main.gd doit créer DivineLight")
			_place(595.0)
			game.stamina = 100000.0
			game.push_momentum = 100.0
			game.active_push = true
			step = 1
		1:
			timer += delta
			if game.event_panel.visible:
				game.event_panel.visible = false
			game.active_push = true
			if timer > 0.3 and timer < 0.4:
				_expect(game.world_hour() > 16.0 and game.world_hour() < 18.6, "en montée, il fait jour (%.2f h)" % game.world_hour())
			if game.ascent_phase == "fall":
				bolts_at_summit = dl._bolts.size()
				_expect(bolts_at_summit >= 1, "le sommet doit faire tomber un éclair froid sur le rocher")
				_expect(dl.flash > 0.5, "l'éclair doit blanchir le ciel")
				timer = 0.0
				step = 2
			elif timer > 30.0:
				failures.append("le sommet de 600 m n'a pas été atteint en 30 s")
				step = 9
		2:
			timer += delta
			if game.event_panel.visible:
				game.event_panel.visible = false
			if game.ascent_phase == "fall":
				max_night_fall = maxf(max_night_fall, dl.night_w)
			elif game.ascent_phase == "descent":
				_expect(max_night_fall > 0.8, "la chute doit tomber dans la nuit (%.2f)" % max_night_fall)
				_expect(dl._moon_spot.visible, "la nuit, le rocher reçoit seul un rai de lune")
				_expect(game.push_feedback.effects.day < 0.2, "la nuit éteint les rayons de soleil (%.2f)" % game.push_feedback.effects.day)
				timer = 0.0
				step = 3
			elif timer > 12.0:
				failures.append("la chute ne s'est pas terminée")
				step = 9
		3:
			timer += delta
			if game.ascent_phase == "climb":
				dawn_at_restart = dl.dawn_w
				_expect(dawn_at_restart > 0.5, "la reprise doit partir de l'aube (%.2f)" % dawn_at_restart)
				_expect(dl.night_w < 0.6, "la nuit doit se lever à la fin de la redescente (%.2f)" % dl.night_w)
				timer = 0.0
				step = 4
			elif timer > 40.0:
				failures.append("la redescente ne s'est pas terminée")
				step = 9
		4:
			if timer == 0.0:
				_expect(absf(game.world_hour() - 5.9) < 0.3, "la reprise doit partir du lever du soleil (%.2f h)" % game.world_hour())
			# Laisser l'aube se poser, puis avancer l'horloge : le matin la remplace.
			timer += delta
			if timer > 1.5 and dl.clock.hour < 8.0:
				var state: Dictionary = dl.shape(TimeOfDay.at_hour(game.world_hour()))
				_expect(float(state.sun_elevation) < 12.0, "à l'aube le soleil est bas (%.1f°)" % float(state.sun_elevation))
				dl.clock.set_hour(9.0)
			if timer > 4.0:
				_expect(dl.dawn_w < 0.15, "l'aube doit s'effacer au matin (%.2f)" % dl.dawn_w)
				timer = 0.0
				step = 5
		5:
			# Faveur : rayon d'or. Fatalité brisée : éclair dans le ciel.
			game.offering_taken.emit("zeus")
			_expect(dl._rays.size() == 1, "une offrande doit faire tomber un rayon d'or")
			_expect(dl.ray_glow > 0.9, "le rayon d'or doit réchauffer la lumière")
			var before: int = dl._bolts.size()
			game.fate_broken.emit("zeus", 1)
			_expect(dl._bolts.size() == before + 1, "briser une Fatalité doit déclencher un éclair")
			# Les dieux se sont lassés : plus d'éclair au sommet.
			game.gods_bored = true
			var count: int = dl._bolts.size()
			dl._on_summit(2, 600.0)
			_expect(dl._bolts.size() == count, "les dieux lassés ne frappent plus au sommet")
			game.gods_bored = false
			# V15.60 : la chute que Sisyphe pousse lui-même se joue de jour.
			var saved_phase: String = game.ascent_phase
			game.player_fall = true
			game.ascent_phase = "fall"
			var before_fall: float = dl.clock.hour
			dl._update_clock(5.0)
			_expect(dl.clock.hour == before_fall, "la chute poussée par Sisyphe ne file pas vers la nuit")
			_expect(dl._day_target() == 1.0, "la chute poussée par Sisyphe baigne dans l'or de 18 h")
			game.ascent_phase = "summit_wait"
			_expect(dl._day_target() == 1.0, "le rocher qui attend au sommet baigne dans l'or de 18 h")
			game.ascent_phase = saved_phase
			game.player_fall = false
			dl._own_cycle = false
			dl.day_w = 1.0
			var golden: Dictionary = dl.shape(TimeOfDay.sample(3.0))
			_expect(absf(float(golden.sun_elevation) - 18.0) < 0.5, "l'or du jour remplace l'heure bleue (%.1f°)" % float(golden.sun_elevation))
			dl.day_w = 0.0
			game.event_panel.visible = true
			timer = 0.0
			step = 6
		6:
			timer += delta
			game.event_panel.visible = true
			if timer > 2.0:
				_expect(dl.cloud_w > 0.9, "un événement doit voiler le soleil (%.2f)" % dl.cloud_w)
				var plain: Dictionary = TimeOfDay.sample(0.0)
				var veiled: Dictionary = dl.shape(TimeOfDay.sample(0.0))
				_expect(float(veiled.sun_energy) < float(plain.sun_energy) * 0.7, "le nuage doit couvrir le soleil")
				game.event_panel.visible = false
				timer = 0.0
				step = 7
		7:
			timer += delta
			if timer > 3.0:
				_expect(dl._rays.is_empty(), "le rayon d'or doit disparaître")
				_expect(dl._bolts.is_empty(), "les éclairs doivent disparaître")
				step = 9
		9:
			if is_instance_valid(game):
				game.queue_free()
			_restore_player_saves()
			if failures.is_empty():
				print("DIVINE_LIGHT_TEST_OK")
				quit(0)
			else:
				for failure in failures:
					printerr("DIVINE_LIGHT_TEST_FAIL: " + failure)
				quit(1)
	return false

func _check_shape_rules() -> void:
	var night := TimeOfDay.at_hour(0.5)
	_expect(float(night.stars) > 0.99, "la nuit a des étoiles")
	_expect(float(night.sun_energy) < 1.0, "la nuit n'a que la lune")
	var dawn := TimeOfDay.at_hour(6.2)
	_expect(absf(float(dawn.sun_elevation) - 5.0) < 0.01, "l'aube a un soleil à 5°")
	var half := TimeOfDay.blend(TimeOfDay.sample(0.0), TimeOfDay.NIGHT, 0.5)
	_expect(float(half.stars) > 0.4 and float(half.stars) < 0.6, "le mélange est progressif")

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

extends SceneTree

# Sound design : bus créés, sons existants routés sur SFX, ambiance qui suit
# l'heure, nuit pendant la chute, musique muette à la chute, tambour sur le
# temps parfait de la cadence, sourdine en pause, et aucune donnée de jeu touchée.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/sound_design_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp", "user://audio_mix.cfg"]

var failures: Array[String] = []
var game
var sound
var t := 0.0
var started := false
var stashed := {}
var step := 0
var heaves := 0
var next_heave := 0.0
var drum_before := 0
var quit_code := -1
var quit_frames := 0

func _process(delta: float) -> bool:
	if quit_code >= 0:
		# Laisser le serveur audio libérer les lectures avant de quitter.
		quit_frames += 1
		if quit_frames > 10:
			quit(quit_code)
		return false
	if not started:
		started = true
		_stash()
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
		game.tutorial_panel.visible = false
		return false
	t += delta
	if sound == null:
		sound = game.get_node_or_null("SoundDesign")
		if sound == null:
			failures.append("nœud SoundDesign absent")
			_finish()
			return false
	match step:
		0:
			if t > 2.0:
				for bus_name in ["SFX", "Ambiance", "Musique"]:
					_expect(AudioServer.get_bus_index(bus_name) >= 0, "bus %s absent" % bus_name)
				_expect(sound.streams.size() >= 16, "échantillons chargés : %d" % sound.streams.size())
				for child in game.push_feedback.get_children():
					if child is AudioStreamPlayer:
						_expect(child.bus == "SFX", "un son de poussée n'est pas sur le bus SFX")
				_expect(sound.ambience_gains["amb_cicadas"] > 0.4, "les cigales devraient chanter à 16 h (%.2f)" % sound.ambience_gains["amb_cicadas"])
				_expect(sound.ambience_gains["amb_high_wind"] < 0.2, "pas de vent froid au pied")
				# Heure bleue.
				sound.state_override["time_of_day_from_distance"] = 3.0
				step = 1
				t = 0.0
		1:
			if t > 5.0:
				_expect(sound.mood_index == 3, "humeur de l'heure bleue attendue (%d)" % sound.mood_index)
				_expect(sound.ambience_gains["amb_high_wind"] > sound.ambience_gains["amb_cicadas"], "le vent des cimes devrait couvrir les cigales")
				sound.state_override.erase("time_of_day_from_distance")
				sound.state_override["ascent_phase"] = "fall"
				step = 2
				t = 0.0
		2:
			if t > 2.0:
				_expect(sound.music_gain < 0.05, "la musique devrait se taire pendant la chute (%.2f)" % sound.music_gain)
				_expect(sound.ambience_gains["amb_cicadas"] < 0.1, "plus de cigales la nuit")
				sound.state_override["ascent_phase"] = "descent"
				step = 3
				t = 0.0
		3:
			if t > 1.0:
				sound.state_override.erase("ascent_phase")
				step = 4
				t = 0.0
		4:
			# Aube puis poussée en rythme : le tambour doit tomber sur chaque temps parfait.
			if t > 2.5 and drum_before == 0:
				_expect(sound.dawn_steps.is_empty(), "le motif de l'aube aurait dû jouer")
				drum_before = sound.drum_hits + 1
			if drum_before > 0 and t >= next_heave and heaves < 6:
				game._heave()
				heaves += 1
				next_heave = t + 0.8
			if heaves >= 6 and t > next_heave + 0.3:
				var hits: int = sound.drum_hits - (drum_before - 1)
				_expect(hits >= 5, "le tambour devrait marquer la cadence (%d coups)" % hits)
				_expect(sound.signal_metronome, "le tambour devrait suivre le signal cadence_window_opened")
				game.hazard_hit.emit()
				game.offering_taken.emit("Athéna")
				game.summit_reached.emit(1, 600.0)
				for i in 4:
					game.fall_bounce.emit(i, 0.5 * i)
				game.furrow_depth.emit(0.9)
				# Cri de révolte (appel direct : le signal arrive avec la V15.40).
				sound.state_override["ascent_phase"] = "fall"
				sound._process(0.016)
				for i in 3:
					sound._on_revolt_cry(i, true)
				sound.state_override.erase("ascent_phase")
				sound._process(0.016)
				_expect(int(sound.event_counts.get("perfect_fall", 0)) == 1, "la chute parfaite devrait finir sur le chœur")
				for key in ["hazard", "offering", "summit", "furrow"]:
					_expect(sound.event_counts[key] >= 1, "événement %s non sonorisé" % key)
				_expect(sound.event_counts["bounce"] >= 4, "rebonds de la chute non sonorisés")
				sound.state_override["game_paused"] = true
				step = 5
				t = 0.0
		5:
			if t > 0.2:
				var music := AudioServer.get_bus_index("Musique")
				var ambience := AudioServer.get_bus_index("Ambiance")
				_expect(sound.music_lowpass != null and sound.music_lowpass.cutoff_hz < 2000.0, "la musique devrait être étouffée en pause")
				sound.state_override.erase("game_paused")
				var paused_db := AudioServer.get_bus_volume_db(ambience)
				step = 6
				t = 0.0
				_expect(paused_db < -20.0, "l'ambiance devrait baisser en pause (%.1f dB)" % paused_db)
				_expect(music >= 0, "bus Musique")
		6:
			if t > 0.2:
				game.audio_volume_step = 0
				step = 7
				t = 0.0
		7:
			if t > 0.2:
				_expect(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Musique")) <= -79.0, "volume coupé : la musique devrait se taire")
				game.audio_volume_step = 2
				step = 8
				t = 0.0
		8:
			# Mixage : curseurs dans les Paramètres, effet sur les bus, fichier à part.
			if t > 0.2:
				_expect(sound.mix_ui_built and sound.mix_sliders.size() == 3, "les curseurs de mixage devraient être dans les Paramètres")
				var box: Node = game.settings_audio_button.get_parent()
				_expect(box.get_node_or_null("Mix_music") != null, "ligne Musique absente du panneau")
				var music := AudioServer.get_bus_index("Musique")
				var before := AudioServer.get_bus_volume_db(music)
				sound.mix_sliders["music"].value = 40
				sound.mix_sliders["effects"].value = 0
				sound._process(0.016)
				_expect(AudioServer.get_bus_volume_db(music) < before - 5.0, "baisser la musique devrait baisser son bus")
				_expect(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX")) <= -79.0, "effets à 0 : bus SFX coupé")
				_expect(FileAccess.file_exists("user://audio_mix.cfg"), "le mixage devrait être enregistré à part")
				sound.mix = {}
				sound.load_mix()
				_expect(int(sound.mix["music"]) == 40 and int(sound.mix["ambience"]) == 80, "mixage relu : %s" % str(sound.mix))
				_expect(not FileAccess.get_file_as_string("user://sisyphus_save.json").contains("audio_mix"), "la sauvegarde de partie ne doit pas changer")
				_finish()
	return false

func _expect(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)

func _finish() -> void:
	# Pas de queue_free : la fermeture de l'arbre libère le jeu et ses lectures audio.
	_restore()
	if failures.is_empty():
		print("SOUND_DESIGN_TEST_OK")
		quit_code = 0
	else:
		for f in failures:
			print("ÉCHEC : " + f)
		quit_code = 1

func _stash() -> void:
	for path in SAVE_FILES:
		if FileAccess.file_exists(path):
			stashed[path] = FileAccess.get_file_as_bytes(path)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _restore() -> void:
	for path in SAVE_FILES:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for path in stashed:
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_buffer(stashed[path])
		file.close()

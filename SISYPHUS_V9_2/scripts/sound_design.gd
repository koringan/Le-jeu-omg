extends Node

# Sound design — DA « Une journée d'Hellade ».
#
# Nœud autonome, enfant de main : il LIT l'état du jeu à chaque image
# (phase du cycle, distance, heure, cadence, pause, volume) et ne modifie
# aucune donnée de jeu ni de sauvegarde.
#
# - Bus : SFX, Ambiance, Musique (réverbe + passe-bas pour la pause).
# - Ambiance qui suit l'heure de la DA : cigales et oiseaux à 16 h, brise du
#   soir, grillons au coucher, vent froid à l'heure bleue ; la chute et la
#   redescente sont la nuit (grillons, vent, chouette) ; l'aube revient au
#   pied (oiseaux et motif de lyre montant).
# - Musique générative par zone : lyre pincée, bourdon d'aulos, en modes
#   grecs (dorien, éolien, phrygien, lydien). Elle se tait pendant la chute.
# - Métronome de la cadence : quand Sisyphe pousse en rythme, le tambour
#   frappe SUR le prochain temps parfait (centre de la fenêtre) et la lyre
#   se cale dessus ; la série monte → tambour doublé, puis aulos à ×10.
#   Depuis la V15.36, le tambour est planifié par le signal
#   cadence_window_opened (il tombe sur le temps, il ne répond pas au coup).
# - Événements (signaux de main) : éboulis heurté, offrande de chaque dieu,
#   sommet atteint, rebonds sourds de la chute (crescendo).
# - Sillon (V15.37) : dans l'ornière des montées passées, le bourdon se pose
#   et s'épaissit ; on y entre sur une note, on en sort sur une autre.
# - Cri de révolte (V15.40, signal revolt_cry) : chaque cri réussi est un
#   « HA ! » d'hommes, plus aigu à chaque temps, avec un coup de tambour ; une
#   chute parfaite (tous les cris réussis) se termine sur un chœur tenu.
#
# - Mixage (V15.62) : trois curseurs Musique / Ambiance / Effets ajoutés au
#   panneau Paramètres, gardés dans user://audio_mix.cfg (fichier à part : la
#   sauvegarde de partie n'est pas touchée). Ils s'ajoutent au réglage
#   historique audio_volume_step, qui reste le volume général.
#
# Les échantillons sont synthétisés par tools/generate_sound_design.py (CC0).

const PushCadence = preload("res://scripts/push_cadence.gd")
const AUDIO_DIR := "res://assets/audio/"
const BUS_SFX := "SFX"
const BUS_AMBIENCE := "Ambiance"
const BUS_MUSIC := "Musique"

# Gain de chaque couche d'ambiance par heure (positions 0 à 3 de TimeOfDay).
const AMBIENCE_KEYS := {
	"amb_breeze": [0.7, 0.85, 0.55, 0.25],
	"amb_cicadas": [1.0, 0.5, 0.04, 0.0],
	"amb_crickets": [0.0, 0.2, 0.85, 0.45],
	"amb_high_wind": [0.04, 0.1, 0.35, 0.9],
}
# La nuit (chute, redescente).
const AMBIENCE_NIGHT := {"amb_breeze": 0.2, "amb_cicadas": 0.0, "amb_crickets": 0.75, "amb_high_wind": 0.55}
const AMBIENCE_FALL := {"amb_breeze": 0.1, "amb_cicadas": 0.0, "amb_crickets": 0.25, "amb_high_wind": 1.0}

# Une humeur par zone : tonique (Hz), mode (demi-tons), tempo propre, densité de notes,
# registre (degrés), présence du bourdon et de l'aulos.
const MOODS := [
	{"root": 146.83, "mode": [0, 2, 3, 5, 7, 9, 10], "beat": 0.84, "density": 0.5, "low": -2, "high": 9, "drone": 0.32, "aulos": 0.15}, # ré dorien
	{"root": 110.0, "mode": [0, 2, 3, 5, 7, 8, 10], "beat": 0.95, "density": 0.38, "low": 0, "high": 11, "drone": 0.36, "aulos": 0.3}, # la éolien
	{"root": 164.81, "mode": [0, 1, 3, 5, 7, 8, 10], "beat": 1.05, "density": 0.32, "low": -3, "high": 8, "drone": 0.42, "aulos": 0.35}, # mi phrygien
	{"root": 146.83, "mode": [0, 2, 4, 6, 7, 9, 11], "beat": 1.2, "density": 0.28, "low": 3, "high": 13, "drone": 0.2, "aulos": 0.0}, # ré lydien, aérien
]
const LYRE_SAMPLES := {"lyre_d3": 146.83, "lyre_a3": 220.0, "lyre_d4": 293.66}
const DRONE_FREQ := 146.83
const AULOS_NOTE_FREQ := 220.0
const LYRE_VOICES := 6
const MIX_PATH := "user://audio_mix.cfg"
const MIX_DEFAULTS := {"music": 80, "ambience": 80, "effects": 100}
const MIX_LABELS := {"music": "Musique", "ambience": "Ambiance", "effects": "Effets"}

var main: Node
var rng := RandomNumberGenerator.new()
var streams: Dictionary = {}
var ambience_players: Dictionary = {}
var ambience_gains: Dictionary = {}
var oneshot_player: AudioStreamPlayer
var lyre_players: Array[AudioStreamPlayer] = []
var lyre_next := 0
var drone_players: Array[AudioStreamPlayer] = []
var drone_active := 0
var drone_gains := [0.0, 0.0]
var aulos_player: AudioStreamPlayer
var drum_player: AudioStreamPlayer
var tek_player: AudioStreamPlayer

var music_gain := 0.0
var mood_index := -1
var beat_timer := 0.0
var beat_count := 0
var degree := 0
var phrase_rest := false
var last_phase := ""
var bird_timer := 4.0
var owl_timer := 20.0
var cadence_prev_since := 99.0
var tek_delay := -1.0
var dawn_steps: Array = []
var dawn_timer := 0.0
var dawn_mood := 0
var current_volume_step := -1
var mix: Dictionary = MIX_DEFAULTS.duplicate()
var mix_dirty := true
var mix_sliders: Dictionary = {}
var mix_ui_built := false
var paused_mix := false
var music_lowpass: AudioEffectLowPassFilter
# Tests : valeurs imposées à la place de l'état lu dans main (clé = nom de variable).
var state_override: Dictionary = {}
var drum_hits := 0
var audible := DisplayServer.get_name() != "headless"
var event_player: AudioStreamPlayer
var event_player_2: AudioStreamPlayer
var drum_due := -1.0
var signal_metronome := false
var event_counts := {"hazard": 0, "offering": 0, "summit": 0, "bounce": 0, "furrow": 0}
var furrow_target := 0.0
var furrow_level := 0.0
var furrow_silence := 0.0
var in_furrow := false
var event_player_3: AudioStreamPlayer
var cry_success := 0
var cry_missed := 0

func _init() -> void:
	name = "SoundDesign"

func _ready() -> void:
	main = get_parent()
	rng.seed = 1729
	load_mix()
	_setup_buses()
	_load_streams()
	_build_players()
	_route_existing_sfx()
	_connect_game_signals()

# --- Bus -------------------------------------------------------------------

func _ensure_bus(bus_name: String) -> int:
	var index := AudioServer.get_bus_index(bus_name)
	if index == -1:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus_name)
		AudioServer.set_bus_send(index, "Master")
	return index

func _setup_buses() -> void:
	_ensure_bus(BUS_SFX)
	_ensure_bus(BUS_AMBIENCE)
	var music := _ensure_bus(BUS_MUSIC)
	if AudioServer.get_bus_effect_count(music) == 0:
		var reverb := AudioEffectReverb.new()
		reverb.room_size = 0.72
		reverb.damping = 0.55
		reverb.spread = 0.8
		reverb.wet = 0.3
		reverb.dry = 0.85
		AudioServer.add_bus_effect(music, reverb)
		music_lowpass = AudioEffectLowPassFilter.new()
		music_lowpass.cutoff_hz = 20000.0
		AudioServer.add_bus_effect(music, music_lowpass)
	else:
		for i in AudioServer.get_bus_effect_count(music):
			var effect := AudioServer.get_bus_effect(music, i)
			if effect is AudioEffectLowPassFilter:
				music_lowpass = effect

# Les sons existants (poussée, interface) passent par le bus SFX, sans changer leur volume.
func _route_existing_sfx() -> void:
	var sources: Array = []
	var feedback = main.get("push_feedback")
	if is_instance_valid(feedback):
		sources.append_array(feedback.get_children())
	var sfx = main.get("sfx_player")
	if is_instance_valid(sfx):
		sources.append(sfx)
	for node in sources:
		if node is AudioStreamPlayer:
			node.bus = BUS_SFX

# --- Chargement ------------------------------------------------------------

func _load_streams() -> void:
	var names := ["owl", "aulos_drone", "aulos_note", "drum_dum", "drum_tek", "bird_1", "bird_2", "bird_3", "bird_4", "fall_thud", "rock_crash", "revolt_cry", "chorus_swell"]
	names.append_array(AMBIENCE_KEYS.keys())
	names.append_array(LYRE_SAMPLES.keys())
	for stream_name in names:
		var path: String = AUDIO_DIR + stream_name + ".ogg"
		if not ResourceLoader.exists(path):
			continue
		var stream = load(path)
		if stream is AudioStreamOggVorbis:
			if stream_name.begins_with("amb_") or stream_name == "aulos_drone":
				stream.loop = true
			streams[stream_name] = stream

# Sans affichage (CI), le pilote audio factice ne libère jamais les lectures :
# on garde toute la logique mais on ne lance aucun son.
func _start(player: AudioStreamPlayer, from_position: float = 0.0) -> void:
	if audible:
		player.play(from_position)

func _make_player(bus_name: String, stream: AudioStream = null) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = bus_name
	player.stream = stream
	player.volume_db = -80.0
	add_child(player)
	return player

func _build_players() -> void:
	for layer in AMBIENCE_KEYS.keys():
		if not streams.has(layer):
			continue
		var player := _make_player(BUS_AMBIENCE, streams[layer])
		ambience_players[layer] = player
		ambience_gains[layer] = 0.0
		_start(player, rng.randf_range(0.0, 8.0))
	oneshot_player = _make_player(BUS_AMBIENCE)
	for i in LYRE_VOICES:
		lyre_players.append(_make_player(BUS_MUSIC))
	for i in 2:
		var drone := _make_player(BUS_MUSIC, streams.get("aulos_drone"))
		drone_players.append(drone)
	aulos_player = _make_player(BUS_MUSIC, streams.get("aulos_note"))
	drum_player = _make_player(BUS_MUSIC, streams.get("drum_dum"))
	tek_player = _make_player(BUS_MUSIC, streams.get("drum_tek"))
	event_player = _make_player(BUS_SFX)
	event_player_2 = _make_player(BUS_SFX)
	event_player_3 = _make_player(BUS_SFX)

# --- Boucle ----------------------------------------------------------------

func _process(delta: float) -> void:
	if not is_instance_valid(main):
		return
	var paused := bool(_read("game_paused")) if _read("game_paused") != null else false
	_apply_volume(paused)
	if not mix_ui_built:
		_try_build_mix_ui()
	var phase: String = str(_read("ascent_phase")) if _read("ascent_phase") != null else "climb"
	var time_position := _time_position()
	if phase != last_phase:
		_on_phase_changed(last_phase, phase)
		last_phase = phase
	_update_ambience(delta, phase, time_position)
	if paused:
		return
	_update_oneshots(delta, phase, time_position)
	_update_music(delta, phase, time_position)
	_update_dawn(delta)

func _read(key: String):
	if state_override.has(key):
		return state_override[key]
	return main.get(key)

func _time_position() -> float:
	var position = _read("time_of_day_from_distance")
	if position == null or float(position) < 0.0:
		return 0.0
	return clampf(float(position), 0.0, 3.0)

func _apply_volume(paused: bool) -> void:
	var step = _read("audio_volume_step")
	var volume_step := clampi(int(step) if step != null else 2, 0, 3)
	if volume_step != current_volume_step or paused != paused_mix or mix_dirty:
		current_volume_step = volume_step
		paused_mix = paused
		mix_dirty = false
		var base_db: float = [-80.0, -18.0, -10.0, -4.0][volume_step]
		var ambience := AudioServer.get_bus_index(BUS_AMBIENCE)
		var music := AudioServer.get_bus_index(BUS_MUSIC)
		var sfx := AudioServer.get_bus_index(BUS_SFX)
		if ambience >= 0:
			AudioServer.set_bus_volume_db(ambience, base_db - 6.0 - (8.0 if paused else 0.0) + _mix_db("ambience"))
		if music >= 0:
			AudioServer.set_bus_volume_db(music, base_db - 5.0 - (6.0 if paused else 0.0) + _mix_db("music"))
		if sfx >= 0:
			# Les effets règlent déjà leur volume sur audio_volume_step : le bus n'ajoute que le curseur.
			AudioServer.set_bus_volume_db(sfx, _mix_db("effects"))
		if music_lowpass != null:
			music_lowpass.cutoff_hz = 900.0 if paused else 20000.0

# --- Mixage ----------------------------------------------------------------

func _mix_db(key: String) -> float:
	var percent := clampi(int(mix.get(key, MIX_DEFAULTS[key])), 0, 100)
	return -80.0 if percent == 0 else linear_to_db(float(percent) / 100.0)

func set_mix(key: String, percent: int) -> void:
	if not MIX_DEFAULTS.has(key):
		return
	mix[key] = clampi(percent, 0, 100)
	mix_dirty = true
	save_mix()

func load_mix() -> void:
	mix = MIX_DEFAULTS.duplicate()
	if not FileAccess.file_exists(MIX_PATH):
		return
	var config := ConfigFile.new()
	if config.load(MIX_PATH) != OK:
		return
	for key in MIX_DEFAULTS.keys():
		var value = config.get_value("mix", key, MIX_DEFAULTS[key])
		if value is int or value is float:
			mix[key] = clampi(int(value), 0, 100)
	mix_dirty = true

func save_mix() -> void:
	var config := ConfigFile.new()
	for key in mix.keys():
		config.set_value("mix", key, mix[key])
	config.save(MIX_PATH)

# Les curseurs vont dans le panneau Paramètres de main, juste après le bouton
# de volume. Le panneau est construit après ce nœud : on réessaie à chaque image.
func _try_build_mix_ui() -> void:
	var anchor = main.get("settings_audio_button")
	if not (anchor is Button) or not is_instance_valid(anchor):
		return
	var box: Node = anchor.get_parent()
	if box == null:
		return
	mix_ui_built = true
	var index: int = anchor.get_index() + 1
	for key in ["music", "ambience", "effects"]:
		var row := HBoxContainer.new()
		row.name = "Mix_" + key
		var label := Label.new()
		label.text = MIX_LABELS[key]
		label.custom_minimum_size = Vector2(110, 0)
		row.add_child(label)
		var slider := HSlider.new()
		slider.min_value = 0
		slider.max_value = 100
		slider.step = 5
		slider.value = mix[key]
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.custom_minimum_size = Vector2(0, 26)
		slider.focus_mode = Control.FOCUS_NONE
		row.add_child(slider)
		var value_label := Label.new()
		value_label.text = "%d %%" % int(mix[key])
		value_label.custom_minimum_size = Vector2(52, 0)
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(value_label)
		slider.value_changed.connect(func(v: float) -> void:
			value_label.text = "%d %%" % int(v)
			set_mix(key, int(v)))
		box.add_child(row)
		box.move_child(row, index)
		index += 1
		mix_sliders[key] = slider

# --- Ambiance --------------------------------------------------------------

func _ambience_target(layer: String, phase: String, time_position: float) -> float:
	if phase == "fall":
		return AMBIENCE_FALL.get(layer, 0.0)
	if phase == "descent":
		return AMBIENCE_NIGHT.get(layer, 0.0)
	var keys: Array = AMBIENCE_KEYS[layer]
	var i := int(floorf(time_position))
	var j := mini(i + 1, keys.size() - 1)
	return lerpf(keys[i], keys[j], time_position - float(i))

func _update_ambience(delta: float, phase: String, time_position: float) -> void:
	# Fondu lent : l'heure change en quelques secondes, la nuit tombe plus vite.
	var rate := 1.2 if phase == "fall" else 0.35
	for layer in ambience_players.keys():
		var target := _ambience_target(layer, phase, time_position)
		var gain: float = ambience_gains[layer]
		gain = move_toward(gain, target, delta * rate)
		ambience_gains[layer] = gain
		var player: AudioStreamPlayer = ambience_players[layer]
		player.volume_db = linear_to_db(maxf(gain, 0.0001))

func _update_oneshots(delta: float, phase: String, time_position: float) -> void:
	bird_timer -= delta
	owl_timer -= delta
	var day := phase == "climb" and time_position < 1.7
	if bird_timer <= 0.0:
		bird_timer = rng.randf_range(5.0, 16.0)
		if day:
			_play_oneshot("bird_%d" % rng.randi_range(1, 4), 1.0 - time_position / 1.9, rng.randf_range(0.9, 1.12))
	var night := phase == "descent" or (phase == "climb" and time_position > 2.6)
	if owl_timer <= 0.0:
		owl_timer = rng.randf_range(22.0, 48.0)
		if night:
			_play_oneshot("owl", 0.55, rng.randf_range(0.95, 1.03))

func _play_oneshot(stream_name: String, gain: float, pitch: float) -> void:
	if not streams.has(stream_name) or gain <= 0.02:
		return
	oneshot_player.stream = streams[stream_name]
	oneshot_player.pitch_scale = pitch
	oneshot_player.volume_db = linear_to_db(gain) - 4.0
	_start(oneshot_player)

# --- Musique ---------------------------------------------------------------

# V15.59 — La dernière chute est la sienne : le chœur monte quand Sisyphe pousse lui-même le rocher.
func play_chorus() -> void:
	_event("chorus_swell", 1.0, 1.0, false, event_player_3)

func _on_phase_changed(previous: String, phase: String) -> void:
	if previous == "fall":
		# Chute parfaite : tous les cris ont porté.
		if cry_success > 0 and cry_missed == 0:
			event_counts["perfect_fall"] = int(event_counts.get("perfect_fall", 0)) + 1
			_event("chorus_swell", 1.0, 1.0, false, event_player_3)
	if phase == "fall":
		cry_success = 0
		cry_missed = 0
	if phase == "climb" and previous == "descent":
		# Aube : les oiseaux reviennent, la lyre monte.
		bird_timer = 0.6
		dawn_steps = [0, 2, 4, 7]
		dawn_timer = 0.9
		dawn_mood = 0
		mood_index = 0
		degree = 0
		music_gain = 0.6

func _update_dawn(delta: float) -> void:
	if dawn_steps.is_empty():
		return
	dawn_timer -= delta
	if dawn_timer <= 0.0:
		dawn_timer = 0.32 if dawn_mood == 0 else 0.16
		var step: int = dawn_steps.pop_front()
		_pluck(MOODS[clampi(dawn_mood, 0, MOODS.size() - 1)], step, 0.75)

func _update_music(delta: float, phase: String, time_position: float) -> void:
	var target_gain := 1.0
	if phase == "fall":
		target_gain = 0.0
	elif phase == "descent":
		target_gain = 0.45
	music_gain = move_toward(music_gain, target_gain, delta * (1.4 if target_gain < music_gain else 0.25))

	var wanted_mood := clampi(int(roundf(time_position)), 0, MOODS.size() - 1)
	if wanted_mood != mood_index:
		_change_mood(wanted_mood)
	var mood: Dictionary = MOODS[mood_index]
	_update_drones(delta, mood, phase)

	var in_cadence := phase == "climb" and _update_cadence_beat(delta, mood)
	if in_cadence:
		beat_timer = mood["beat"]
		return
	if music_gain < 0.03:
		return
	beat_timer -= delta
	if beat_timer <= 0.0:
		beat_timer += mood["beat"] * (1.25 if phase == "descent" else 1.0)
		_on_beat(mood, phase, false)

func _change_mood(index: int) -> void:
	mood_index = index
	var mood: Dictionary = MOODS[index]
	degree = int(clampi(degree, mood["low"], mood["high"]))
	# Le bourdon change de tonique en fondu croisé.
	if drone_players.size() == 2 and streams.has("aulos_drone"):
		drone_active = 1 - drone_active
		var player: AudioStreamPlayer = drone_players[drone_active]
		var ratio: float = mood["root"] / DRONE_FREQ
		while ratio > 1.3:
			ratio *= 0.5
		player.pitch_scale = ratio
		if not player.playing:
			_start(player, rng.randf_range(0.0, 6.0))

func _update_drones(delta: float, mood: Dictionary, phase: String) -> void:
	_update_furrow(delta, mood, phase)
	for i in drone_players.size():
		var target: float = mood["drone"] * music_gain * (1.0 + 0.8 * furrow_level) if i == drone_active else 0.0
		if phase == "descent":
			target *= 0.5
		drone_gains[i] = move_toward(drone_gains[i], target, delta * 0.18)
		var player: AudioStreamPlayer = drone_players[i]
		player.volume_db = linear_to_db(maxf(drone_gains[i], 0.0001)) - 3.0
		if drone_gains[i] <= 0.0005 and i != drone_active and player.playing:
			player.stop()

# Un temps de la musique : la lyre joue (ou se tait) selon la densité de la zone.
func _on_beat(mood: Dictionary, phase: String, from_cadence: bool) -> void:
	var phrase_beat := beat_count % 8
	if phrase_beat == 0:
		phrase_rest = not from_cadence and rng.randf() < 0.22
		if not phrase_rest and rng.randf() < mood["aulos"] and phase == "climb":
			_aulos(mood, [0, 4, 3][rng.randi_range(0, 2)], 0.5)
	beat_count += 1
	if phrase_rest:
		return
	var density: float = mood["density"] * (0.5 if phase == "descent" else 1.0)
	if from_cadence:
		density = maxf(density, 0.62)
	if phrase_beat == 0:
		_pluck(mood, _closest_root(mood), 0.85)
		if rng.randf() < 0.5:
			_pluck(mood, _closest_root(mood) + 4, 0.45)
		return
	if rng.randf() > density:
		return
	# Marche aléatoire sur les degrés, avec retour vers la tonique en fin de phrase.
	var step: int = [-2, -1, -1, 1, 1, 2, 3][rng.randi_range(0, 6)]
	if phrase_beat >= 6:
		step = -signi(degree - _closest_root(mood)) if degree != _closest_root(mood) else 0
	degree = clampi(degree + step, mood["low"], mood["high"])
	_pluck(mood, degree, rng.randf_range(0.5, 0.8))

func _closest_root(mood: Dictionary) -> int:
	var roots := [0, 7, 14]
	var best := 0
	for r in roots:
		if r >= mood["low"] and r <= mood["high"] and absi(r - degree) < absi(best - degree):
			best = r
	return best

func _degree_freq(mood: Dictionary, deg: int) -> float:
	var mode: Array = mood["mode"]
	var octave := int(floorf(float(deg) / float(mode.size())))
	var index := deg - octave * mode.size()
	var semis: int = mode[index] + 12 * octave
	return mood["root"] * pow(2.0, semis / 12.0)

func _pluck(mood: Dictionary, deg: int, velocity: float) -> void:
	_pluck_freq(_degree_freq(mood, deg), velocity)

func _pluck_freq(freq: float, velocity: float) -> void:
	if lyre_players.is_empty():
		return
	var best_name := ""
	var best_ratio := 0.0
	for sample_name in LYRE_SAMPLES.keys():
		if not streams.has(sample_name):
			continue
		var ratio: float = freq / LYRE_SAMPLES[sample_name]
		if best_name == "" or absf(log(ratio)) < absf(log(best_ratio)):
			best_name = sample_name
			best_ratio = ratio
	if best_name == "":
		return
	var player := lyre_players[lyre_next]
	lyre_next = (lyre_next + 1) % lyre_players.size()
	player.stream = streams[best_name]
	player.pitch_scale = best_ratio
	player.volume_db = linear_to_db(maxf(velocity * music_gain, 0.0001)) - 2.0
	_start(player)

func _aulos(mood: Dictionary, deg: int, velocity: float) -> void:
	if not streams.has("aulos_note") or music_gain < 0.05:
		return
	var ratio := _degree_freq(mood, deg) / AULOS_NOTE_FREQ
	while ratio > 1.6:
		ratio *= 0.5
	while ratio < 0.6:
		ratio *= 2.0
	aulos_player.pitch_scale = ratio
	aulos_player.volume_db = linear_to_db(velocity * music_gain) - 6.0
	_start(aulos_player)

# --- Métronome de la cadence ----------------------------------------------

# Renvoie vrai si le joueur pousse en rythme : le tempo de la musique suit alors
# la cadence et le tambour frappe sur le temps parfait (centre de la fenêtre).
func _update_cadence_beat(delta: float, mood: Dictionary) -> bool:
	var cadence = main.get("cadence")
	if cadence == null:
		return false
	var since := float(cadence.get("since"))
	var streak := int(cadence.get("streak"))
	var center_value = cadence.get("center")
	var center := float(center_value) if center_value != null else (PushCadence.WINDOW_START + PushCadence.WINDOW_END) * 0.5
	if tek_delay >= 0.0:
		tek_delay -= delta
		if tek_delay < 0.0:
			_drum(tek_player, 0.35 + streak * 0.03, rng.randf_range(0.96, 1.04))
	var crossed := false
	if signal_metronome:
		if drum_due >= 0.0:
			drum_due -= delta
			if drum_due < 0.0:
				crossed = since < PushCadence.LATE_LIMIT
	else:
		crossed = cadence_prev_since < center and since >= center
	cadence_prev_since = since
	var active := since < PushCadence.LATE_LIMIT and (streak > 0 or since < center + 0.05)
	if not active:
		return false
	if crossed:
		drum_hits += 1
		_drum(drum_player, 0.55 + minf(streak, 10) * 0.04, 1.0 + minf(streak, 10) * 0.006)
		if streak >= 5:
			tek_delay = center * 0.5
		_on_beat(mood, "climb", true)
		if streak >= PushCadence.MAX_STREAK and beat_count % 4 == 1:
			_aulos(mood, 4, 0.8)
	return true

# --- Événements de jeu ----------------------------------------------------

func _connect_game_signals() -> void:
	var links := {
		"cadence_window_opened": _on_cadence_window_opened,
		"hazard_hit": _on_hazard_hit,
		"offering_taken": _on_offering_taken,
		"summit_reached": _on_summit_reached,
		"fall_bounce": _on_fall_bounce,
		"furrow_depth": _on_furrow_depth,
		"revolt_cry": _on_revolt_cry,
	}
	for signal_name in links.keys():
		if main.has_signal(signal_name) and not main.is_connected(signal_name, links[signal_name]):
			main.connect(signal_name, links[signal_name])
	signal_metronome = main.has_signal("cadence_window_opened")

func _sfx_db() -> float:
	return [-80.0, -18.0, -10.0, -4.0][maxi(current_volume_step, 0)]

func _event(stream_name: String, gain_db: float, pitch: float, second := false, player_override: AudioStreamPlayer = null) -> void:
	if not streams.has(stream_name) or current_volume_step <= 0:
		return
	var player := event_player_2 if second else event_player
	if player_override != null:
		player = player_override
	player.stream = streams[stream_name]
	player.pitch_scale = pitch
	player.volume_db = _sfx_db() + gain_db
	_start(player)

func _on_cadence_window_opened(seconds_until_center: float) -> void:
	drum_due = maxf(0.0, seconds_until_center)

func _on_hazard_hit() -> void:
	event_counts["hazard"] += 1
	_event("rock_crash", 0.0, rng.randf_range(0.9, 1.06))
	# La musique trébuche : un accord grave et dissonant (seconde mineure).
	if mood_index >= 0:
		var mood: Dictionary = MOODS[mood_index]
		_pluck(mood, mood["low"], 0.7)
		_pluck_freq(_degree_freq(mood, mood["low"]) * pow(2.0, 1.0 / 12.0), 0.5)

# Chaque dieu a son geste : Zeus frappe, Athéna chante (aulos), Hermès file,
# Perséphone descend.
func _on_offering_taken(god: String) -> void:
	event_counts["offering"] += 1
	if mood_index < 0:
		return
	var mood: Dictionary = MOODS[mood_index]
	var r := _closest_root(mood)
	match god:
		"Zeus":
			_drum(drum_player, 0.9, 0.85)
			dawn_steps = [r, r + 4, r + 7]
		"Athéna":
			_aulos(mood, r + 4, 0.9)
			dawn_steps = [r + 2, r + 4]
		"Hermès":
			dawn_steps = [r, r + 2, r + 4, r + 5, r + 7]
		_:
			dawn_steps = [r + 7, r + 5, r + 3, r]
	dawn_timer = 0.0
	dawn_mood = mood_index

func _on_summit_reached(_summit_index: int, _height_m: float) -> void:
	event_counts["summit"] += 1
	if mood_index < 0:
		return
	var mood: Dictionary = MOODS[mood_index]
	var r := _closest_root(mood)
	_drum(drum_player, 1.0, 0.8)
	_drum(tek_player, 0.6, 1.0)
	for deg in [r, r + 4, r + 7]:
		_pluck(mood, deg, 0.9)
	_aulos(mood, r + 7, 1.0)

# Sillon : profondeur × proximité (0 à 1), émise à chaque tranche de 10 m sous le record.
func _on_furrow_depth(depth: float) -> void:
	event_counts["furrow"] += 1
	furrow_target = clampf(depth, 0.0, 1.0)
	furrow_silence = 0.0

func _update_furrow(delta: float, mood: Dictionary, phase: String) -> void:
	# Plus de signal (au-dessus du record, chute, redescente) : on sort du sillon.
	furrow_silence += delta
	if furrow_silence > 3.0 or phase != "climb":
		furrow_target = 0.0
	furrow_level = move_toward(furrow_level, furrow_target, delta * 0.6)
	if not in_furrow and furrow_level > 0.5:
		in_furrow = true
		_pluck(mood, _closest_root(mood) + 7, 0.55)
	elif in_furrow and furrow_level < 0.2:
		in_furrow = false
		_pluck(mood, _closest_root(mood) + 6, 0.4)

# Cri de révolte : un temps par rebond (au plus 8), index depuis 0.
func _on_revolt_cry(index: int, success: bool) -> void:
	event_counts["cry"] = int(event_counts.get("cry", 0)) + 1
	if not success:
		cry_missed += 1
		return
	cry_success += 1
	var rise := minf(float(index), 8.0)
	_event("revolt_cry", -1.0 + rise * 0.6, 0.96 + rise * 0.035 + rng.randf_range(-0.01, 0.01), false, event_player_3)
	_event("drum_dum", -3.0 + rise * 0.5, 0.9 + rise * 0.02, true)

# Rebonds de la chute : coups sourds de plus en plus forts et graves.
func _on_fall_bounce(index: int, _time: float) -> void:
	event_counts["bounce"] += 1
	var strength := minf(1.0, 0.45 + 0.09 * float(index))
	_event("fall_thud", linear_to_db(strength) + 2.0, 1.08 - minf(index, 8) * 0.03, index % 2 == 1)

func _drum(player: AudioStreamPlayer, velocity: float, pitch: float) -> void:
	if player == null or player.stream == null or music_gain < 0.05:
		return
	player.pitch_scale = pitch
	player.volume_db = linear_to_db(minf(velocity, 1.0)) - 1.0
	_start(player)

func _exit_tree() -> void:
	for child in get_children():
		if child is AudioStreamPlayer:
			child.stop()
			child.stream = null
	streams.clear()

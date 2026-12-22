extends SceneTree

# Test headless du Dévers (idée n°8) : pas de dérive sur les replats ni avant le
# premier sommet, dérive vers l'aval du tronçon ensuite, sillon qui l'annule,
# dérapage au bord plafonné à 3 m et sans perte du record.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/devers_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]
const SlopeDevers = preload("res://scripts/slope_devers.gd")
const SlopeProfile = preload("res://scripts/slope_profile.gd")
const PathHazards = preload("res://scripts/path_hazards.gd")

var failures: Array[String] = []
var game
var step := 0
var timer := 0.0
var stashed := {}
var start_x := 0.0
var side := 0.0
var record := 0.0
var slip_at := 0.0
var other_m := 0.0

# 60 m = début de la première pente (sous le 1er sommet) ; on se place 10 m plus haut.
const PENTE_M := 70.0
const REPLAT_M := 20.0

func _process(delta: float) -> bool:
	match step:
		0:
			_stash_player_saves()
			_check_logic()
			game = load("res://scenes/main.tscn").instantiate()
			root.add_child(game)
			game.tutorial_panel.visible = false
			game.cadence_autoplay = false
			game.summit_count = 0
			_place(PENTE_M, 0.0)
			step = 1
		1:
			# Avant le premier sommet : aucune dérive.
			if _hold(delta, 2.0):
				_expect(absf(game.boulder.global_position.x) < 0.02, "avant le 1er sommet, le rocher ne doit pas dériver (x=%.2f)" % game.boulder.global_position.x)
				game.summit_count = 6
				_place(REPLAT_M, 0.0)
				step = 2
		2:
			# Replat : aucune dérive, même après plusieurs sommets.
			if _hold(delta, 2.0):
				_expect(absf(game.boulder.global_position.x) < 0.02, "sur un replat, le rocher ne doit pas dériver (x=%.2f)" % game.boulder.global_position.x)
				_place(PENTE_M, 0.0)
				side = SlopeDevers.band_side(PENTE_M, game.current_summit_m())
				# Un tronçon en pente sous le sommet, dans une tranche de l'autre côté.
				var m := PENTE_M
				while m < game.current_summit_m() - 5.0:
					m += 5.0
					if SlopeDevers.magnitude_at(m) > 0.0 and SlopeDevers.band_side(m, game.current_summit_m()) == -side and SlopeProfile.kind_at(m - 4.0) == SlopeProfile.kind_at(m):
						other_m = m
						break
				step = 3
		3:
			# Pente : le rocher glisse vers l'aval du tronçon.
			if _hold(delta, 3.0):
				var dx: float = game.boulder.global_position.x
				_expect(dx * side > 0.25, "sur une pente, le rocher doit dériver du côté du dévers (dx=%.2f, côté %.0f)" % [dx, side])
				_expect(absf(dx) < 2.0, "la dérive doit rester douce : petites corrections (dx=%.2f)" % dx)
				_place(PENTE_M, side * (game.hazards.LANE_MAX - 0.05))
				record = game.distance_m
				game.bracing = false
				step = 4
		4:
			# Au bord, Z tenu : dérapage, recul visible et plafonné, record intact.
			timer += delta
			_keep_climbing()
			game.active_push = true
			game.bracing = false
			if game.hazards.slips_this_climb >= 1 or timer > 3.0:
				slip_at = game.climb_position_m()
				_expect(game.hazards.edge_faith_multiplier() == 1.0, "après un dérapage, le bord ne rapporte plus de Foi")
				_expect(game.hazards.slips_this_climb == 1, "le rocher laissé au bord doit déraper une fois (%d)" % game.hazards.slips_this_climb)
				_expect(absf(game.boulder.global_position.x) < game.hazards.LANE_MAX - 0.4, "après le dérapage, Sisyphe recale le rocher vers l'intérieur")
				timer = 0.0
				step = 5
		5:
			timer += delta
			_keep_climbing()
			game.active_push = true
			game.bracing = false
			if timer >= SlopeDevers.SLIP_SLIDE_TIME + 0.05 and step == 5:
				var back: float = slip_at - game.climb_position_m()
				_expect(back > 0.8, "même Z tenu, le dérapage doit faire reculer le rocher (%.2f m)" % back)
				_expect(back <= SlopeDevers.SLIP_MAX_M + 0.3, "le recul d'un dérapage reste de 3 m au plus (%.2f m)" % back)
				_expect(game.distance_m >= record, "un dérapage ne doit jamais faire perdre le record")
				timer = 0.0
				step = 6
		6:
			# Réglage 3 : l'héroïque tient la ligne — ni dérive ni dérapage, bord payé.
			if timer == 0.0:
				_place(PENTE_M, side * (game.hazards.LANE_MAX - 0.05))
				game.hazards.edge_lock = 6.0
			timer += delta
			_keep_climbing()
			game.heroic_burst_timer = 4.0
			game.active_push = true
			game.bracing = false
			if timer >= 1.5:
				_expect(game.hazards.slips_this_climb == 0, "pendant l'héroïque, pas de dérapage (%d)" % game.hazards.slips_this_climb)
				_expect(is_zero_approx(game.hazards.devers_drift), "pendant l'héroïque, pas de dérive")
				if side < 0.0:
					_expect(game.hazards.edge_faith_multiplier() > 1.0, "pendant l'héroïque, le bord du ravin paie malgré le dérapage récent")
				game.heroic_burst_timer = 0.0
				timer = 0.0
				step = 7
		7:
			# Réglage 1 : une bascule ne revient jamais avant 12 s.
			if timer == 0.0:
				_place(other_m, 0.0)
				game.hazards.devers_side_since = 2.0
			timer += delta
			_keep_climbing()
			game.bracing = true
			if timer >= 0.5:
				_expect(game.hazards.devers_side == side, "pas de bascule moins de 12 s après la précédente")
				game.hazards.devers_side_since = SlopeDevers.MIN_SWITCH_SECONDS + 0.1
				timer = 0.0
				step = 8
		8:
			timer += delta
			_keep_climbing()
			game.bracing = true
			if timer >= 0.05 and timer < 0.1:
				_expect(game.hazards.devers_side == -side, "après 12 s, le dévers bascule")
				_expect(absf(game.hazards.devers_drift) < 0.5 * absf(SlopeDevers.drift(other_m, game.physical_speed, game.summit_count, 0.0, game.current_summit_m())), "après une bascule, la dérive remonte en douceur")
			if timer >= 0.1:
				step = 9
		9:
			if is_instance_valid(game):
				game.queue_free()
			_restore_player_saves()
			if failures.is_empty():
				print("DEVERS_TEST_OK")
				quit(0)
			else:
				for failure in failures:
					printerr("DEVERS_TEST_FAIL: " + failure)
				quit(1)
			step = 10
	return false

func _keep_climbing() -> void:
	if game.event_panel.visible:
		game.event_panel.visible = false
	game.stamina = 100000.0
	game.active_push = false

# Rocher calé (S) : il ne recule pas, la dérive à l'arrêt seule agit.
func _hold(delta: float, seconds: float) -> bool:
	timer += delta
	_keep_climbing()
	game.bracing = true
	if timer >= seconds:
		timer = 0.0
		return true
	return false

func _check_logic() -> void:
	_expect(SlopeDevers.ramp(0) == 0.0, "aucun dévers avant le 1er sommet")
	_expect(SlopeDevers.ramp(1) > 0.0 and SlopeDevers.ramp(1) < 0.5, "le dévers monte en douceur après le 1er sommet")
	_expect(SlopeDevers.ramp(10) == 1.0, "le dévers est plein après quelques sommets")
	for p in [0.0, 30.0, 520.0, 1470.0]:
		_expect(SlopeDevers.drift_at(p) == 0.0, "aucun dévers sur le replat à %.0f m" % p)
	# Réglage 2 : le sillon est un rail à moitié (FURROW_HOLD_MAX), jamais une annulation.
	var free_drift := absf(SlopeDevers.drift(PENTE_M, 1.0, 6, 0.0))
	_expect(absf(absf(SlopeDevers.drift(PENTE_M, 1.0, 6, 1.0)) - (1.0 - SlopeDevers.FURROW_HOLD_MAX) * free_drift) < 0.001, "un sillon plein ne retient que la moitié du dévers")
	_expect(absf(SlopeDevers.drift(PENTE_M, 1.0, 6, 1.0)) > 0.0, "dans le sillon, Q/D gardent du sens")
	_expect(absf(absf(SlopeDevers.drift(PENTE_M, 1.0, 6, 0.5)) - (1.0 - 0.5 * SlopeDevers.FURROW_HOLD_MAX) * free_drift) < 0.001, "un sillon à moitié creusé retient un quart du dévers")
	# Réglage 1 : environ BASCULES_PER_CLIMB bascules par montée, quelle que soit sa hauteur.
	_expect(SlopeDevers.band_length(1000.0) == SlopeDevers.BAND_MIN_M, "petite montée : une tranche par 100 m au moins")
	_expect(is_equal_approx(SlopeDevers.band_length(60000.0), 60000.0 / SlopeDevers.BASCULES_PER_CLIMB), "grande montée : un douzième de la hauteur")
	var flips := 0
	var last := 0.0
	for i in range(0, 120000, 100):
		var sd := SlopeDevers.band_side(float(i), 120000.0)
		if last != 0.0 and sd != last:
			flips += 1
		last = sd
	_expect(flips >= 3 and flips <= int(SlopeDevers.BASCULES_PER_CLIMB), "bascules sur une montée de 120 km : %d" % flips)
	_expect(PathHazards.biased_side(0.69) == 1.0 and PathHazards.biased_side(0.71) == -1.0, "SIDE_BIAS = 0,7 : 70 % du côté favorisé")
	_expect(PathHazards.biased_side(0.49, 0.5) == 1.0 and PathHazards.biased_side(0.51, 0.5) == -1.0, "SIDE_BIAS = 0,5 coupe l'effet")
	_expect(absf(SlopeDevers.drift(PENTE_M, 1.0, 6, 0.0)) > 0.1, "hors sillon, la pente dérive")
	_expect(SlopeDevers.slip_meters(100.0) <= SlopeDevers.SLIP_MAX_M, "un dérapage ne recule jamais de plus de 3 m")
	var sides := {}
	for zone in range(4):
		for segment_start in [60.0, 185.0, 265.0, 345.0]:
			sides[SlopeDevers.side_of(zone * 500.0 + segment_start)] = true
	_expect(sides.size() == 2, "les tronçons penchent des deux côtés")

func _place(distance: float, x: float) -> void:
	game.distance_m = distance
	var z: float = game.BOULDER_START_Z - distance * game.WORLD_Z_PER_METER
	var surface: float = 0.6 + (1.0 - z) * game.CLIMB_SLOPE
	game.boulder.global_position = Vector3(x, surface + 0.95, z)
	game.boulder.linear_velocity = Vector3.ZERO
	game.last_boulder_z = z
	game.boulder_peak_z = z
	game.cycle_peak_z = z
	game.hazards.slips_this_climb = 0
	game.hazards.slip_cooldown = 0.0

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
			file.close()

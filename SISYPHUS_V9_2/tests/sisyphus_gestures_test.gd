extends SceneTree

# Test headless des gestes de Sisyphe (V16.10, sisyphus_gestures.gd + sisyphus_rig.gd).
# Avant : au sommet, il restait planté pendant que le rocher lui roulait au travers, et
# disparaissait dans la pierre pendant l'attente. Maintenant : il s'écarte, tend le bras
# puis se prend la tête ; il attend sur le flanc du rocher, et le lance lui-même.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/sisyphus_gestures_test.gd

const Gestures = preload("res://scripts/sisyphus_gestures.gd")
const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]
## Rayon du rocher vu de dessus, et demi-épaisseur d'un homme.
const ROCK := 1.28
const MAN := 0.2

var failures: Array[String] = []
var game
var rig
var step := 0
var timer := 0.0
var stashed := {}
var nearest := INF
var fastest := 0.0
var last_spot := Vector3.ZERO
var reached := 0.0
var held := INF
var saw := {}

func _process(delta: float) -> bool:
	timer += delta
	if step > 0 and game.event_panel.visible:
		game.event_panel.visible = false
	match step:
		0:
			_check_tracks()
			_stash_player_saves()
			game = load("res://scenes/main.tscn").instantiate()
			root.add_child(game)
			game.tutorial_panel.visible = false
			rig = game.sisyphus
			_place(330.0)
			_next(1)
		1:
			game.stamina = 1000.0
			game.active_push = true
			if timer > 1.2:
				game.summit_count = maxi(1, game.summit_count)
				game._begin_fall()
				last_spot = rig.body.global_position
				_next(2)
		2:
			# Chute : le rocher ne le traverse jamais, et il ne se téléporte pas.
			_track(delta)
			saw[rig.gesture] = true
			reached = maxf(reached, _bone("hand_l").distance_to(_bone("upperarm_l")) if game.boulder.global_position.z > rig.body.global_position.z + 1.0 else 0.0)
			held = minf(held, _bone("hand_l").distance_to(_bone("Head")))
			if timer > 5.6:
				_expect(saw.has("ward"), "il retient le rocher puis s'écarte (vu : %s)" % str(saw.keys()))
				_expect(nearest > ROCK + MAN, "le rocher ne passe pas à travers Sisyphe (%.2f m de son centre)" % nearest)
				_expect(fastest < 6.5, "pas de saut au début de la chute (%.1f m/s)" % fastest)
				_expect(reached > 0.42, "il tend le bras vers le rocher (%.2f m)" % reached)
				_expect(held < 0.3, "il se prend la tête (%.2f m)" % held)
				_check_feet("après la chute")
				game._begin_descent()
				_next(3)
		3:
			# Redescente : un écart le tourne vers là où il va.
			if timer > 0.6:
				game.descent_x = minf(game.descent_x + 4.0 * delta, 2.8)
			if timer > 1.1:
				_expect(rig.gesture == "", "plus de geste pendant la redescente")
				_expect(rig.body.global_basis.z.normalized().x > 0.12, "il se tourne dans l'écart (%.2f)" % rig.body.global_basis.z.normalized().x)
				game._end_descent()
				_place(330.0)
				game.active_push = true
				_next(4)
		4:
			game.stamina = 1000.0
			game.active_push = true
			if timer > 1.0:
				game.own_fall = true # la cinématique de fin a son propre test
				game._begin_summit_wait()
				last_spot = rig.body.global_position
				nearest = INF
				fastest = 0.0
				_next(5)
		5:
			_track(delta)
			if timer > 7.0:
				_expect(nearest > ROCK + MAN, "il contourne le rocher sans y entrer (%.2f m)" % nearest)
				_expect(fastest < 3.5, "il marche jusqu'au flanc du rocher (%.1f m/s)" % fastest)
				_expect(rig.body.global_position.x < game.boulder.global_position.x - 1.5, "il attend sur le flanc, côté vallée")
				var gap := INF
				var rock: MeshInstance3D = rig._rock()
				var center: Vector3 = rock.global_transform * rock.get_aabb().get_center()
				gap = _bone("hand_l").distance_to(center)
				_expect(gap < 1.65, "main posée sur la pierre (%.2f m du centre)" % gap)
				_check_feet("pendant l'attente")
				game._push_own_fall()
				nearest = INF
				fastest = 0.0
				saw.clear()
				_next(6)
		6:
			_track(delta)
			saw[rig.gesture] = true
			if timer > 0.8 and timer < 0.9:
				saw["palms"] = float(rig._palms["l"].weight) * float(rig._push_weight)
			if timer > 4.0:
				_expect(saw.has("shove"), "il pousse lui-même le rocher (vu : %s)" % str(saw.keys()))
				_expect(float(saw.get("palms", 0.0)) > 0.8, "les paumes sont sur la roche pendant le coup")
				_expect(nearest > ROCK, "il ne passe pas dans le rocher en le lançant (%.2f m)" % nearest)
				_check_feet("après le coup")
				_restore_player_saves()
				if failures.is_empty():
					print("SISYPHUS_GESTURES_TEST_OK")
					quit(0)
				else:
					for failure in failures:
						printerr("SISYPHUS_GESTURES_TEST_FAIL: " + failure)
					quit(1)
	return false

func _next(value: int) -> void:
	step = value
	timer = 0.0

## Les partitions sont continues : aucun canal ne saute d'une image à l'autre.
func _check_tracks() -> void:
	for track in [Gestures.WARD, Gestures.STAND_ASIDE, Gestures.REST, Gestures.SHOVE]:
		var before := Gestures.sample(track, 0.0)
		for i in range(1, 480):
			var now := Gestures.sample(track, float(i) / 60.0)
			for key in now:
				_expect(absf(float(now[key]) - float(before[key])) < 0.16, "canal %s continu à %.2f s" % [key, float(i) / 60.0])
			before = now

func _track(delta: float) -> void:
	var spot: Vector3 = rig.body.global_position
	var flat := Vector2(spot.x - game.boulder.global_position.x, spot.z - game.boulder.global_position.z)
	nearest = minf(nearest, flat.length())
	fastest = maxf(fastest, Vector2(spot.x - last_spot.x, spot.z - last_spot.z).length() / maxf(delta, 0.001))
	last_spot = spot

func _bone(bone_name: String) -> Vector3:
	var skeleton: Skeleton3D = rig.skeleton
	return skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone_name)).origin

func _check_feet(when: String) -> void:
	for side in ["l", "r"]:
		var p := _bone("ball_" + side)
		var gap := p.y - float(game._surface_y(p.z))
		_expect(p.is_finite() and gap > -0.06 and gap < 0.12, "pied %s posé %s (%.2f m)" % [side, when, gap])

func _place(distance: float) -> void:
	game.distance_m = distance
	var z: float = game.BOULDER_START_Z - distance * game.WORLD_Z_PER_METER
	game.boulder.global_position = Vector3(0.15, float(game._surface_y(z)) + 0.95, z)
	game.boulder.linear_velocity = Vector3.ZERO
	game.last_boulder_z = z
	game.boulder_peak_z = z
	game.cycle_peak_z = z

func _expect(condition: bool, message: String) -> void:
	if not condition and not failures.has(message):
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

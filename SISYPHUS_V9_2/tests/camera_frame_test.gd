extends SceneTree

# Test headless du cadrage (V15.68) : Sisyphe reste entier dans l'image pendant
# la poussée, à toutes les vitesses et contre les deux bords du chemin
# (retour de la partie réelle : « la caméra coupe Sisyphe au-delà de 4 m/s »).
# On mesure la hauteur à l'écran des pieds et de la tête (fraction de la hauteur
# de l'image ; la caméra garde la hauteur, donc vrai aussi en 16:9).
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/camera_frame_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]
const FEET_LIMIT := 0.82
const HEAD_LIMIT := 0.25

var failures: Array[String] = []
var game
var f := 0
var stashed := {}
var framing := {}

func _process(_delta: float) -> bool:
	f += 1
	if f == 1:
		_stash_player_saves()
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
		game.tutorial_panel.visible = false
		game.cadence_autoplay = true
	if f == 10:
		_place(300.0)
	if f > 10:
		game.stamina = 1e9
		game.active_push = true
		if game.event_panel.visible:
			game.event_panel.visible = false
	# Poussée normale, puis vitesses imposées (monde : 0,4 à 2,5 m/s, soit 5 à 32 m/s
	# de jeu), au milieu puis contre chaque bord.
	var lane := 0.0
	var v := 0.0
	if f > 200 and f <= 400:
		v = 0.4
	elif f > 400 and f <= 600:
		v = 2.5
	elif f > 600 and f <= 800:
		v = 2.5
		lane = 2.4
	elif f > 800:
		v = 2.5
		lane = -2.4
	if v > 0.0:
		var b: RigidBody3D = game.boulder
		b.linear_velocity = Vector3((lane - b.global_position.x) * 2.0, 0.0, -v)
	if f > 30 and f % 5 == 0 and (f % 200) > 40:
		_measure("poussée" if f <= 200 else "%.1f m/s, x %.1f" % [v, lane])
	if f == 1000:
		for tag in framing.keys():
			var r: Array = framing[tag]
			_expect(r[0] <= FEET_LIMIT, "%s : pieds trop bas dans l'image (%.2f)" % [tag, r[0]])
			_expect(r[1] >= HEAD_LIMIT, "%s : tête trop haut dans l'image (%.2f)" % [tag, r[1]])
		_restore_player_saves()
		if failures.is_empty():
			print("CAMERA_FRAME_TEST_OK")
			quit(0)
		else:
			for failure in failures:
				printerr("CAMERA_FRAME_TEST_FAIL: " + failure)
			quit(1)
	return false

func _measure(tag: String) -> void:
	var cam: Camera3D = game.follow_camera
	var s: Node3D = game.sisyphus
	var size := cam.get_viewport().get_visible_rect().size
	var feet := s.global_position + Vector3(0.0, 0.05, 0.0)
	var head := s.global_position + Vector3(0.0, 1.9, 0.0)
	_expect(cam.is_position_in_frustum(feet) and cam.is_position_in_frustum(head), "%s : Sisyphe hors du champ" % tag)
	var r: Array = framing.get(tag, [0.0, 1.0])
	framing[tag] = [maxf(r[0], cam.unproject_position(feet).y / size.y), minf(r[1], cam.unproject_position(head).y / size.y)]

func _place(distance: float) -> void:
	game.distance_m = distance
	var z: float = game.BOULDER_START_Z - distance * game.WORLD_Z_PER_METER
	game.boulder.global_position = Vector3(0.15, 0.6 + (1.0 - z) * game.CLIMB_SLOPE + 0.95, z)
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

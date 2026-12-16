extends SceneTree

# V15.26 — régressions vues dans la première partie filmée :
# 1. la caméra ne doit plus se rapprocher du rocher pendant la poussée ;
# 2. à 0 % d'endurance, la poussée s'arrête vraiment jusqu'à récupération.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/push_camera_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]

var failures: Array[String] = []
var game
var t := 0.0
var started := false
var min_cam_distance := 1000.0
var exhausted_at := -1.0
var cleared := false
var stashed := {}

func _process(delta: float) -> bool:
	if not started:
		started = true
		_stash()
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
		game.tutorial_panel.visible = false
		return false
	t += delta
	game.active_push = t > 1.0
	var cam: Camera3D = game.follow_camera
	if t > 2.0 and exhausted_at < 0.0:
		min_cam_distance = minf(min_cam_distance, cam.global_position.distance_to(game.boulder.global_position))
	if game.exhausted and exhausted_at < 0.0:
		exhausted_at = t
	if exhausted_at > 0.0 and t > exhausted_at + 1.5 and t < exhausted_at + 1.6:
		_expect(game.physical_speed < 1.0, "épuisé, le rocher devrait ralentir (%.2f m/s)" % game.physical_speed)
		_expect(not game._push_is_effective(), "épuisé, la poussée ne devrait plus compter")
	if exhausted_at > 0.0 and not game.exhausted and not cleared:
		cleared = true
		_expect(game.stamina >= game._max_stamina() * 0.34, "l'épuisement ne devrait cesser qu'après récupération (%.1f)" % game.stamina)
	if t > 22.0:
		# Seuil relatif à la distance nominale (8,6 m depuis V15.29) : le bogue corrigé en V15.26 la faisait glisser jusqu'à 5 m.
		_expect(min_cam_distance > game.CAMERA_DISTANCE * 0.8, "la caméra s'est trop rapprochée du rocher en poussant (%.2f m)" % min_cam_distance)
		_expect(exhausted_at > 0.0, "l'endurance aurait dû s'épuiser en poussant sans relâche")
		_expect(cleared, "l'épuisement aurait dû se terminer en reprenant son souffle")
		_finish()
		return false
	return false

func _expect(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)

func _finish() -> void:
	game.queue_free()
	_restore()
	if failures.is_empty():
		print("PUSH_CAMERA_TEST_OK")
		quit(0)
	else:
		for f in failures:
			print("ÉCHEC : " + f)
		quit(1)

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

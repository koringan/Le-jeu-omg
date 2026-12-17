extends SceneTree

# Test headless de la montagne V15.66 (retours de la partie réelle du 17/12) :
# vraies falaises (paroi continue de grandes faces rocheuses sur les deux
# ressauts, aiguilles au-dessus), brume réduite, occlusion ambiante adoucie
# (plus de creux noir sous le rocher). Le sillon lisible est vérifié à l'image.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/mountain_look_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]
const TimeOfDay = preload("res://scripts/time_of_day.gd")

var failures: Array[String] = []
var game
var frames := 0
var stashed := {}

func _process(_delta: float) -> bool:
	frames += 1
	if frames == 1:
		_stash_player_saves()
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
		game.tutorial_panel.visible = false
	if frames == 30:
		_check_cliffs()
		_check_air()
		_restore_player_saves()
		if failures.is_empty():
			print("MOUNTAIN_LOOK_TEST_OK")
			quit(0)
		else:
			for failure in failures:
				printerr("MOUNTAIN_LOOK_TEST_FAIL: " + failure)
			quit(1)
	return false

func _check_cliffs() -> void:
	var walls := 0
	var spires := 0
	var zs: Array[float] = []
	for chunk in range(3):
		var start := 80.0 - float(chunk) * 400.0
		var placed: Dictionary = game.zone.cliff_transforms(chunk, start, 400.0)
		for model in placed.walls.keys():
			for xf in placed.walls[model]:
				walls += 1
				_expect(xf.origin.x > 8.5 and xf.origin.x < 26.5, "paroi hors des ressauts (x = %.1f)" % xf.origin.x)
				# Faces de 3,6 m (rock_face_01) ou 2,5 m (rock_face_02) à l'échelle : au moins 10 m de haut.
				var tall: float = xf.basis.get_scale().y * (3.56 if model == "rock_face_01" else 2.47)
				_expect(tall >= 10.0, "paroi trop basse (%.1f m)" % tall)
				if xf.origin.x < 13.0:
					zs.append(xf.origin.z)
		for model in placed.spires.keys():
			spires += placed.spires[model].size()
	_expect(walls > 120, "les falaises couvrent la montée (%d faces sur 1 200 m)" % walls)
	_expect(spires >= 12, "des aiguilles calcaires dominent le versant (%d)" % spires)
	# Paroi continue le long du premier ressaut : pas de trou de plus de 20 m.
	zs.sort()
	var widest := 0.0
	for i in range(1, zs.size()):
		widest = maxf(widest, zs[i] - zs[i - 1])
	_expect(zs.size() >= 60 and widest <= 20.0, "la paroi du premier ressaut est continue (%d faces, trou max %.1f m)" % [zs.size(), widest])
	var shadowed := 0
	for node in game.zone.slope_rock_root.get_children():
		if node is MultiMeshInstance3D and node.name.begins_with("Spires"):
			_expect(node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "les aiguilles lointaines ne portent pas d'ombre (perf)")
		if node is MultiMeshInstance3D and node.name.begins_with("CliffWall"):
			shadowed += 1
	_expect(shadowed > 0, "les parois sont dans la scène")

func _check_air() -> void:
	var env: Environment = game.world_environment
	_expect(env.fog_density <= 0.0008, "brume de distance réduite (%.5f)" % env.fog_density)
	_expect(env.volumetric_fog_density <= 0.0004, "brume volumétrique réduite (%.5f)" % env.volumetric_fog_density)
	_expect(env.ssao_intensity <= 1.2 and env.ssao_radius <= 1.1, "occlusion ambiante adoucie sous le rocher")
	for i in TimeOfDay.KEYS.size():
		var state: Dictionary = TimeOfDay.KEYS[i]
		_expect(float(state.fog_density) * TimeOfDay.HAZE_SCALE < 0.001, "zone %d : brume sous 0,001" % i)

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

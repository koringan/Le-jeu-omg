extends SceneTree

# Test headless de « Le corps parle » : la pose suit l'endurance (frais → fatigué →
# épuisé, sans saut), le souffle ne s'entend qu'en fatigue, et la barre d'endurance
# s'estompe en jeu quand Sisyphe est frais puis revient quand il faiblit.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/stamina_pose_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]
const StaminaPose = preload("res://scripts/stamina_pose.gd")

var failures: Array[String] = []
var game
var step := 0
var timer := 0.0
var stashed := {}

func _process(delta: float) -> bool:
	match step:
		0:
			_stash_player_saves()
			_check_logic()
			game = load("res://scenes/main.tscn").instantiate()
			root.add_child(game)
			game.tutorial_panel.visible = false
			step = 1
		1:
			# Frais : la barre s'efface.
			timer += delta
			game.stamina = game._max_stamina()
			game.exhausted = false
			if timer >= 2.5:
				_expect(game.stamina_bar.modulate.a < 0.3, "frais, la barre d'endurance doit s'estomper (a=%.2f)" % game.stamina_bar.modulate.a)
				timer = 0.0
				step = 2
		2:
			# Fatigué : elle revient vite.
			timer += delta
			game.stamina = game._max_stamina() * 0.3
			if timer >= 0.4:
				_expect(game.stamina_bar.modulate.a > 0.95, "fatigué, la barre doit revenir (a=%.2f)" % game.stamina_bar.modulate.a)
				step = 9
		9:
			if is_instance_valid(game):
				game.queue_free()
			_restore_player_saves()
			if failures.is_empty():
				print("STAMINA_POSE_TEST_OK")
				quit(0)
			else:
				for failure in failures:
					printerr("STAMINA_POSE_TEST_FAIL: " + failure)
				quit(1)
			step = 10
	return false

func _check_logic() -> void:
	var fresh := StaminaPose.pose(100.0, 100.0)
	var tired := StaminaPose.pose(35.0, 100.0)
	var spent := StaminaPose.pose(0.0, 100.0, true)
	_expect(fresh.state == "frais" and tired.state == "fatigue" and spent.state == "epuise", "trois états lisibles")
	_expect(fresh.lean == 0.0 and fresh.stride == 1.0 and fresh.knee == 0.0, "frais : pose de poussée ordinaire")
	_expect(fresh.breath_volume == 0.0, "frais : souffle inaudible")
	_expect(tired.lean > fresh.lean and spent.lean > tired.lean, "plus il fatigue, plus il se penche")
	_expect(tired.stride < fresh.stride and spent.stride < tired.stride, "plus il fatigue, plus la foulée raccourcit")
	_expect(spent.knee > tired.knee and tired.knee > 0.0, "épuisé, les genoux plient")
	_expect(tired.breath_volume > 0.0 and spent.breath_volume >= tired.breath_volume, "le souffle s'entend en fatigue")
	_expect(StaminaPose.pose(50.0, 100.0, true).fatigue == 1.0, "l'épuisement en cours tient la pose épuisée")
	# Pas de saut : la pose varie doucement d'un point d'endurance à l'autre.
	var previous := StaminaPose.pose(100.0, 100.0)
	for s in range(99, -1, -1):
		var p := StaminaPose.pose(float(s), 100.0)
		_expect(absf(float(p.lean) - float(previous.lean)) < 0.03, "inclinaison sans saut à %d" % s)
		_expect(absf(float(p.stride) - float(previous.stride)) < 0.03, "foulée sans saut à %d" % s)
		previous = p
	_expect(StaminaPose.bar_alpha(100.0, 100.0) < 0.3, "barre discrète quand frais")
	_expect(StaminaPose.bar_alpha(55.0, 100.0) == 1.0, "barre pleine sous 60 %")
	_expect(StaminaPose.bar_alpha(100.0, 100.0, true) == 1.0, "barre pleine pendant l'épuisement")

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

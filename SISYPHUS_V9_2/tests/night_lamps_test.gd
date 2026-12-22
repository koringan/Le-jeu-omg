extends SceneTree

# Test headless des flammes de nuit (V16.11) : les flammes proches éclairent la nuit,
# jamais le jour, avec un nombre fixe de lumières ; une flamme libérée ne casse rien.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/night_lamps_test.gd

const NightLamps = preload("res://scripts/night_lamps.gd")
const RuinsKit = preload("res://scripts/ruins_kit.gd")

var failures: Array[String] = []
var lamps
var camera: Camera3D
var flames: Array = []
var frames := 0

func _process(_delta: float) -> bool:
	frames += 1
	if frames == 1:
		camera = Camera3D.new()
		root.add_child(camera)
		lamps = NightLamps.new()
		root.add_child(lamps)
		for i in range(30):
			var flame := RuinsKit.flame(0.5, 0.7)
			root.add_child(flame)
			flame.global_position = Vector3(2.0, 0.0, -4.0 * i)
			flames.append(flame)
		return false
	_run(0.0, 60, 1)
	_expect(_lit() == 0, "de jour, aucune lumière de flamme (%d)" % _lit())
	# Budget GPU : jamais plus de lumières que prévu, et sans ombre.
	for quality in [2, 1, 0]:
		_run(1.0, 90, quality)
		_expect(_lit() == NightLamps.LAMPS_BY_QUALITY[quality], "la nuit, qualité %d : %d lumières pour 30 flammes (%d)" % [quality, NightLamps.LAMPS_BY_QUALITY[quality], _lit()])
	for lamp in lamps.lamps:
		_expect(not lamp.shadow_enabled, "une lumière de flamme ne porte pas d'ombre")
	var nearest: Array = lamps.nearest_flames(Vector3(0.0, 0.0, -9.0), 1)
	_expect(nearest[0] == flames[2], "la flamme la plus proche passe d'abord")
	# Une lumière ne saute pas d'une flamme à l'autre pendant qu'elle éclaire.
	var before := {}
	for z in range(0, 60):
		camera.global_position = Vector3(0.0, 0.0, -float(z))
		lamps.update(1.0 / 60.0, 1.0, camera, 2)
		for lamp in lamps.lamps:
			if lamp.visible and lamp.light_energy > 0.4 and before.has(lamp):
				_expect(lamp.global_position.distance_to(before[lamp]) < 0.01, "une lumière allumée a sauté")
			if lamp.visible and lamp.light_energy > 0.4:
				before[lamp] = lamp.global_position
			else:
				before.erase(lamp)
	# Une flamme retirée de la scène s'éteint avec elle, sans erreur.
	for flame in flames:
		root.remove_child(flame)
	_run(1.0, 2, 1)
	_expect(_lit() == 0, "une flamme retirée de la scène n'éclaire plus")
	for flame in flames:
		flame.free()
	_run(1.0, 30, 1)
	_expect(_lit() == 0, "plus de flammes, plus de lumières")
	if failures.is_empty():
		print("NIGHT_LAMPS_TEST_OK")
	else:
		for failure in failures:
			printerr("NIGHT_LAMPS_TEST_FAIL: " + failure)
	quit(0 if failures.is_empty() else 1)
	return true

func _run(night: float, count: int, quality: int) -> void:
	for i in range(count):
		lamps.update(1.0 / 60.0, night, camera, quality)

func _lit() -> int:
	return lamps.lamps.filter(func(lamp): return lamp.visible).size()

func _expect(condition: bool, message: String) -> void:
	if not condition and not failures.has(message):
		failures.append(message)

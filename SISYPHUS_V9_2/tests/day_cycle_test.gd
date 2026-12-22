extends SceneTree

# Test headless du cycle jour-nuit (V16.07) : le temps coule en continu, une montée
# est une journée qui finit dans l'or du soir quelle que soit sa durée, la chute va à
# minuit, la redescente à l'aube, et la lumière n'a jamais de saut.
# Lancement : godot --headless --path SISYPHUS_V9_2 -s res://tests/day_cycle_test.gd

const DayCycle = preload("res://scripts/day_cycle.gd")
const TimeOfDay = preload("res://scripts/time_of_day.gd")

var failures: Array[String] = []

func _init() -> void:
	_check_climbs()
	_check_idle()
	_check_fall_and_descent()
	_check_light()
	if failures.is_empty():
		print("DAY_CYCLE_TEST_OK")
		quit(0)
	else:
		for failure in failures:
			printerr("DAY_CYCLE_TEST_FAIL: " + failure)
		quit(1)

func _check_climbs() -> void:
	# De l'aube, des montées de 90 s à 30 min arrivent toutes vers 18 h 20.
	for seconds in [90.0, 186.0, 480.0, 1800.0]:
		var clock := DayCycle.new()
		clock.set_hour(DayCycle.DAWN_HOUR)
		var last: float = clock.hour
		var t := 0.0
		while t < seconds:
			t += 0.05
			clock.climb(0.05, t / seconds)
			_expect(clock.hour >= last and clock.hour <= DayCycle.EVENING_LIMIT, "montée de %d s : l'heure avance sans dépasser le soir (%.2f)" % [seconds, clock.hour])
			last = clock.hour
		_expect(clock.hour > 17.5, "montée de %d s : le sommet arrive dans l'or du soir (%.2f h)" % [seconds, clock.hour])
	# Première partie : 16 h au pied.
	var first := DayCycle.new()
	_expect(first.hour == 16.0, "une partie s'ouvre à 16 h")
	for i in range(3720):
		first.climb(0.05, float(i) / 3720.0)
	_expect(first.hour > 17.7 and first.hour <= DayCycle.EVENING_LIMIT, "la première montée finit dans l'or (%.2f h)" % first.hour)

func _check_idle() -> void:
	var clock := DayCycle.new()
	clock.set_hour(9.0)
	for i in range(1200):
		clock.climb(0.05, 0.3)
	_expect(clock.hour > 9.5, "le temps coule même à l'arrêt (%.2f h)" % clock.hour)
	var before := 0.0
	for i in range(72000):
		before = clock.hour
		clock.climb(0.05, 0.3)
	_expect(clock.hour >= before and clock.hour <= DayCycle.EVENING_LIMIT, "une heure à l'arrêt : le soir tient sans tomber dans la nuit (%.3f h)" % clock.hour)
	clock.held = true
	clock.climb(10.0, 0.5)
	_expect(clock.hour >= before and clock.day == 0, "l'heure figée ne bouge pas")

func _check_fall_and_descent() -> void:
	var clock := DayCycle.new()
	clock.set_hour(18.3)
	for i in range(101):
		clock.travel("fall", DayCycle.MIDNIGHT, i / 100.0)
	_expect(absf(clock.hour - 0.5) < 0.01 and clock.day == 1, "la chute finit à minuit et demi (%.2f h)" % clock.hour)
	clock.travel("descent", DayCycle.DAWN_HOUR, 0.6)
	var at: float = clock.hour
	clock.travel("descent", DayCycle.DAWN_HOUR, 0.4)
	_expect(clock.hour == at, "le temps ne recule pas si Sisyphe remonte")
	clock.travel("descent", DayCycle.DAWN_HOUR, 1.0)
	_expect(absf(clock.hour - 5.9) < 0.01, "la redescente finit à l'aube (%.2f h)" % clock.hour)

func _check_light() -> void:
	# Toutes les clés de lumière, tout le tour du cadran, sans saut.
	var previous := TimeOfDay.at_hour(23.99)
	for i in range(2400):
		var h := i / 100.0
		var state := TimeOfDay.at_hour(h)
		for key in TimeOfDay.NIGHT:
			_expect(state.has(key), "clé %s absente à %.2f h" % [key, h])
		_expect(absf(float(state.sun_energy) - float(previous.sun_energy)) < 0.06, "saut de lumière à %.2f h" % h)
		_expect(absf(float(state.exposure) - float(previous.exposure)) < 0.01, "saut d'exposition à %.2f h" % h)
		# La lumière passe du soleil à la lune : seulement quand elle est éteinte.
		if absf(float(state.sun_yaw) - float(previous.sun_yaw)) > 2.0:
			_expect(float(state.sun_energy) < 0.02 and float(previous.sun_energy) < 0.02, "les ombres sautent à %.2f h" % h)
		_expect(float(state.sun_yaw) > -180.0 and float(state.sun_yaw) < 0.0, "la lumière reste côté vallée à %.2f h" % h)
		previous = state
	_expect(float(TimeOfDay.at_hour(12.5).sun_elevation) > 45.0, "à midi le soleil est haut")
	# 16 h reste la lumière de l'image de référence.
	var four := TimeOfDay.at_hour(16.0)
	for key in TimeOfDay.KEYS[0]:
		_expect(four[key] == TimeOfDay.KEYS[0][key] or (four[key] is float and is_equal_approx(four[key], TimeOfDay.KEYS[0][key])), "16 h garde %s" % key)
	# Nuit lisible : la lune éclaire et le rocher garde son ambiance.
	var midnight := TimeOfDay.at_hour(0.5)
	_expect(float(midnight.sun_energy) > 0.5 and float(midnight.moon) > 0.99, "la lune éclaire le chemin à minuit")

func _expect(condition: bool, message: String) -> void:
	if not condition and not failures.has(message) and failures.size() < 20:
		failures.append(message)

extends SceneTree

# Test headless du cycle jour-nuit (V16.07, complet en V16.21) : le temps coule en
# continu, jours et nuits s'enchaînent en montée comme à l'arrêt, une montée régulière
# arrive dans l'or du soir, la chute va à minuit, la redescente à l'aube, et la lumière
# n'a jamais de saut.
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

func _climb_steadily(clock, seconds: float) -> int:
	var nights := 0
	var dark: bool = DayCycle.is_night(clock.hour)
	var t := 0.0
	while t < seconds:
		t += 0.05
		var before: float = clock.day * 24.0 + clock.hour
		clock.climb(0.05, t / seconds)
		var step: float = clock.day * 24.0 + clock.hour - before
		_expect(step > 0.0 and step < 0.02, "montée de %d s : le temps avance sans bond (%.4f h)" % [seconds, step])
		if DayCycle.is_night(clock.hour) and not dark:
			nights += 1
		dark = DayCycle.is_night(clock.hour)
	return nights

func _check_climbs() -> void:
	# À vitesse régulière, le sommet arrive dans l'or du soir, après au moins une nuit
	# dès que la montée dure trois minutes.
	for start in [DayCycle.START_HOUR, DayCycle.DAWN_HOUR]:
		for seconds in [200.0, 330.0, 480.0, 900.0, 1800.0]:
			var clock := DayCycle.new()
			clock.set_hour(start)
			var nights := _climb_steadily(clock, seconds)
			_expect(nights >= 1, "montée de %d s depuis %d h : la nuit doit tomber en route" % [seconds, start])
			_expect(clock.hour > 17.0 and clock.hour < 19.6, "montée de %d s depuis %d h : le sommet arrive le soir (%.2f h)" % [seconds, start, clock.hour])
			_expect(clock.pace >= DayCycle.MIN_PACE and clock.pace <= DayCycle.MAX_PACE, "allure bornée (%.2f)" % clock.pace)
	# Une montée très courte ne fait pas courir le soleil.
	var quick := DayCycle.new()
	quick.set_hour(DayCycle.DAWN_HOUR)
	_climb_steadily(quick, 40.0)
	_expect(quick.hour < 16.0, "montée de 40 s : le soleil garde une allure naturelle (%.2f h)" % quick.hour)

func _check_idle() -> void:
	# À l'arrêt aussi, jour et nuit s'enchaînent : dix minutes, deux jours.
	var clock := DayCycle.new()
	var nights := 0
	var dark := false
	for i in range(12000):
		clock.climb(0.05, 0.3)
		if DayCycle.is_night(clock.hour) and not dark:
			nights += 1
		dark = DayCycle.is_night(clock.hour)
	_expect(nights == 2 and absf(clock.hour - 16.0) < 0.2, "dix minutes à l'arrêt : deux nuits (%d, %.2f h)" % [nights, clock.hour])
	clock.held = true
	var before: float = clock.hour
	clock.climb(10.0, 0.5)
	_expect(clock.hour == before, "l'heure figée ne bouge pas")
	_expect(absf(DayCycle.seconds_between(5.0, 20.0) - 200.0) < 0.01 and absf(DayCycle.seconds_between(20.0, 5.0) - 100.0) < 0.01, "durées du jour et de la nuit")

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

	# Sommet atteint en pleine nuit : la chute reste dans la nuit.
	var late := DayCycle.new()
	late.set_hour(2.0)
	late.travel("fall", DayCycle.MIDNIGHT, 1.0)
	_expect(late.hour == 2.0, "une chute de nuit ne fait pas défiler une journée")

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

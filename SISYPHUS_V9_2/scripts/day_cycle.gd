extends RefCounted

# L'horloge du monde (V16.07). Le temps coule seul, que Sisyphe pousse ou non :
# soleil, lune, étoiles, nuages et ombres avancent en continu.
# V16.21 (demande de mARIUS) : le cycle est complet. Jours et nuits s'enchaînent
# aussi pendant la montée, et à l'arrêt.
# - montée : l'allure du temps s'ajuste un peu à la vitesse de Sisyphe pour que le
#   sommet arrive de préférence dans l'or du soir (SUMMIT_HOUR), après au moins une
#   nuit si la montée est assez longue ;
# - chute : le temps file jusqu'à minuit ; redescente : il mène à l'aube ;
# - le temps ne recule jamais.
# Rien n'entre dans la sauvegarde : une partie s'ouvre à 16 h.

const START_HOUR := preload("res://scripts/time_of_day.gd").START_HOUR
const SUMMIT_HOUR := 18.3
const MIDNIGHT := 24.5
const DAWN_HOUR := 29.9
const NIGHT_FROM := 20.0
const NIGHT_TO := 5.0
# Un jour complet à l'allure normale : 3 min 20 s de jour, 1 min 40 s de nuit.
const DAY_SECONDS := 300.0
const DAY_HOURS_PER_SECOND := 15.0 / 200.0
const NIGHT_HOURS_PER_SECOND := 9.0 / 100.0
const MIN_PACE := 0.5
const MAX_PACE := 2.6 # au-delà, le soleil courrait
const PLAN_AFTER := 4.0 # secondes de montée avant de choisir le soir d'arrivée
const SPEED_MEMORY := 6.0

var hour := START_HOUR # 0 à 24
var day := 0
var pace := 1.0
var held := false # captures et tests : l'heure ne bouge plus
var _speed := 0.0 # part de la montée parcourue par seconde, lissée
var _last_fraction := -1.0
var _climb_time := 0.0
var _evenings := -1 # soirs à laisser passer avant celui du sommet (-1 : à choisir)
var _night_seen := false
var _leg := ""
var _leg_hours := 0.0
var _leg_done := 0.0

static func is_night(at_hour: float) -> bool:
	return at_hour >= NIGHT_FROM or at_hour < NIGHT_TO

static func hours_per_second(at_hour: float) -> float:
	return NIGHT_HOURS_PER_SECOND if is_night(at_hour) else DAY_HOURS_PER_SECOND

# Secondes, à l'allure normale, de `from` à la prochaine heure `to`.
static func seconds_between(from: float, to: float) -> float:
	var ahead := _since_dawn(to) - _since_dawn(from)
	return ahead if ahead >= 0.0 else ahead + DAY_SECONDS

# Secondes écoulées depuis la fin de la nuit (NIGHT_TO), à l'allure normale.
static func _since_dawn(at_hour: float) -> float:
	var h := fposmod(at_hour - NIGHT_TO, 24.0)
	var day_hours := NIGHT_FROM - NIGHT_TO
	return minf(h, day_hours) / DAY_HOURS_PER_SECOND + maxf(h - day_hours, 0.0) / NIGHT_HOURS_PER_SECOND

func advance(hours: float) -> void:
	hour += maxf(hours, 0.0)
	while hour >= 24.0:
		hour -= 24.0
		day += 1

func set_hour(value: float) -> void:
	hour = fposmod(value, 24.0)

# Le temps coule. `fraction` : part de la montée déjà faite (0 à 1).
func climb(delta: float, fraction: float) -> void:
	_leg = ""
	if held or delta <= 0.0:
		return
	if _last_fraction >= 0.0:
		var now := clampf((fraction - _last_fraction) / delta, 0.0, 1.0)
		_climb_time += delta
		# Moyenne simple au départ, puis mémoire de SPEED_MEMORY secondes.
		_speed = lerpf(_speed, now, maxf(1.0 - exp(-delta / SPEED_MEMORY), delta / _climb_time))
	_last_fraction = fraction
	pace = lerpf(pace, _wanted_pace(fraction), 1.0 - exp(-delta / 1.5))
	var before := hour
	advance(hours_per_second(hour) * pace * delta)
	_night_seen = _night_seen or is_night(hour)
	if before < SUMMIT_HOUR and hour >= SUMMIT_HOUR:
		_evenings -= 1 # -1 : ce soir est passé sans sommet, on en choisira un autre

func _wanted_pace(fraction: float) -> float:
	if _climb_time < PLAN_AFTER or _speed < 0.0002:
		_evenings = -1
		return 1.0
	var eta := maxf((1.0 - clampf(fraction, 0.0, 1.0)) / _speed, 1.0)
	var first := seconds_between(hour, SUMMIT_HOUR)
	var wanted := (first + maxi(_evenings, 0) * DAY_SECONDS) / eta
	# Tout près du sommet, garder l'allure : le temps restant ne veut plus rien dire.
	if eta < 10.0:
		return pace
	if _evenings < 0 or wanted < MIN_PACE or wanted > MAX_PACE:
		_evenings = maxi(roundi((eta - first) / DAY_SECONDS), 0)
		if _evenings == 0 and not _night_seen and (first + DAY_SECONDS) / eta <= MAX_PACE:
			_evenings = 1
		wanted = (first + _evenings * DAY_SECONDS) / eta
	return clampf(wanted, MIN_PACE, MAX_PACE)

# Chute et redescente : le temps va de l'heure présente à `target` (24,5 = minuit
# et demi, 29,9 = l'aube) au rythme de `progress` (0 à 1).
func travel(leg: String, target: float, progress: float) -> void:
	_last_fraction = -1.0
	_speed = 0.0
	_climb_time = 0.0
	_evenings = -1
	_night_seen = false
	pace = 1.0
	if held:
		return
	if _leg != leg:
		_leg = leg
		_leg_hours = fposmod(target - hour, 24.0)
		# Tombé après minuit : la nuit est déjà là, pas de tour de cadran.
		if leg == "fall" and hour < NIGHT_TO:
			_leg_hours = 0.0
		_leg_done = 0.0
	var wanted := _leg_hours * clampf(progress, 0.0, 1.0)
	if wanted > _leg_done:
		advance(wanted - _leg_done)
		_leg_done = wanted

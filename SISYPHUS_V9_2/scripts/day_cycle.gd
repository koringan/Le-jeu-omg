extends RefCounted

# V16.07 — L'horloge du monde. Le temps coule seul, que Sisyphe pousse ou non :
# soleil, lune, étoiles, nuages et ombres avancent en continu.
# Trois règles l'accordent au mythe (DA « Une journée d'Hellade ») :
# - montée = une journée : l'allure du temps se règle sur la vitesse de Sisyphe
#   pour que le sommet arrive dans l'or du soir (SUMMIT_HOUR). Tant que le sommet
#   n'est pas atteint, le soleil ralentit sans jamais dépasser EVENING_LIMIT ;
# - chute : le temps file jusqu'à minuit ; redescente : il mène à l'aube ;
# - le temps ne recule jamais.
# Rien n'entre dans la sauvegarde : une partie s'ouvre à 16 h.

const START_HOUR := preload("res://scripts/time_of_day.gd").START_HOUR
const SUMMIT_HOUR := 18.3
const EVENING_LIMIT := 18.5
const SLOWING := 0.5 # heures avant EVENING_LIMIT où le soleil commence à ralentir
const MIDNIGHT := 24.5
const DAWN_HOUR := 29.9
# De l'aube au soir en 8 minutes à l'allure normale.
const HOURS_PER_SECOND := 12.5 / 480.0
const MIN_PACE := 0.12
const MAX_PACE := 6.0
const REST_PACE := 0.5 # Sisyphe à l'arrêt : le temps coule plus doucement
# L'aube de la reprise s'attarde : jusqu'à DAWN_END, le temps coule à DAWN_PACE.
const DAWN_END := 7.2
const DAWN_PACE := 0.6
const SPEED_MEMORY := 6.0

var hour := START_HOUR # 0 à 24
var day := 0
var pace := 1.0
var held := false # captures et tests : l'heure ne bouge plus
var _speed := 0.0 # part de la montée parcourue par seconde, lissée
var _last_fraction := -1.0
var _leg := ""
var _leg_hours := 0.0
var _leg_done := 0.0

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
		_speed = lerpf(_speed, now, 1.0 - exp(-delta / SPEED_MEMORY))
	_last_fraction = fraction
	pace = lerpf(pace, _wanted_pace(fraction), 1.0 - exp(-delta / 1.5))
	var left := fposmod(EVENING_LIMIT - hour, 24.0)
	var linger := DAWN_PACE if hour < DAWN_END else 1.0
	advance(minf(HOURS_PER_SECOND * linger * pace * clampf(left / SLOWING, 0.0, 1.0) * delta, left * 0.5))

func _wanted_pace(fraction: float) -> float:
	if _speed < 0.0002:
		return REST_PACE
	var seconds_left := maxf((1.0 - clampf(fraction, 0.0, 1.0)) / _speed, 0.5)
	var hours_left := fposmod(SUMMIT_HOUR - hour, 24.0)
	if hours_left > 23.0: # l'heure voulue vient de passer
		hours_left = 0.0
	return clampf(hours_left / (seconds_left * HOURS_PER_SECOND), MIN_PACE, MAX_PACE)

# Chute et redescente : le temps va de l'heure présente à `target` (24,5 = minuit
# et demi, 29,9 = l'aube) au rythme de `progress` (0 à 1).
func travel(leg: String, target: float, progress: float) -> void:
	_last_fraction = -1.0
	_speed = 0.0
	pace = 1.0
	if held:
		return
	if _leg != leg:
		_leg = leg
		_leg_hours = fposmod(target - hour, 24.0)
		_leg_done = 0.0
	var wanted := _leg_hours * clampf(progress, 0.0, 1.0)
	if wanted > _leg_done:
		advance(wanted - _leg_done)
		_leg_done = wanted

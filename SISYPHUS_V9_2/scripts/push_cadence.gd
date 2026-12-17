extends RefCounted

# V15.27 — Poussée en cadence. Chaque appui (Espace / clic) est un coup
# d'épaule. Frappé dans la fenêtre du pas, il fait monter la série (×1 à ×10),
# donc la force et l'élan. Trop tôt : coup raté, série perdue. Maintenir la
# touche ne donne qu'un appui faible, qui tient le rocher sans le faire filer.

const WINDOW_START := 0.5
const WINDOW_END := 0.95
const LATE_LIMIT := 1.6
const MAX_STREAK := 10
const STREAK_BONUS := 0.09
const PULSE_TIME := 0.42
const PULSE_PEAK := 2.4
const HOLD_FACTOR := 0.4
const HOLD_DRAIN := 0.5
const EARLY_STRENGTH := 0.4
const LATE_STRENGTH := 0.85
const START_STRENGTH := 0.8
const EARLY_MOMENTUM_LOSS := 10.0

var since := 99.0
var streak := 0
var pulse := 0.0
var pulse_strength := 0.0
var last_grade := ""
var grade_timer := 0.0
var best_streak := 0
# V15.43 — réglés par main.gd selon l'arbre (Corps) et la Forge.
var max_streak := MAX_STREAK
var perfect_multiplier := 1.0
var hold_bonus := 0.0

# Fenêtre réelle, élargie par les améliorations (secondes ajoutées de chaque côté).
static func window(bonus: float = 0.0) -> Vector2:
	return Vector2(maxf(0.25, WINDOW_START - bonus), WINDOW_END + bonus)

func heave(bonus: float = 0.0) -> String:
	var w := window(bonus)
	var grade := ""
	if since < w.x:
		grade = "early"
		streak = 0
		pulse_strength = EARLY_STRENGTH
	elif since <= w.y:
		grade = "perfect"
		streak = mini(max_streak, streak + 1)
		pulse_strength = (1.0 + float(streak) * STREAK_BONUS) * perfect_multiplier
	elif since <= LATE_LIMIT:
		grade = "late"
		streak = maxi(0, streak - 2)
		pulse_strength = LATE_STRENGTH
	else:
		grade = "start"
		streak = 0
		pulse_strength = START_STRENGTH
	best_streak = maxi(best_streak, streak)
	since = 0.0
	pulse = PULSE_TIME
	last_grade = grade
	grade_timer = 0.9
	return grade

func update(delta: float) -> void:
	since += delta
	pulse = maxf(0.0, pulse - delta)
	grade_timer = maxf(0.0, grade_timer - delta)
	# Rythme rompu : la série retombe.
	if since > LATE_LIMIT + 0.6 and streak > 0:
		streak = 0

func reset() -> void:
	since = 99.0
	streak = 0
	pulse = 0.0
	pulse_strength = 0.0
	last_grade = ""
	grade_timer = 0.0

func pulsing() -> bool:
	return pulse > 0.0

# Forme du coup : montée rapide puis relâchement (intégrale ≈ 0,27 s × crête).
func envelope() -> float:
	if pulse <= 0.0:
		return 0.0
	var x := 1.0 - pulse / PULSE_TIME
	return sin(PI * x)

func force_factor(holding: bool) -> float:
	var hit := PULSE_PEAK * pulse_strength * envelope()
	return maxf(HOLD_FACTOR * (1.0 + hold_bonus) if holding else 0.0, hit)

# Part de l'endurance dépensée : pleine pendant un coup, réduite en simple appui.
func drain_factor(holding: bool) -> float:
	if pulse > 0.0:
		return 1.0
	return HOLD_DRAIN if holding else 0.0

# Gain d'élan : la série nourrit l'élan, l'appui seul très peu.
func momentum_factor() -> float:
	return clampf(0.3 + 0.07 * float(streak), 0.3, 1.0)

func grade_text() -> String:
	match last_grade:
		"perfect": return "EN CADENCE ×%d" % streak
		"early": return "TROP TÔT — série perdue"
		"late": return "EN RETARD"
		"start": return "COUP D'ÉPAULE"
	return ""

# Position de l'aiguille sur la jauge (0 → LATE_LIMIT).
func needle_ratio() -> float:
	return clampf(since / LATE_LIMIT, 0.0, 1.0)

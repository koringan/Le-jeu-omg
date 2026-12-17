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
# V15.52 — Souffle de la pente : le centre du temps parfait suit le tronçon.
# Replat : pas vifs ; pente : le rythme d'origine ; raidillon : coups lents et lourds.
# La fenêtre dorée ne descend jamais sous 0,4 s de large. Le coup dure en
# proportion de l'intervalle : la force moyenne, la dépense d'endurance et donc
# les mètres par seconde de chaque tronçon ne changent pas.
const BASE_CENTER := (WINDOW_START + WINDOW_END) * 0.5
const TEMPO := {
	"replat": {"center": 0.55, "half": 0.2},
	"pente": {"center": 0.725, "half": 0.225},
	"raidillon": {"center": 1.05, "half": 0.25},
}
const TRANSITION_BEATS := 2
const SLOPE_NOTICE_TIME := 1.8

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
# Tempo courant (V15.52).
var center := BASE_CENTER
var half := (WINDOW_END - WINDOW_START) * 0.5
var slope_kind := "pente"
var transition_left := 0
var grace_window := Vector2.ZERO
var pulse_time := PULSE_TIME
var slope_notice := 0.0

static func tempo_for(kind: String) -> Dictionary:
	return TEMPO.get(kind, TEMPO.pente)

# Fenêtre réelle, élargie par les améliorations (secondes ajoutées de chaque côté).
static func window(bonus: float = 0.0) -> Vector2:
	return Vector2(maxf(0.25, WINDOW_START - bonus), WINDOW_END + bonus)

# Fenêtre du tempo courant, élargie de chaque côté par les améliorations.
func current_window(bonus: float = 0.0) -> Vector2:
	return Vector2(maxf(0.25, center - half - bonus), center + half + bonus)

# Le tronçon change : le tempo glisse vers le sien en TRANSITION_BEATS coups.
# Hors du rythme (aucune série), il s'y cale aussitôt.
func set_slope(kind: String) -> void:
	if not TEMPO.has(kind):
		kind = "pente"
	if kind == slope_kind:
		return
	slope_kind = kind
	slope_notice = SLOPE_NOTICE_TIME
	if streak <= 0:
		_snap_tempo()
		return
	grace_window = current_window()
	transition_left = TRANSITION_BEATS

func _snap_tempo() -> void:
	var tempo := tempo_for(slope_kind)
	center = float(tempo.center)
	half = float(tempo.half)
	transition_left = 0
	grace_window = Vector2.ZERO

func _step_tempo() -> void:
	if transition_left <= 0:
		return
	var tempo := tempo_for(slope_kind)
	var share := 1.0 / float(transition_left)
	center = lerpf(center, float(tempo.center), share)
	half = lerpf(half, float(tempo.half), share)
	transition_left -= 1

func heave(bonus: float = 0.0) -> String:
	var w := current_window(bonus)
	# Marge de transition : le premier coup après un changement de tronçon
	# compte aussi s'il tombe dans l'ancienne fenêtre.
	if grace_window != Vector2.ZERO:
		var g := Vector2(maxf(0.25, grace_window.x - bonus), grace_window.y + bonus)
		if since >= g.x and since <= g.y and not (since >= w.x and since <= w.y):
			w = g
		grace_window = Vector2.ZERO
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
	# Le coup s'étire avec le pas : même part de l'intervalle passée à pousser.
	pulse_time = PULSE_TIME * center / BASE_CENTER
	pulse = pulse_time
	_step_tempo()
	last_grade = grade
	grade_timer = 0.9
	return grade

func update(delta: float) -> void:
	since += delta
	pulse = maxf(0.0, pulse - delta)
	grade_timer = maxf(0.0, grade_timer - delta)
	slope_notice = maxf(0.0, slope_notice - delta)
	# Rythme rompu : la série retombe.
	if since > LATE_LIMIT + 0.6 and streak > 0:
		streak = 0
	if streak <= 0 and transition_left > 0 and since > LATE_LIMIT:
		_snap_tempo()

func reset() -> void:
	since = 99.0
	streak = 0
	pulse = 0.0
	pulse_strength = 0.0
	last_grade = ""
	grade_timer = 0.0
	_snap_tempo()

func pulsing() -> bool:
	return pulse > 0.0

# Forme du coup : montée rapide puis relâchement (intégrale ≈ 0,27 s × crête).
func envelope() -> float:
	if pulse <= 0.0:
		return 0.0
	var x := 1.0 - pulse / maxf(0.001, pulse_time)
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

# Repère du changement de tronçon, affiché sur la jauge (V15.52).
func slope_text() -> String:
	match slope_kind:
		"raidillon": return "▲ RAIDILLON — coups lents et lourds"
		"replat": return "▬ REPLAT — pas vifs"
	return "◢ PENTE — le pas ordinaire"

# Position de l'aiguille sur la jauge (0 → LATE_LIMIT).
func needle_ratio() -> float:
	return clampf(since / LATE_LIMIT, 0.0, 1.0)

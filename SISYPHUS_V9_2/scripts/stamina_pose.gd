extends RefCounted

# Le corps parle (idée n°9 du fil « Une idée », validée par le superviseur).
# L'endurance se lit sur Sisyphe plutôt que sur une barre : frais, il pousse droit
# et à grandes foulées ; fatigué, il se penche, raccourcit le pas et son souffle
# s'entend ; épuisé, il s'arc-boute, genoux pliés. Fonctions pures, sans état :
# le rig (sisyphus_rig.gd, fil graphismes) et le son (boucle de souffle) les lisent.
# La barre d'endurance s'estompe tant que l'endurance reste au-dessus de BAR_FADE_ABOVE.

# Paliers (part de l'endurance maximale).
const FRESH_ABOVE := 0.6   # au-dessus : frais, pose de poussée ordinaire
const TIRED_BELOW := 0.3   # en dessous : très fatigué
const BAR_FADE_ABOVE := 0.6
const BAR_FADED_ALPHA := 0.18

# Pose cible (s'ajoute à la pose de poussée animée).
const LEAN_FRESH := 0.0     # inclinaison supplémentaire du buste (radians, vers l'avant)
const LEAN_TIRED := 0.22
const LEAN_EXHAUSTED := 0.38
const STRIDE_FRESH := 1.0   # échelle de la foulée (longueur du pas)
const STRIDE_TIRED := 0.72
const STRIDE_EXHAUSTED := 0.45
const KNEE_FRESH := 0.0     # flexion supplémentaire des genoux (radians)
const KNEE_TIRED := 0.18
const KNEE_EXHAUSTED := 0.42
const BREATH_RATE_FRESH := 0.25  # respirations par seconde
const BREATH_RATE_EXHAUSTED := 0.9

# Fatigue de 0 (frais) à 1 (à bout) ; l'épuisement en cours la tient à 1.
static func fatigue(stamina: float, max_stamina: float, exhausted: bool = false) -> float:
	if exhausted:
		return 1.0
	var ratio := clampf(stamina / maxf(max_stamina, 0.001), 0.0, 1.0)
	if ratio >= FRESH_ABOVE:
		return 0.0
	return clampf((FRESH_ABOVE - ratio) / FRESH_ABOVE, 0.0, 1.0)

# Trois états lisibles : "frais", "fatigue", "epuise".
static func state(stamina: float, max_stamina: float, exhausted: bool = false) -> String:
	if exhausted or stamina <= 0.0:
		return "epuise"
	var ratio := stamina / maxf(max_stamina, 0.001)
	if ratio >= FRESH_ABOVE:
		return "frais"
	return "fatigue"

static func _blend(f: float, fresh: float, tired: float, exhausted_value: float) -> float:
	# Frais → fatigué sur la première moitié de la fatigue, fatigué → épuisé ensuite.
	var tired_at := (FRESH_ABOVE - TIRED_BELOW) / FRESH_ABOVE
	if f <= tired_at:
		return lerpf(fresh, tired, f / tired_at)
	return lerpf(tired, exhausted_value, (f - tired_at) / (1.0 - tired_at))

# Pose cible complète : {lean, stride, knee, breath_rate, breath_volume, fatigue, state}.
static func pose(stamina: float, max_stamina: float, exhausted: bool = false) -> Dictionary:
	var f := fatigue(stamina, max_stamina, exhausted)
	return {
		"fatigue": f,
		"state": state(stamina, max_stamina, exhausted),
		"lean": _blend(f, LEAN_FRESH, LEAN_TIRED, LEAN_EXHAUSTED),
		"stride": _blend(f, STRIDE_FRESH, STRIDE_TIRED, STRIDE_EXHAUSTED),
		"knee": _blend(f, KNEE_FRESH, KNEE_TIRED, KNEE_EXHAUSTED),
		"breath_rate": lerpf(BREATH_RATE_FRESH, BREATH_RATE_EXHAUSTED, f),
		# Le souffle ne s'entend qu'une fois fatigué.
		"breath_volume": clampf(f * 1.4 - 0.1, 0.0, 1.0),
	}

# Opacité visée de la barre d'endurance : discrète quand Sisyphe est frais.
static func bar_alpha(stamina: float, max_stamina: float, exhausted: bool = false) -> float:
	if exhausted:
		return 1.0
	var ratio := clampf(stamina / maxf(max_stamina, 0.001), 0.0, 1.0)
	if ratio > BAR_FADE_ABOVE + 0.1:
		return BAR_FADED_ALPHA
	if ratio > BAR_FADE_ABOVE:
		return lerpf(1.0, BAR_FADED_ALPHA, (ratio - BAR_FADE_ABOVE) / 0.1)
	return 1.0

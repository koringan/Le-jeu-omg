extends RefCounted

# V15.xx — Le Dévers (idée n°8 du fil « Une idée », validée par le superviseur).
# Depuis le contrôle direct (V15.63), monter revenait à tenir Z : Q/D ne servaient
# qu'aux éboulis. Désormais, pentes et raidillons penchent d'un côté et le rocher
# dérive vers l'aval, d'autant plus qu'il va vite. Le joueur le tient sur sa ligne
# par de petites corrections Q/D ; s'il le laisse filer jusqu'au bord, le rocher
# dérape et recule de quelques mètres (jamais plus de SLIP_MAX_M).
# - Aucun dévers sur les replats, ni avant le premier sommet ; il monte ensuite en
#   douceur sur RAMP_SUMMITS sommets.
# - Dans le sillon (sous le record), l'ornière annule le dévers à proportion de sa
#   profondeur : le sillon devient un rail.
# - DEVERS_SCALE règle tout (0 = coupé). Aucune clé de sauvegarde.

const SlopeProfile = preload("res://scripts/slope_profile.gd")

const DEVERS_SCALE := 1.0
# Dérive latérale de base (m/s) par type de tronçon.
const BASE_DRIFT := {"replat": 0.0, "pente": 0.28, "raidillon": 0.5}
# La dérive suit la vitesse du rocher : moitié à l'arrêt, pleine à SPEED_REF m/s, plafonnée.
const SPEED_REF := 1.5
const SPEED_FACTOR_MAX := 1.6
const RAMP_SUMMITS := 4.0
# Dérapage au bord : recul (m) plafonné, puis Sisyphe recale le rocher vers l'intérieur.
const SLIP_MAX_M := 3.0
const SLIP_BASE_M := 2.2
const SLIP_COOLDOWN := 4.0
const SLIP_RECENTER := 0.7
# Le recul se joue en glissade visible ; élan ×SLIP_MOMENTUM ; Foi du bord perdue quelques secondes.
const SLIP_SLIDE_TIME := 0.6
const SLIP_MOMENTUM := 0.4
const SLIP_EDGE_LOCK := 6.0

# Montée douce : 0 avant le premier sommet, puis 1/RAMP_SUMMITS par sommet atteint.
static func ramp(summit_count: int) -> float:
	return clampf(float(summit_count) / RAMP_SUMMITS, 0.0, 1.0)

# Réflexion n°2 : le côté du dévers bascule par tranche de « hauteur du sommet /
# BASCULES_PER_CLIMB » (jamais moins de BAND_MIN_M), pour qu'une montée garde à peu
# près le même nombre de bascules du 1er au 20e sommet, quelle que soit la vitesse.
# La force reste celle du tronçon (rien sur les replats). Dans path_hazards : une
# bascule ne revient jamais avant MIN_SWITCH_SECONDS, et la dérive remonte en douceur
# sur SWITCH_RAMP_SECONDS après chaque bascule.
const BASCULES_PER_CLIMB := 12.0
const BAND_MIN_M := 100.0
const MIN_SWITCH_SECONDS := 12.0
const SWITCH_RAMP_SECONDS := 1.5
# Dans l'ornière, le sillon ne retient que la moitié du dévers (rail à moitié).
const FURROW_HOLD_MAX := 0.5

# Côté (-1 vers la vallée, x < 0 ; +1 vers la paroi), déterministe d'après un repère.
static func side_of(start_m: float) -> float:
	var h := int(floorf(start_m)) * 73856093
	return -1.0 if (abs(h) >> 3) % 2 == 0 else 1.0

static func band_length(summit_m: float) -> float:
	return maxf(BAND_MIN_M, summit_m / BASCULES_PER_CLIMB)

static func band_side(position_m: float, summit_m: float) -> float:
	var index := int(floorf(maxf(0.0, position_m) / band_length(summit_m)))
	# Mélange de l'indice de tranche : environ une tranche sur deux change de côté.
	return -1.0 if (((index * 0x9E3779B1) ^ (index >> 3)) >> 7) & 1 == 0 else 1.0

# Force du tronçon (m/s à vitesse de référence), sans le côté.
static func magnitude_at(position_m: float) -> float:
	return float(BASE_DRIFT.get(SlopeProfile.kind_at(position_m), 0.0)) * DEVERS_SCALE

# Dérive signée (m/s, sur x) à la position donnée, à vitesse de référence, sans le rampage.
static func drift_at(position_m: float, summit_m: float = 0.0) -> float:
	return band_side(position_m, summit_m) * magnitude_at(position_m)

static func speed_factor(speed_mps: float) -> float:
	return clampf(0.5 + 0.5 * maxf(0.0, speed_mps) / SPEED_REF, 0.5, SPEED_FACTOR_MAX)

static func furrow_hold(hold: float) -> float:
	return clampf(hold, 0.0, 1.0) * FURROW_HOLD_MAX

# Dérive effective (m/s) : tronçon × vitesse × rampage × (1 - tenue du sillon).
static func drift(position_m: float, speed_mps: float, summit_count: int, hold: float = 0.0, summit_m: float = 0.0) -> float:
	return drift_at(position_m, summit_m) * speed_factor(speed_mps) * ramp(summit_count) * (1.0 - furrow_hold(hold))

# Recul d'un dérapage : grandit avec la dérive, jamais au-delà de SLIP_MAX_M.
static func slip_meters(drift_mps: float) -> float:
	return minf(SLIP_MAX_M, SLIP_BASE_M + 1.6 * absf(drift_mps))

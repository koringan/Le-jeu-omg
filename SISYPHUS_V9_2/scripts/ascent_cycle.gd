extends RefCounted

# Cycle d'ascension (lot 2 de la refonte « Ennui des dieux ») :
# monter jusqu'au sommet du cycle, voir les dieux faire choir le rocher,
# redescendre en ramassant les éclats, puis remonter plus vite jusqu'à l'ancien record.

# Sommets successifs, en mètres depuis le pied de la montagne.
const SUMMITS := [600.0, 1000.0, 1600.0, 2500.0, 4000.0, 6000.0, 9000.0, 13000.0, 18000.0, 25000.0, 32000.0]
const SUMMIT_STEP_AFTER_LAST := 8000.0
# La rampe physique s'arrête vers 138 km : aucun sommet au-delà de 120 km.
const SUMMIT_CAP := 120000.0
# Vitesse maximale du rocher en unités monde par seconde (≈ 250 m/s) :
# au-delà, la caméra et la physique décrochent ; la croissance passe par la Foi.
const MAX_WORLD_SPEED := 20.0

# Mémoire du chemin : sous le record, la force qui fait monter est triplée
# (la vitesse suit la force), et chaque mètre regagné rapporte la moitié de sa Foi.
const MEMORY_FORCE_MULTIPLIER := 3.0
const MEMORY_FAITH_RATE := 0.5

# Chute (V15.27) : le rocher vacille au sommet, dévale toute la pente en accélérant,
# s'écrase au pied ; la caméra le poursuit. FALL_DURATION est la durée maximale.
const FALL_TEETER := 1.1
const FALL_IMPACT_HOLD := 1.8
const FALL_ROLL_MIN := 3.0
const FALL_ROLL_MAX := 7.5
const FALL_DURATION := FALL_TEETER + FALL_ROLL_MAX + FALL_IMPACT_HOLD
# Redescente : Sisyphe descend le haut de la montagne (le reste est franchi en un fondu).
# V15.63 : plus de « presser le pas » sur Z ; le pas ordinaire est un peu plus vif.
const DESCENT_SPEED := 11.0
const DESCENT_FAST_MULTIPLIER := 1.9
const DESCENT_MAX_WORLD := 150.0
const DESCENT_MIN_SECONDS := 8.0
const DESCENT_STRAFE_SPEED := 4.2
const DESCENT_LANE_MIN := -2.6
const DESCENT_LANE_MAX := 2.8
const SHARD_PICK_RADIUS := 0.8
# Récompense du sommet : une part de la Foi de la montée entière.
const SUMMIT_FAITH_SHARE := 0.25

static func summit_height(index: int) -> float:
	if index < 0:
		return SUMMITS[0]
	if index < SUMMITS.size():
		return float(SUMMITS[index])
	return minf(SUMMIT_CAP, float(SUMMITS[SUMMITS.size() - 1]) + float(index - SUMMITS.size() + 1) * SUMMIT_STEP_AFTER_LAST)

# Nombre de sommets déjà dépassés par un record (sauvegardes antérieures au lot 2).
static func summits_below(record_m: float) -> int:
	var count := 0
	while summit_height(count) <= record_m and summit_height(count) < SUMMIT_CAP and count < 10000:
		count += 1
	return count

static func shard_count(world_distance: float) -> int:
	return clampi(int(world_distance / 9.0), 6, 16)

static func shards_per_pickup(summit_index: int) -> int:
	return 1 + int(summit_index / 2)

static func descent_world_distance(summit_world_distance: float) -> float:
	return minf(summit_world_distance, DESCENT_MAX_WORLD)

# Durée de la dégringolade selon la hauteur perdue : 600 m ≈ 3,3 s, 25 km ≈ 5,5 s.
static func fall_roll_duration(length_m: float) -> float:
	return clampf(2.6 + 1.5 * log(1.0 + maxf(0.0, length_m) / 300.0) / log(10.0), FALL_ROLL_MIN, FALL_ROLL_MAX)

static func fall_total_duration(length_m: float) -> float:
	return FALL_TEETER + fall_roll_duration(length_m) + FALL_IMPACT_HOLD

# Nombre de rebonds pendant la chute : plus la pente est longue, plus il y en a.
static func fall_bounces(length_m: float) -> float:
	return clampf(3.0 + length_m / 500.0, 3.0, 14.0)

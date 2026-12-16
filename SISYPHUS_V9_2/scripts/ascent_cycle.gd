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

# Chute : le rocher dévale en quelques secondes pendant que Sisyphe regarde du sommet.
const FALL_DURATION := 4.5
# Redescente : Sisyphe descend le haut de la montagne (le reste est franchi en un fondu).
const DESCENT_SPEED := 6.0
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

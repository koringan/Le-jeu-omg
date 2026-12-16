extends RefCounted

# Profil de pente du chemin (V15.5).
# Chaque zone de 500 m répète la même suite de tronçons : replats où l'on souffle,
# pentes ordinaires et raidillons où la fatalité reprend le rocher si l'on cesse
# de pousser ou de le caler. La résistance des raidillons grandit avec les zones.
# La géométrie du terrain n'est pas modifiée : la pente est ressentie par la force.

const ZONE_LENGTH := 500.0
const SEGMENTS := [
	{"kind":"replat", "length":60.0},
	{"kind":"pente", "length":100.0},
	{"kind":"raidillon", "length":25.0},
	{"kind":"pente", "length":80.0},
	{"kind":"replat", "length":40.0},
	{"kind":"raidillon", "length":40.0},
	{"kind":"pente", "length":90.0},
	{"kind":"raidillon", "length":20.0},
	{"kind":"replat", "length":45.0}
]
const REPLAT_RESISTANCE := -0.2
const RAIDILLON_RESISTANCE := 1.1
const RAIDILLON_GROWTH_PER_ZONE := 0.15
const RAIDILLON_MAX_SCALE := 3.0
# Vitesse mesurée en headless (Godot 4.4.1, V15.3) : environ 0,69 m/s par unité
# de force nette au-delà de la gravité, plus 0,04 m/s.
const METERS_PER_SECOND_PER_FORCE := 0.69
const SPEED_OFFSET := 0.04
# V15.9 : l'absence rapporte la moitié du rythme mesuré en jeu (jouer reste plus rentable).
const OFFLINE_RATE := 0.5

static func zone_scale(position_m: float) -> float:
	var zone_index := maxi(0, int(floorf(position_m / ZONE_LENGTH)))
	return minf(RAIDILLON_MAX_SCALE, 1.0 + float(zone_index) * RAIDILLON_GROWTH_PER_ZONE)

# Renvoie {kind, start, end} : le tronçon qui contient la position (en mètres).
static func segment_at(position_m: float) -> Dictionary:
	var p := maxf(0.0, position_m)
	var zone_start: float = floorf(p / ZONE_LENGTH) * ZONE_LENGTH
	var local: float = p - zone_start
	var cursor := 0.0
	for segment in SEGMENTS:
		var length := float(segment.length)
		if local < cursor + length:
			return {"kind":str(segment.kind), "start":zone_start + cursor, "end":zone_start + cursor + length}
		cursor += length
	var last: Dictionary = SEGMENTS[SEGMENTS.size() - 1]
	return {"kind":str(last.kind), "start":zone_start + ZONE_LENGTH - float(last.length), "end":zone_start + ZONE_LENGTH}

static func kind_at(position_m: float) -> String:
	return str(segment_at(position_m).kind)

# Force supplémentaire qui tire le rocher vers le bas (négative : aide).
static func resistance_at(position_m: float) -> float:
	match kind_at(position_m):
		"replat": return REPLAT_RESISTANCE
		"raidillon": return RAIDILLON_RESISTANCE * zone_scale(position_m)
	return 0.0

static func label_for(kind: String) -> String:
	match kind:
		"replat": return "REPLAT"
		"raidillon": return "RAIDILLON"
	return "PENTE"

# Distance parcourue par la seule force passive pendant une absence.
# Même règle qu'en jeu : le rocher s'arrête au pied du premier raidillon
# que la force passive ne peut pas vaincre (il n'y recule pas hors ligne).
static func offline_distance(start_m: float, passive_force: float, seconds: float, cap_m: float = INF) -> float:
	var position := maxf(0.0, start_m)
	var remaining := maxf(0.0, seconds)
	var guard := 0
	while remaining > 0.0 and guard < 100000:
		guard += 1
		var segment := segment_at(position)
		if position >= cap_m:
			break
		var speed := (METERS_PER_SECOND_PER_FORCE * (passive_force - resistance_at(position)) + SPEED_OFFSET) * OFFLINE_RATE
		if speed <= 0.01:
			break
		var to_end := maxf(0.001, float(segment.end) - position)
		var time_needed := to_end / speed
		if time_needed >= remaining:
			position += speed * remaining
			remaining = 0.0
		else:
			position = float(segment.end) + 0.0001
			remaining -= time_needed
	return minf(position, cap_m) - maxf(0.0, start_m)

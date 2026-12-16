extends RefCounted

# V15.32 — Présages. Pendant la montée, un dieu lance de temps en temps un défi
# bref : frapper N coups en cadence avant la fin du sablier. Réussi, il accorde
# une faveur passagère (force, Foi, souffle ou éclats). Raté, rien n'est perdu.
# Mécanique de « bonus à saisir » des incrémentaux actifs : elle récompense
# l'attention et la cadence, jamais l'absence.

const FIRST_AT_M := 150.0
const INTERVAL_MIN := 45.0
const INTERVAL_MAX := 85.0

const OMENS := {
	"aigle": {"god": "Zeus", "title": "L'AIGLE DE ZEUS", "need": 6, "limit": 9.0, "flawless": false,
		"reward": "force", "mult": 1.6, "duration": 20.0, "boon": "FOUDRE DE ZEUS",
		"reward_text": "force ×1,6 pendant 20 s"},
	"chouette": {"god": "Athéna", "title": "LA CHOUETTE D'ATHÉNA", "need": 5, "limit": 8.0, "flawless": true,
		"reward": "faith", "mult": 3.0, "duration": 25.0, "boon": "REGARD D'ATHÉNA",
		"reward_text": "Foi ×3 pendant 25 s"},
	"sandale": {"god": "Hermès", "title": "LA SANDALE D'HERMÈS", "need": 4, "limit": 6.0, "flawless": false,
		"reward": "breath", "mult": 0.0, "duration": 20.0, "boon": "SOUFFLE D'HERMÈS",
		"reward_text": "endurance pleine et inépuisable pendant 20 s"},
	"grenade": {"god": "Perséphone", "title": "LA GRENADE DE PERSÉPHONE", "need": 8, "limit": 12.0, "flawless": true,
		"reward": "shards", "mult": 0.0, "duration": 0.0, "boon": "GRAINES DE PERSÉPHONE",
		"reward_text": "des éclats de pierre"},
}
const ORDER := ["aigle", "chouette", "sandale", "grenade"]

var rng := RandomNumberGenerator.new()
var cooldown := 0.0
var active := ""
var hits := 0
var time_left := 0.0
var boon := ""
var boon_left := 0.0
var last_result := ""
var result_timer := 0.0
var caught := 0
var last_caught := ""

func _init(seed_value: int = 4127) -> void:
	rng.seed = seed_value
	cooldown = rng.randf_range(INTERVAL_MIN * 0.5, INTERVAL_MAX * 0.5)

static func info(key: String) -> Dictionary:
	return OMENS.get(key, {})

static func shard_reward(summit_count: int) -> int:
	return 4 + 3 * maxi(0, summit_count)

# Avance le temps. `climbing` : le rocher est en montée, sans gardien ni fenêtre ouverte.
# Rend "appear", "fail" ou "" ; une réussite est rendue par on_heave.
func update(delta: float, climbing: bool, position_m: float, interval_mult: float = 1.0) -> String:
	result_timer = maxf(0.0, result_timer - delta)
	if boon_left > 0.0:
		boon_left = maxf(0.0, boon_left - delta)
		if boon_left <= 0.0:
			boon = ""
	if active != "":
		if not climbing:
			return ""
		time_left -= delta
		if time_left <= 0.0:
			active = ""
			last_result = "fail"
			result_timer = 2.5
			cooldown = rng.randf_range(INTERVAL_MIN, INTERVAL_MAX) * interval_mult
			return "fail"
		return ""
	if not climbing or position_m < FIRST_AT_M or boon_left > 0.0:
		return ""
	cooldown -= delta
	if cooldown > 0.0:
		return ""
	active = ORDER[rng.randi_range(0, ORDER.size() - 1)]
	hits = 0
	time_left = float(OMENS[active].limit)
	return "appear"

# Un coup d'épaule pendant un présage. Rend "success" quand le défi est relevé.
func on_heave(grade: String, interval_mult: float = 1.0) -> String:
	if active == "":
		return ""
	var data: Dictionary = OMENS[active]
	if grade == "perfect":
		hits += 1
	elif bool(data.flawless) and (grade == "early" or grade == "late"):
		hits = 0
	if hits < int(data.need):
		return ""
	caught += 1
	last_caught = active
	boon = active if float(data.duration) > 0.0 else ""
	boon_left = float(data.duration)
	active = ""
	last_result = "success"
	result_timer = 2.5
	cooldown = rng.randf_range(INTERVAL_MIN, INTERVAL_MAX) * interval_mult
	return "success"

# V15.36 : les dons des dieux arrivent par les offrandes du chemin, sans défi.
func grant(key: String) -> void:
	if not OMENS.has(key):
		return
	var data: Dictionary = OMENS[key]
	active = ""
	caught += 1
	last_caught = key
	boon = key if float(data.duration) > 0.0 else ""
	boon_left = float(data.duration)

func random_key() -> String:
	return ORDER[rng.randi_range(0, ORDER.size() - 1)]

# Le rocher tombe : le présage en cours s'efface, la faveur s'arrête.
func cancel() -> void:
	active = ""
	boon = ""
	boon_left = 0.0

func force_multiplier() -> float:
	return float(OMENS.aigle.mult) if boon == "aigle" else 1.0

func faith_multiplier() -> float:
	return float(OMENS.chouette.mult) if boon == "chouette" else 1.0

func drain_multiplier() -> float:
	return 0.0 if boon == "sandale" else 1.0

func status_text() -> String:
	if active != "":
		var data: Dictionary = OMENS[active]
		return "%s — %d/%d coups en cadence%s · %.1f s\nRécompense : %s" % [data.title, hits, int(data.need), " sans faute" if bool(data.flawless) else "", maxf(0.0, time_left), data.reward_text]
	if boon != "" and boon_left > 0.0:
		var data_b: Dictionary = OMENS[boon]
		return "%s · %s · %.0f s" % [data_b.boon, data_b.reward_text.split(" pendant")[0], boon_left]
	if result_timer > 0.0 and last_result == "fail":
		return "Le présage s'est envolé."
	return ""

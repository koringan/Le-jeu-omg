extends RefCounted

# V15.32 — Vœux de l'ascension. Au pied de la montagne, après chaque chute,
# Sisyphe prononce un vœu parmi trois tirés au sort pour la montée suivante.
# Chaque vœu est un pari : un renoncement contre une récompense. Il dure
# jusqu'au prochain sommet ; il est « tenu » si le sommet est atteint.
# Mécanique des bénédictions à chaque recommencement (roguelites incrémentaux) :
# chaque montée devient une tentative différente.

const VOWS := {
	"fardeau": {"title": "Fardeau de Zeus", "text": "Force de poussée ×0,8.\nAu sommet : Révolte ×1,6.",
		"force": 0.8, "revolt": 1.6},
	"silence": {"title": "Vœu de silence", "text": "Plus aucune Foi sans pousser.\nFoi par mètre ×1,6.",
		"passive_faith": 0.0, "meter_faith": 1.6},
	"sueur": {"title": "Vœu de sueur", "text": "Endurance maximale ×0,7.\nToute la Foi ×1,4.",
		"stamina": 0.7, "meter_faith": 1.4, "passive_faith": 1.4},
	"augure": {"title": "Vœu d'augure", "text": "Deux fois plus d'offrandes sur le chemin.\nFoi sans pousser ×0,8.",
		"omen_interval": 0.5, "passive_faith": 0.8},
	"pierre": {"title": "Vœu de pierre", "text": "Au sommet : 6 éclats + 3 par sommet déjà atteint.\nFoi par mètre ×0,85.",
		"meter_faith": 0.85, "summit_shards": true},
	"hate": {"title": "Vœu de hâte", "text": "La mémoire du chemin porte ×1,5 plus vite.\nFoi du sommet ×0,5.",
		"memory": 1.5, "summit_faith": 0.5},
	"orgueil": {"title": "Vœu d'orgueil", "text": "Force de poussée ×1,25.\nChaque coup trop tôt coûte 15 d'endurance.",
		"force": 1.25, "early_cost": 15.0},
}
const ORDER := ["fardeau", "silence", "sueur", "augure", "pierre", "hate", "orgueil"]

static func is_valid(key: String) -> bool:
	return key == "" or VOWS.has(key)

static func title(key: String) -> String:
	return str(VOWS[key].title) if VOWS.has(key) else "Aucun vœu"

static func value(key: String, field: String, default_value = 1.0):
	if not VOWS.has(key):
		return default_value
	return VOWS[key].get(field, default_value)

# Trois vœux distincts, tirés de façon reproductible pour un sommet donné.
static func offer(summit_count: int, count: int = 3) -> Array[String]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7741 + summit_count * 977
	var pool: Array = ORDER.duplicate()
	var picked: Array[String] = []
	while picked.size() < count and not pool.is_empty():
		var index := rng.randi_range(0, pool.size() - 1)
		picked.append(str(pool[index]))
		pool.remove_at(index)
	return picked

static func summit_shards(summit_count: int) -> int:
	return 6 + 3 * maxi(0, summit_count - 1)

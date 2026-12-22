extends RefCounted

# V15.9 — Les Fatalités.
# Chaque dieu impose une Fatalité dès le début. La Révolte, gagnée quand le
# rocher retombe (Offrande), sert à la briser rang par rang (5 rangs).
# Quand les cinq sont brisées, les dieux se lassent : fin « Ennui des dieux ».
# Données et règles pures ; main.gd lit les effets.

const MAX_RANK := 5
const BREAK_COSTS := [5, 15, 40, 100, 250]

const GODS := {
	"zeus": {"god":"Zeus", "name":"Le Jugement", "icon":"ϟ",
		"curse":"La foudre frappe pendant la poussée et fait reculer le rocher.",
		"broken":"Chaque rang : la foudre frappe plus rarement et plus faiblement. Brisée : elle ne tombe plus."},
	"hera": {"god":"Héra", "name":"Le Poids", "icon":"⚖",
		"curse":"Le rocher pèse 6 % de plus à chaque zone franchie.",
		"broken":"Chaque rang retire un cinquième de ce poids."},
	"hades": {"god":"Hadès", "name":"La Lassitude", "icon":"☾",
		"curse":"Ton endurance maximale est réduite de 25 %.",
		"broken":"Chaque rang rend 5 % d’endurance maximale."},
	"hermes": {"god":"Hermès", "name":"L’Oubli", "icon":"☿",
<<<<<<< HEAD
		"curse":"À chaque chute, le sillon de tes montées s’efface en partie (jamais sous 40 %).",
		"broken":"Chaque rang réduit l’effacement d’un cinquième. Brisée : le sillon ne s’efface plus."},
=======
		"curse":"La mémoire du chemin est voilée : sous ton record, la remontée ne va que ×2 au lieu de ×3.",
		"broken":"Chaque rang rend un cinquième de la mémoire (×2,2, ×2,4… jusqu’à ×3)."},
>>>>>>> 4e473d0 (V15.34 — Cohérence : un seul recommencement, Révolte partout, Hermès et Thanatos)
	"thanatos": {"god":"Thanatos", "name":"La Chute", "icon":"✝",
		"curse":"Le rocher retombe toujours tout en bas.",
		"broken":"Chaque rang : le rocher s’arrête 6 % plus haut dans sa chute (30 % de ton record une fois brisée)."},
}

static func empty_ranks() -> Dictionary:
	var ranks := {}
	for key in GODS.keys():
		ranks[key] = 0
	return ranks

static func rank_of(ranks: Dictionary, god: String) -> int:
	return clampi(int(ranks.get(god, 0)), 0, MAX_RANK)

static func severity(ranks: Dictionary, god: String) -> float:
	return float(MAX_RANK - rank_of(ranks, god)) / float(MAX_RANK)

static func break_cost(ranks: Dictionary, god: String) -> int:
	var rank := rank_of(ranks, god)
	return -1 if rank >= MAX_RANK else int(BREAK_COSTS[rank])

static func all_broken(ranks: Dictionary) -> bool:
	for key in GODS.keys():
		if rank_of(ranks, key) < MAX_RANK:
			return false
	return true

static func total_broken_ranks(ranks: Dictionary) -> int:
	var total := 0
	for key in GODS.keys():
		total += rank_of(ranks, key)
	return total

# Révolte gagnée quand le rocher retombe depuis h_max mètres (R5).
# Au-delà de REVOLT_CUBIC_FROM, la courbe passe en racine cubique, raccordée sans saut :
# les hauts sommets rapportent moins, pour que l'Ennui des dieux vienne en 2-3 h humaines.
const REVOLT_CUBIC_FROM := 20000.0
static func revolt_for_height(h_max: float) -> int:
	var h := maxf(0.0, h_max)
	if h <= REVOLT_CUBIC_FROM:
		return int(floor(sqrt(h / 25.0)))
	var at_join := sqrt(REVOLT_CUBIC_FROM / 25.0)
	return int(floor(at_join * pow(h / REVOLT_CUBIC_FROM, 1.0 / 3.0)))

# --- Effets -------------------------------------------------------------

# Zeus : intervalle entre deux frappes (secondes), 0 = plus de foudre.
static func lightning_interval(ranks: Dictionary) -> float:
	var rank := rank_of(ranks, "zeus")
	return 0.0 if rank >= MAX_RANK else 40.0 + 20.0 * rank

static func lightning_impulse(ranks: Dictionary) -> float:
	return 2.6 * severity(ranks, "zeus")

# Héra : multiplicateur appliqué aux forces (actif et passif).
static func weight_multiplier(ranks: Dictionary, zone_index: int) -> float:
	return 1.0 / (1.0 + 0.06 * maxi(0, zone_index) * severity(ranks, "hera"))

# Hadès : multiplicateur d'endurance maximale.
static func stamina_multiplier(ranks: Dictionary) -> float:
	return 1.0 - 0.25 * severity(ranks, "hades")

# Hermès (V15.34) : multiplicateur de la mémoire du chemin (×2 maudit → ×3 brisé).
static func memory_multiplier(ranks: Dictionary) -> float:
	return 2.0 + 0.2 * rank_of(ranks, "hermes")

# Ancienne règle (prestige retiré) : gardée pour la compatibilité, ne sert plus en jeu.
static func faith_kept(ranks: Dictionary) -> float:
	return 0.04 * rank_of(ranks, "hermes")

# Thanatos (V15.34) : hauteur où le rocher s'arrête dans sa chute,
# 6 % du record par rang (avant : 150 m fixes, insignifiants après quelques km).
static func fall_floor(ranks: Dictionary, record_m: float = 2500.0) -> float:
	return 0.06 * float(rank_of(ranks, "thanatos")) * maxf(0.0, record_m)

extends RefCounted

# V15.6 — Arbre de la Révolte.
# Données et règles pures de l'arbre de compétences : coûts, prérequis, effets.
# main.gd ne fait que lire ces valeurs ; aucune logique de scène ici.
#
# Monnaies : "foi" (variable effort de main.gd, gardée pour la compatibilité
# des sauvegardes), "eclats" (stone_fragments), "savoir" (knowledge, fondu
# dans la Foi au lot V15.8).
#
# Les clés historiques (arms, method, rest, stonework, assistant, winch, scribe)
# sont conservées telles quelles : les sauvegardes existantes restent valides.

const BRANCH_SUMMITS := {"will": 2, "craft": 3}
const BRANCHES := [
	{"key":"trunk", "title":"LE CONDAMNÉ", "detail":"Le refus qui nourrit tout le reste."},
	{"key":"body", "title":"I — LE CORPS", "detail":"La poussée : tenir, pas après pas, frapper fort."},
	{"key":"will", "title":"II — LA VOLONTÉ", "detail":"La Foi et la Révolte : le Cri, les vœux."},
	{"key":"craft", "title":"III — L’INGÉNIOSITÉ", "detail":"Le chemin : sillon, éboulis, machines."},
]

# tier : rangée dans la branche (1 = racine de la branche).
# requires : {clé: rang minimum} — tous requis pour acheter un rang de plus.
const NODES := {
	"obstination": {"branch":"trunk", "tier":0, "name":"Obstination", "icon":"⚑", "max":500, "currency":"foi", "base":15.0, "growth":1.17,
		"detail":"+6 % de Foi · ×2 aux rangs 10, 25, 50, 100, 200", "requires":{}},

	"arms": {"branch":"body", "tier":1, "name":"Épaules de titan", "icon":"⚒", "max":200, "currency":"foi", "base":25.0, "growth":1.5,
		"detail":"+0,75 force de poussée active", "requires":{}},
	"rest": {"branch":"body", "tier":1, "name":"Second souffle", "icon":"♥", "max":200, "currency":"foi", "base":30.0, "growth":1.5,
		"detail":"+2,5 endurance récupérée / s", "requires":{"arms":1}},
	"souffle": {"branch":"body", "tier":2, "name":"Souffle long", "icon":"◯", "max":25, "currency":"foi", "base":90.0, "growth":1.45,
		"detail":"+15 endurance maximale", "requires":{"rest":2}},
	"elan": {"branch":"body", "tier":2, "name":"Élan du damné", "icon":"»", "max":20, "currency":"foi", "base":120.0, "growth":1.5,
		"detail":"L’élan monte 15 % plus vite et retombe 10 % moins vite", "requires":{"arms":3}},
	"justesse": {"branch":"body", "tier":1, "name":"Justesse du pas", "icon":"◎", "max":5, "currency":"foi", "base":60.0, "growth":1.7,
		"detail":"Le pas d’épaule revient 1,5 % plus vite quand tu tiens la poussée", "requires":{}},
	"frappe": {"branch":"body", "tier":2, "name":"Coup juste", "icon":"✊", "max":15, "currency":"foi", "base":180.0, "growth":1.5,
		"detail":"Un coup parfait pousse 6 % plus fort", "requires":{"justesse":1}},
	"serie": {"branch":"body", "tier":3, "name":"Souffle du rythme", "icon":"♪", "max":2, "currency":"foi", "base":3000.0, "growth":5.0,
		"detail":"La série monte jusqu’à ×11, puis ×12 : chaque cran au-delà de ×10 pousse plus fort", "requires":{"frappe":3}},
	"appui": {"branch":"body", "tier":3, "name":"Appui ferme", "icon":"▼", "max":7, "currency":"foi", "base":400.0, "growth":1.6,
		"detail":"−12 % de recul quand le rocher reprend du terrain", "requires":{"souffle":2, "elan":1}},
	"rage": {"branch":"body", "tier":4, "name":"Rage contre les dieux", "icon":"ϟ", "max":6, "currency":"foi", "base":1500.0, "growth":1.6,
		"detail":"Poussée héroïque (série ×10) +20 % plus longue, recharge −10 %", "requires":{"appui":2}},

	"foulee": {"branch":"body", "tier":5, "name":"Foulée de titan", "icon":"⚡", "max":5, "currency":"foi", "base":25000.0, "growth":1.9,
		"detail":"À plus de 90 % d’élan : +10 % de poussée et le rocher ne recule plus", "requires":{"rage":2}, "summits":12},
	"promethee": {"branch":"body", "tier":6, "name":"Colère de Prométhée", "icon":"☄", "max":3, "currency":"foi", "base":400000.0, "growth":2.5,
		"detail":"À la série ×10, la poussée héroïque projette le rocher vers le haut d’un coup", "requires":{"foulee":2}, "summits":18},

	"priere": {"branch":"will", "tier":1, "name":"Prière muette", "icon":"☉", "max":100, "currency":"foi", "base":40.0, "growth":1.35,
		"detail":"+0,15 Foi par seconde, même sans pousser", "requires":{"obstination":1}},
	"scribe": {"branch":"will", "tier":1, "name":"Chroniqueur de la révolte", "icon":"✎", "max":100, "currency":"foi", "base":70.0, "growth":1.6,
		"detail":"+0,6 Foi par seconde, même sans pousser", "requires":{}},
	"ferveur": {"branch":"will", "tier":2, "name":"Ferveur", "icon":"✺", "max":25, "currency":"foi", "base":150.0, "growth":1.5,
		"detail":"+25 % de Foi par mètre quand l’élan dépasse 60 %", "requires":{"priere":2}},
	"martyr": {"branch":"will", "tier":3, "name":"Martyr", "icon":"✝", "max":20, "currency":"foi", "base":300.0, "growth":1.5,
		"detail":"Quand le rocher te reprend du terrain, gagne de la Foi", "requires":{"ferveur":1}},
	"temoins": {"branch":"will", "tier":3, "name":"Témoins", "icon":"☗", "max":60, "currency":"foi", "base":500.0, "growth":1.35,
		"detail":"+0,4 Foi / s, plus en altitude · au rang 1 puis tous les 5 rangs, un Fidèle de plus te suit et travaille au chantier · dès le rang 5, ils rachètent l’Obstination pour toi", "requires":{"ferveur":2}},
	"clameur": {"branch":"will", "tier":2, "name":"Clameur", "icon":"!", "max":4, "currency":"foi", "base":800.0, "growth":1.8,
		"detail":"Cri de Révolte : la fenêtre de chaque rebond s’élargit de 0,02 s", "requires":{"priere":1}, "summits":1},
	"colere": {"branch":"will", "tier":4, "name":"Colère des damnés", "icon":"✊", "max":3, "currency":"foi", "base":6000.0, "growth":2.2,
		"detail":"Cri de Révolte : la série parfaite rapporte +5 % de Révolte du sommet en plus (×1,3 → ×1,45)", "requires":{"clameur":2}, "summits":2},
	"parole": {"branch":"will", "tier":3, "name":"Parole donnée", "icon":"✋", "max":1, "currency":"foi", "base":2500.0, "growth":2.0,
		"detail":"Une deuxième paire de stèles : quatre vœux proposés", "requires":{"ferveur":1}, "summits":1},
	"memoire": {"branch":"will", "tier":4, "name":"Mémoire du rocher", "icon":"∞", "max":6, "currency":"foi", "base":2500.0, "growth":1.6,
		"detail":"+5 % de Foi pour chaque mètre regagné sous ton record", "requires":{"temoins":3, "martyr":1}},

	"procession": {"branch":"will", "tier":5, "name":"La Procession", "icon":"♟", "max":10, "currency":"foi", "base":40000.0, "growth":1.8,
		"detail":"Un Fidèle de plus te suit et travaille au chantier · +10 % de toute la Foi", "requires":{"temoins":10}, "summits":15},
	"hymne": {"branch":"will", "tier":6, "name":"Hymne de défi", "icon":"♫", "max":5, "currency":"foi", "base":600000.0, "growth":2.2,
		"detail":"Quand la foudre de Zeus frappe : élan au maximum et 60 s de Foi passive", "requires":{"procession":3}, "summits":21},

	"atelier": {"branch":"craft", "tier":1, "name":"Atelier des Fidèles", "icon":"⚙", "max":300, "currency":"foi", "base":35.0, "growth":1.4,
		"detail":"+0,3 force automatique et +4 % de force automatique · les Fidèles du chantier frappent et portent 2 % plus vite (jusqu’à ×2)", "requires":{"obstination":1}},
	"machinerie": {"branch":"craft", "tier":1, "name":"Treuil et contrepoids", "icon":"⛓", "max":200, "currency":"eclats", "base":3.0, "growth":1.45,
		"detail":"+0,6 force automatique", "requires":{}},
	"orniere": {"branch":"craft", "tier":2, "name":"Ornière large", "icon":"≋", "max":3, "currency":"foi", "base":1500.0, "growth":2.0,
		"detail":"Le sillon te porte de 0,2 m plus loin de chaque côté", "requires":{"atelier":2}, "summits":1},
	"guetteur": {"branch":"craft", "tier":3, "name":"Guetteur du chemin", "icon":"◉", "max":5, "currency":"eclats", "base":15.0, "growth":1.6,
		"detail":"Les éboulis tombent 8 % moins souvent", "requires":{"machinerie":2}},
	"batisseurs": {"branch":"craft", "tier":5, "name":"Bâtisseurs", "icon":"⚒", "max":5, "currency":"eclats", "base":60.0, "growth":1.7,
		"detail":"Les Fidèles plantent une cale gratuite à chaque raidillon · +4 cales max", "requires":{"machinerie":4}, "summits":5},
	"rampe": {"branch":"craft", "tier":6, "name":"Rampe des Titans", "icon":"⛰", "max":5, "currency":"eclats", "base":150.0, "growth":1.8,
		"detail":"Marches plus douces, +2 max · le sillon garde 8 % de profondeur de plus après une chute", "requires":{"batisseurs":2}, "summits":9},
	"defi": {"branch":"trunk", "tier":7, "name":"Défi éternel", "icon":"✶", "max":10, "currency":"foi", "base":5000000.0, "growth":2.0,
		"detail":"+10 % de Révolte à chaque sommet", "requires":{"obstination":60}, "summits":18},
}

const CURRENCY_LABELS := {"foi":"Foi", "eclats":"éclats", "savoir":"savoir"}

# V15.43 — Anciens nœuds de « force automatique », fusionnés dans Atelier des Fidèles
# (Foi) et Treuil et contrepoids (éclats). Leurs clés restent dans upgrade_levels (à 0
# après conversion) car du code ancien les lit encore ; coûts gardés pour le remboursement.
const LEGACY_NODES := {
	"method": {"currency":"foi", "base":35.0, "growth":1.5, "into":"atelier"},
	"assistant": {"currency":"foi", "base":120.0, "growth":1.7, "into":"atelier"},
	"ruse": {"currency":"foi", "base":200.0, "growth":1.5, "into":"atelier"},
	"stonework": {"currency":"eclats", "base":3.0, "growth":1.8, "into":"machinerie"},
	"winch": {"currency":"eclats", "base":12.0, "growth":1.75, "into":"machinerie"},
	"contrepoids": {"currency":"eclats", "base":25.0, "growth":1.45, "into":"machinerie"},
}
# Force automatique que chaque rang ancien avait ajoutée à passive_power.
const LEGACY_PASSIVE := {"method":0.12, "stonework":0.18, "assistant":0.22, "winch":0.42, "contrepoids":0.5}
const ATELIER_PASSIVE := 0.3
const MACHINERIE_PASSIVE := 0.6

# Total dépensé pour les rangs 0..level-1 d'un ancien nœud.
static func legacy_spent(key: String, level: int) -> float:
	var node: Dictionary = LEGACY_NODES[key]
	var total := 0.0
	for i in range(maxi(0, level)):
		var raw := float(node.base) * pow(float(node.growth), i)
		total += ceil(raw) if str(node.currency) != "foi" else raw
	return total

# Sommets atteints pendant l'ascension en cours : les nœuds de fin de partie
# (clé "summits") n'apparaissent qu'au fil des chutes. Tenu à jour par main.gd.
static var summits_reached := 0

static func empty_levels() -> Dictionary:
	var levels := {}
	for key in NODES.keys():
		levels[key] = 0
	for key in LEGACY_NODES.keys():
		levels[key] = 0
	return levels

static func node_keys_for(branch: String) -> Array:
	var keys: Array = []
	for key in NODES.keys():
		if str(NODES[key].branch) == branch:
			keys.append(key)
	keys.sort_custom(func(a, b): return int(NODES[a].tier) < int(NODES[b].tier))
	return keys

# V16.31 — Un seul groupe de Fidèles : les mêmes marchent derrière Sisyphe et
# travaillent au chantier. Un Fidèle au 1er rang de Témoins puis un tous les 5 rangs, plus un par rang
# de Procession ; l'Atelier les fait frapper et porter plus vite.
const FIDELES_MAX := 10
static func fideles_count(levels: Dictionary) -> int:
	var temoins := level_of(levels, "temoins")
	var from_temoins := (1 + temoins / 5) if temoins > 0 else 0
	return clampi(from_temoins + level_of(levels, "procession"), 0, FIDELES_MAX)

static func fideles_pace(levels: Dictionary) -> float:
	return 1.0 + 0.02 * float(mini(level_of(levels, "atelier"), 50))

static func level_of(levels: Dictionary, key: String) -> int:
	return int(levels.get(key, 0))

# V15.69 — frein à l'inflation : chaque achat de Foi doit se mériter (viser 1-3 min de revenu).
const FOI_COST_SCALE := 3.0

static func cost(key: String, level: int) -> float:
	var node: Dictionary = NODES[key]
	var raw := float(node.base) * pow(float(node.growth), level)
	if str(node.currency) == "foi":
		raw *= FOI_COST_SCALE
	return ceil(raw) if str(node.currency) != "foi" else raw

static func cost_label(key: String, level: int) -> String:
	var currency := str(NODES[key].currency)
	return "%s %s" % [format_amount(cost(key, level)), CURRENCY_LABELS[currency]]

static func is_maxed(levels: Dictionary, key: String) -> bool:
	return level_of(levels, key) >= int(NODES[key].max)

# V15.72 — l'arbre s'ouvre par sommet : le Corps d'abord, la Volonté au 2e, l'Ingéniosité au 3e.
static func summits_needed_for(key: String) -> int:
	return maxi(int(NODES[key].get("summits", 0)), int(BRANCH_SUMMITS.get(str(NODES[key].branch), 0)))

static func lock_reason(levels: Dictionary, key: String) -> String:
	var requires: Dictionary = NODES[key].requires
	var missing: Array[String] = []
	var summits_needed := summits_needed_for(key)
	if summits_reached < summits_needed:
		missing.append("Sommet n°%d" % summits_needed)
	for required_key in requires.keys():
		if level_of(levels, required_key) < int(requires[required_key]):
			missing.append("%s rang %d" % [NODES[required_key].name, int(requires[required_key])])
	if missing.is_empty():
		return ""
	return "Prérequis : " + ", ".join(missing)

# V16.14 : réglage d'affichage du Registre (interface PC) : 1.17 M ou 1.17e6.
static var scientific_numbers := false

static func format_amount(value: float) -> String:
	if scientific_numbers and value >= 1.0e4:
		var exponent := int(floor(log(value) / log(10.0)))
		return "%.2fe%d" % [value / pow(10.0, exponent), exponent]
	if value >= 1.0e9: return "%.2f G" % (value / 1.0e9)
	if value >= 1.0e6: return "%.2f M" % (value / 1.0e6)
	if value >= 1.0e4: return "%.1f k" % (value / 1.0e3)
	return "%.0f" % value

# --- Effets -------------------------------------------------------------

# Multiplicateur de Foi gagnée par mètre.
const OBSTINATION_MILESTONES := [10, 25, 50, 100, 200]

# Multiplicateur global de Foi d'Obstination : +6 %/rang, ×2 à chaque palier.
static func obstination_multiplier(levels: Dictionary) -> float:
	var rank := level_of(levels, "obstination")
	var result := 1.0 + 0.06 * rank
	for milestone in OBSTINATION_MILESTONES:
		if rank >= milestone:
			result *= 2.0
	return result

# V15.72 — paliers aux rangs ronds : la Prière et les Fidèles doublent aussi.
const RANK_MILESTONES := {"priere": [10, 25, 50], "temoins": [10, 25, 50]}

static func rank_milestone_multiplier(levels: Dictionary, key: String) -> float:
	var result := 1.0
	for milestone in RANK_MILESTONES.get(key, []):
		if level_of(levels, key) >= int(milestone):
			result *= 2.0
	return result

static func next_rank_milestone(levels: Dictionary, key: String) -> int:
	for milestone in RANK_MILESTONES.get(key, []):
		if level_of(levels, key) < int(milestone):
			return int(milestone)
	return 0

static func next_obstination_milestone(levels: Dictionary) -> int:
	var rank := level_of(levels, "obstination")
	for milestone in OBSTINATION_MILESTONES:
		if rank < milestone:
			return milestone
	return -1

# Nœud encore « en silhouette » : aucun de ses prérequis n'est entamé.
static func is_hidden(levels: Dictionary, key: String) -> bool:
	var requires: Dictionary = NODES[key].requires
	if level_of(levels, key) > 0:
		return false
	if summits_reached < summits_needed_for(key):
		return true
	if requires.is_empty():
		return false
	for required_key in requires.keys():
		if level_of(levels, required_key) > 0:
			return false
	return true

static func faith_per_meter_multiplier(levels: Dictionary, momentum: float, pushing: bool) -> float:
	var result := obstination_multiplier(levels) * procession_faith_multiplier(levels)
	if pushing:
		result *= 1.5
	if momentum >= 60.0:
		result *= 1.0 + 0.25 * level_of(levels, "ferveur")
	return result

# Foi passive par seconde (Prière muette + Fidèles).
static func passive_faith_per_second(levels: Dictionary, distance_m: float) -> float:
	var base := 0.15 * level_of(levels, "priere") * rank_milestone_multiplier(levels, "priere")
	base += 0.4 * level_of(levels, "temoins") * (1.0 + distance_m / 10000.0) * rank_milestone_multiplier(levels, "temoins")
	return base * obstination_multiplier(levels) * procession_faith_multiplier(levels)

# --- Déblocages de fin de partie --------------------------------------

static func procession_faith_multiplier(levels: Dictionary) -> float:
	return 1.0 + 0.10 * level_of(levels, "procession")

static func stride_active(levels: Dictionary, momentum: float) -> bool:
	return level_of(levels, "foulee") > 0 and momentum >= 90.0

static func stride_force_multiplier(levels: Dictionary, momentum: float) -> float:
	return 1.0 + 0.10 * level_of(levels, "foulee") if stride_active(levels, momentum) else 1.0

static func prometheus_impulse(levels: Dictionary) -> float:
	var rank := level_of(levels, "promethee")
	return 0.0 if rank <= 0 else 9.0 + 6.0 * rank

static func hymn_faith_seconds(levels: Dictionary) -> float:
	return 60.0 * level_of(levels, "hymne")

static func extra_cales(levels: Dictionary) -> int:
	return 4 * level_of(levels, "batisseurs")

static func extra_marches(levels: Dictionary) -> int:
	return 2 * level_of(levels, "rampe")

static func marche_factor(levels: Dictionary) -> float:
	return maxf(0.1, 0.35 - 0.05 * level_of(levels, "rampe"))

static func revolt_multiplier(levels: Dictionary) -> float:
	return 1.0 + 0.10 * level_of(levels, "defi")

static func max_stamina(levels: Dictionary) -> float:
	return 100.0 + 15.0 * level_of(levels, "souffle")

static func momentum_gain_multiplier(levels: Dictionary) -> float:
	return 1.0 + 0.15 * level_of(levels, "elan")

static func momentum_decay_multiplier(levels: Dictionary) -> float:
	return maxf(0.3, 1.0 - 0.10 * level_of(levels, "elan"))

# Part du recul qui s'applique encore (1 = recul complet).
static func rollback_multiplier(levels: Dictionary) -> float:
	return maxf(0.2, 1.0 - 0.12 * level_of(levels, "appui"))

static func heroic_duration_multiplier(levels: Dictionary) -> float:
	return 1.0 + 0.20 * level_of(levels, "rage")

static func heroic_cooldown_multiplier(levels: Dictionary) -> float:
	return maxf(0.4, 1.0 - 0.10 * level_of(levels, "rage"))

# Foi accordée par Martyr quand le rocher reprend du terrain.
static func martyr_faith(levels: Dictionary, distance_m: float) -> float:
	var rank := level_of(levels, "martyr")
	if rank <= 0:
		return 0.0
	return (20.0 + distance_m * 0.03) * rank

static func passive_force_multiplier(levels: Dictionary) -> float:
	return 1.0 + 0.04 * level_of(levels, "atelier")

# --- Verbes (V15.43) ------------------------------------------------------

# Secondes ajoutées de chaque côté de la fenêtre du coup parfait.
static func cadence_window_bonus(levels: Dictionary) -> float:
	return 0.03 * level_of(levels, "justesse")

static func perfect_strength_multiplier(levels: Dictionary) -> float:
	return 1.0 + 0.06 * level_of(levels, "frappe")

static func streak_cap_bonus(levels: Dictionary) -> int:
	return level_of(levels, "serie")

static func cry_window_bonus(levels: Dictionary) -> float:
	return 0.02 * level_of(levels, "clameur")

static func cry_bonus_share(levels: Dictionary) -> float:
	return 0.05 * level_of(levels, "colere")

static func vow_choices(levels: Dictionary) -> int:
	return 3 + level_of(levels, "parole")

static func furrow_reach_bonus(levels: Dictionary) -> float:
	return 0.2 * level_of(levels, "orniere")

static func hazard_interval_multiplier(levels: Dictionary) -> float:
	return 1.0 / maxf(0.5, 1.0 - 0.08 * level_of(levels, "guetteur"))

# Part de la Foi conservée à l'Offrande (prestige).
static func faith_kept_on_prestige(levels: Dictionary) -> float:
	return minf(0.30, 0.05 * level_of(levels, "memoire"))

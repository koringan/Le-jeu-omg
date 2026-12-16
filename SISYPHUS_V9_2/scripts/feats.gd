extends RefCounted

# V15.32 — Exploits. Objectifs permanents, chacun +3 % de toute la Foi pour
# toujours. Ils donnent des buts entre deux sommets et une collection qui
# grandit (succès qui rapportent, à la manière des grands incrémentaux).

const FAITH_PER_FEAT := 0.03

# stat : clé lue dans le dictionnaire de mesures construit par ascent_rites.gd.
const FEATS := [
	{"key": "pas", "title": "Premiers pas", "text": "Pousser le rocher jusqu'à 100 m.", "stat": "record", "goal": 100.0},
	{"key": "sommet1", "title": "Ce n'était qu'un début", "text": "Atteindre un premier sommet.", "stat": "summits", "goal": 1.0},
	{"key": "sommet5", "title": "L'habitude", "text": "Atteindre 5 sommets.", "stat": "summits", "goal": 5.0},
	{"key": "sommet10", "title": "Le pli", "text": "Atteindre 10 sommets.", "stat": "summits", "goal": 10.0},
	{"key": "sommet20", "title": "La routine des dieux", "text": "Atteindre 20 sommets.", "stat": "summits", "goal": 20.0},
	{"key": "haut2k", "title": "Au-dessus des oliviers", "text": "Record de 2 000 m.", "stat": "record", "goal": 2000.0},
	{"key": "haut10k", "title": "Plus haut que l'Olympe", "text": "Record de 10 000 m.", "stat": "record", "goal": 10000.0},
	{"key": "haut50k", "title": "Là où l'air manque", "text": "Record de 50 000 m.", "stat": "record", "goal": 50000.0},
	{"key": "haut100k", "title": "Le toit du monde", "text": "Record de 100 000 m.", "stat": "record", "goal": 100000.0},
	{"key": "cadence30", "title": "Métronome", "text": "Tenir la série ×10 pendant 30 s d'affilée.", "stat": "best_streak_hold", "goal": 30.0},
	{"key": "cadence120", "title": "Cœur de pierre", "text": "Tenir la série ×10 pendant 2 min d'affilée.", "stat": "best_streak_hold", "goal": 120.0},
	{"key": "presage1", "title": "Lire le ciel", "text": "Recevoir un don des dieux (offrande).", "stat": "omens", "goal": 1.0},
	{"key": "presage10", "title": "Augure", "text": "Recevoir 10 dons des dieux.", "stat": "omens", "goal": 10.0},
	{"key": "presage50", "title": "Les dieux se répètent", "text": "Recevoir 50 dons des dieux.", "stat": "omens", "goal": 50.0},
	{"key": "voeu1", "title": "Parole tenue", "text": "Atteindre un sommet sous un vœu.", "stat": "vows_kept", "goal": 1.0},
	{"key": "voeu10", "title": "Homme de parole", "text": "Tenir 10 vœux.", "stat": "vows_kept", "goal": 10.0},
	{"key": "ombre60", "title": "Plus vite que l'ombre", "text": "Retrouver un record d'au moins 600 m en moins de 60 s.", "stat": "regain_fast60", "goal": 1.0},
	{"key": "ombre20", "title": "Le chemin par cœur", "text": "Retrouver un record d'au moins 600 m en moins de 20 s.", "stat": "regain_fast20", "goal": 1.0},
	{"key": "infatigable", "title": "Infatigable", "text": "Atteindre un sommet sans jamais s'épuiser pendant la montée.", "stat": "tireless_summits", "goal": 1.0},
	{"key": "gardien1", "title": "Briseur de portes", "text": "Vaincre un gardien.", "stat": "guardians", "goal": 1.0},
	{"key": "gardien4", "title": "Personne ne garde plus rien", "text": "Vaincre les quatre gardiens.", "stat": "guardians", "goal": 4.0},
	{"key": "fatalite1", "title": "Première fissure", "text": "Briser un rang de Fatalité.", "stat": "fates", "goal": 1.0},
	{"key": "fatalite10", "title": "Le destin se lézarde", "text": "Briser 10 rangs de Fatalités.", "stat": "fates", "goal": 10.0},
	{"key": "forge8", "title": "Mains d'airain", "text": "Totaliser 8 paliers d'outils à la Forge.", "stat": "tool_tiers", "goal": 8.0},
	{"key": "cadence300", "title": "Le battement du monde", "text": "Tenir la série ×10 pendant 5 min d'affilée.", "stat": "best_streak_hold", "goal": 300.0},
	{"key": "presage100", "title": "Familier des dieux", "text": "Recevoir 100 dons des dieux.", "stat": "omens", "goal": 100.0},
	{"key": "voeu25", "title": "Ascète", "text": "Tenir 25 vœux.", "stat": "vows_kept", "goal": 25.0},
	{"key": "infatigable10", "title": "Le souffle ne manque plus", "text": "Atteindre 10 sommets sans s'épuiser.", "stat": "tireless_summits", "goal": 10.0},
	{"key": "esquive10", "title": "Pied sûr", "text": "Esquiver 10 éboulis.", "stat": "dodges", "goal": 10.0},
	{"key": "esquive100", "title": "Le chemin ne te surprend plus", "text": "Esquiver 100 éboulis.", "stat": "dodges", "goal": 100.0},
	{"key": "offrande10", "title": "Les fidèles t'attendent", "text": "Ramasser 10 offrandes.", "stat": "offerings", "goal": 10.0},
	{"key": "pulverise10", "title": "Rien ne t'arrête", "text": "Traverser 10 éboulis en série ×10 (poussée héroïque).", "stat": "smashed", "goal": 10.0},
	{"key": "sansfaute", "title": "Sans un heurt", "text": "Atteindre un sommet sans heurter un seul éboulis.", "stat": "clean_summits", "goal": 1.0},
	{"key": "chuteparfaite", "title": "Chute parfaite", "text": "Répondre aux dieux à chaque rebond d'une chute (Cri de Révolte).", "stat": "perfect_falls", "goal": 1.0},
	{"key": "cri50", "title": "La montagne t'entend", "text": "Pousser 50 Cris de Révolte.", "stat": "cries", "goal": 50.0},
	{"key": "obstine100", "title": "Obstiné", "text": "Obstination au rang 100.", "stat": "obstination", "goal": 100.0},
]

static func faith_multiplier(count: int) -> float:
	return 1.0 + FAITH_PER_FEAT * float(maxi(0, count))

static func is_known(key: String) -> bool:
	for feat in FEATS:
		if str(feat.key) == key:
			return true
	return false

# Exploits nouvellement remplis (clés), d'après les mesures.
static func newly_done(done: Array, stats: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for feat in FEATS:
		if done.has(str(feat.key)):
			continue
		if float(stats.get(str(feat.stat), 0.0)) >= float(feat.goal):
			result.append(feat)
	return result

# L'exploit le plus proche, pour l'afficher comme but secondaire.
static func closest(done: Array, stats: Dictionary) -> Dictionary:
	var best := {}
	var best_ratio := -1.0
	for feat in FEATS:
		if done.has(str(feat.key)):
			continue
		var ratio := clampf(float(stats.get(str(feat.stat), 0.0)) / maxf(0.0001, float(feat.goal)), 0.0, 0.999)
		if ratio > best_ratio:
			best_ratio = ratio
			best = feat
	return best

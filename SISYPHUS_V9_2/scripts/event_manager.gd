extends Node

signal event_requested(data: Dictionary)

const EVENTS := {
	1: {"title":"Le serment brisé", "text":"Une stèle porte encore le nom de Sisyphe. Une voix demande si tu regrettes ton défi aux dieux.", "choices":["Je ne regrette rien (+20 effort).","Je veux comprendre (+25 Foi)."]},
	2: {"title":"Le bois silencieux", "text":"Athéna apparaît entre les cyprès. Elle propose une méthode plutôt que de la force.", "choices":["Accepter son conseil (+60 Foi, +production).","Refuser et persévérer (+35 effort)."]},
	3: {"title":"La cendre d'Héphaïstos", "text":"Une forge abandonnée rougeoie sous la roche. Quelque chose peut être réparé.", "choices":["Renforcer le matériel (+puissance).","Étudier les mécanismes (+90 Foi)."]},
	4: {"title":"Le seuil olympien", "text":"Le vent se tait. Une silhouette observe l'ascension depuis les nuages.", "choices":["Défier les dieux (+80 effort).","Demander audience (+150 Foi)."]},
	5: {"title":"Le fleuve des ombres", "text":"Une eau noire traverse le sentier sans jamais mouiller la pierre. Charon tend une main noueuse : il peut t’accorder un souffle, ou te révéler ce que les morts savent du monde.", "choices":["Boire à la source (+endurance et récupération).","Écouter les morts (+225 Foi, +Foi sans pousser)."]},
	6: {"title":"La forge sous la montagne", "text":"Héphaïstos frappe une enclume invisible. Il te propose de consacrer ses braises à la machine ou de tremper tes propres mains dans le feu.", "choices":["Améliorer l’automatisation (+production, +3 éclats).","Renforcer Sisyphe (+force, +100 effort)."]},
<<<<<<< HEAD
	7: {"title":"Le jugement d’Athéna", "text":"La déesse examine les marques laissées par le rocher. Elle ne juge pas la distance parcourue, mais ce que tu as appris en la parcourant.", "choices":["Accepter sa faveur (+1 Révolte, bonus permanents).","Consigner ce savoir (+350 Foi, +Foi sans pousser)."]},
	8: {"title":"Le dernier banquet", "text":"Au bord du seuil, les dieux dressent une table. Pour la première fois, ils te demandent ce que tu désires vraiment : leur reconnaissance, ou la force de repartir.", "choices":["Réclamer deux faveurs divines (+2 Révolte).","Reprendre des forces (+250 effort, endurance restaurée)."]},
	9: {"title":"L’épreuve du Tartare", "text":"À 4 500 mètres, une faille s’ouvre sous le sentier. Les voix des damnés promettent un raccourci, mais le prix n’est jamais gratuit.", "choices":["Marchander avec les ombres (+3 Révolte).","Étudier la faille (+600 Foi, +0,4 Foi/s)."]},
	10: {"title":"Le dernier verrou", "text":"À 5 000 mètres, le rocher s’arrête devant une porte de marbre. Zeus offre une dernière épreuve : renforcer ton ascension ou libérer la puissance accumulée dans tes machines.", "choices":["Briser le verrou (+2 force active, +200 effort).","Éveiller les machines (+0,65 force passive, +6 éclats)."]},
	11: {"title":"Les chaînes d’Atlas", "text":"À 5 500 mètres, tu découvres les chaînes qui retenaient autrefois le ciel. Atlas te propose de partager son fardeau ou de lire les noms gravés sur chaque maillon.", "choices":["Porter une part du ciel (+4 Révolte).","Étudier les chaînes (+900 Foi, +0,6 Foi/s)."]},
	12: {"title":"La bibliothèque engloutie", "text":"Une salle entière repose sous la montagne. Ses machines sont intactes, mais ses tablettes racontent une autre manière de déplacer le monde.", "choices":["Réveiller les machines (+1,1 force passive, +12 éclats).","Déchiffrer les plans (+3 force active, +350 effort)."]},
	13: {"title":"Le jugement des immortels", "text":"À 6 500 mètres, les dieux ne te demandent plus pourquoi tu pousses. Ils veulent savoir ce que tu feras de la force acquise.", "choices":["Transmettre ce savoir (+5 Révolte, +1 Foi/s).","Refuser leur verdict (+4 force active, +1,4 force passive)."]},
	14: {"title":"Les jardins des Hespérides", "text":"Au-delà des dernières arches, un jardin pousse dans la pierre. Les fruits d’or promettent une faveur immédiate ; les inscriptions sur leurs branches recèlent un savoir qui pourrait nourrir les siècles.", "choices":["Cueillir les fruits d’or (+6 Révolte, +0,8 force passive).", "Étudier les branches (+1 300 Foi, +1,1 Foi/s)."]},
	15: {"title":"Le labyrinthe de Dédale", "text":"Des couloirs mécaniques s’ouvrent sous le sentier. Dédale te propose de réveiller ses machines ou de concentrer leur ingénierie dans tes propres bras.", "choices":["Réactiver le mécanisme (+2 force passive, +20 éclats).", "Forger une nouvelle méthode (+5 force active, +500 effort)."]},
	16: {"title":"Le miroir de Narcisse", "text":"Un miroir d’eau révèle toutes tes ascensions passées. Tu peux réclamer la reconnaissance des dieux ou comprendre enfin pourquoi le rocher revient toujours.", "choices":["Accepter le reflet (+7 Révolte).", "Déchiffrer le cycle (+1 600 Foi, +1,5 Foi/s)."]},
	17: {"title":"La porte du firmament", "text":"À 8 500 mètres, la montagne s’ouvre sur une porte suspendue dans le ciel. Une dernière décision sépare la puissance brute de l’héritage que tu laisseras derrière toi.", "choices":["Laisser une trace éternelle (+8 Révolte, +1,75 Foi/s).", "Briser la porte (+6 force active, +3 force passive)."]},
	18: {"title":"La forge des bâtisseurs", "text":"À 9 000 mètres, une forge antique reconnaît les machines que tu as construites. Son feu réagit à la qualité de ton atelier.", "choices":["Consacrer l’atelier (+force passive, éclats).", "Étudier les plans (+Foi, +Foi/s)."]},
	19: {"title":"Le conseil des mécanismes", "text":"À 9 500 mètres, les artisans divins débattent de la doctrine qui guide ton ascension.", "choices":["Renforcer la doctrine (+bonus lié à ton choix).", "Refuser toute doctrine (+faveur divine)."]},
	20: {"title":"L’héritage de Sisyphe", "text":"À 10 000 mètres, tes constructions forment un réseau vivant. Les dieux proposent de le transmettre ou de le pousser jusqu’à ses limites.", "choices":["Transmettre le réseau (+Foi et récupération).", "Libérer toute la puissance (+force active et passive)."]},
	21: {"title":"Le sanctuaire des trois serments", "text":"À 10 500 mètres, trois autels répondent à ton pacte. Le dieu choisi reconnaît ta fidélité.", "choices":["Recevoir la marque de ton pacte (bonus spécialisé).", "Refuser la marque (+6 Révolte)."]},
	22: {"title":"Le cœur de la montagne", "text":"À 11 000 mètres, le rocher vibre comme un second cœur.", "choices":["Raviver le corps (endurance et élan).", "Écouter la pierre (+6 000 Foi, +4 Foi/s)."]},
	23: {"title":"Le tribunal des trois dieux", "text":"À 11 500 mètres, les dieux réclament la preuve que ton pacte a changé ton ascension.", "choices":["Assumer ton serment (+10 Révolte et bonus spécialisé).", "Convertir l’épreuve en matériaux et Foi."]},
	24: {"title":"L’ultime ascension", "text":"À 12 000 mètres, le sommet n’est plus un lieu mais une décision.", "choices":["Concentrer la puissance (+force active et passive).", "Préparer les ascensions futures (+12 Révolte, +Foi/s)."]}
=======
	7: {"title":"Le jugement d’Athéna", "text":"La déesse examine les marques laissées par le rocher. Elle ne juge pas la distance parcourue, mais ce que tu as appris en la parcourant.", "choices":["Accepter sa faveur (+1 Révolte, bonus permanents).","Consigner le savoir (+70 savoir, +production de savoir)."]},
	8: {"title":"Le dernier banquet", "text":"Au bord du seuil, les dieux dressent une table. Pour la première fois, ils te demandent ce que tu désires vraiment : leur reconnaissance, ou la force de repartir.", "choices":["Réclamer deux faveurs divines (+2 Révolte).","Reprendre des forces (+250 effort, endurance restaurée)."]},
	9: {"title":"L’épreuve du Tartare", "text":"À 4 500 mètres, une faille s’ouvre sous le sentier. Les voix des damnés promettent un raccourci, mais le prix n’est jamais gratuit.", "choices":["Marchander avec les ombres (+3 Révolte).","Étudier la faille (+120 savoir, +0,08 savoir/s)."]},
	10: {"title":"Le dernier verrou", "text":"À 5 000 mètres, le rocher s’arrête devant une porte de marbre. Zeus offre une dernière épreuve : renforcer ton ascension ou libérer la puissance accumulée dans tes machines.", "choices":["Briser le verrou (+2 force active, +200 effort).","Éveiller les machines (+0,65 force passive, +6 éclats)."]},
	11: {"title":"Les chaînes d’Atlas", "text":"À 5 500 mètres, tu découvres les chaînes qui retenaient autrefois le ciel. Atlas te propose de partager son fardeau ou de lire les noms gravés sur chaque maillon.", "choices":["Porter une part du ciel (+4 Révolte).","Étudier les chaînes (+180 savoir, +0,12 savoir/s)."]},
	12: {"title":"La bibliothèque engloutie", "text":"Une salle entière repose sous la montagne. Ses machines sont intactes, mais ses tablettes racontent une autre manière de déplacer le monde.", "choices":["Réveiller les machines (+1,1 force passive, +12 éclats).","Déchiffrer les plans (+3 force active, +350 effort)."]},
	13: {"title":"Le jugement des immortels", "text":"À 6 500 mètres, les dieux ne te demandent plus pourquoi tu pousses. Ils veulent savoir ce que tu feras de la force acquise.", "choices":["Transmettre le savoir (+5 Révolte, +0,20 savoir/s).","Refuser leur verdict (+4 force active, +1,4 force passive)."]},
	14: {"title":"Les jardins des Hespérides", "text":"Au-delà des dernières arches, un jardin pousse dans la pierre. Les fruits d’or promettent une faveur immédiate ; les inscriptions sur leurs branches recèlent un savoir qui pourrait nourrir les siècles.", "choices":["Cueillir les fruits d’or (+6 Révolte, +0,8 force passive).", "Étudier les branches (+260 savoir, +0,22 savoir/s)."]},
	15: {"title":"Le labyrinthe de Dédale", "text":"Des couloirs mécaniques s’ouvrent sous le sentier. Dédale te propose de réveiller ses machines ou de concentrer leur ingénierie dans tes propres bras.", "choices":["Réactiver le mécanisme (+2 force passive, +20 éclats).", "Forger une nouvelle méthode (+5 force active, +500 effort)."]},
	16: {"title":"Le miroir de Narcisse", "text":"Un miroir d’eau révèle toutes tes ascensions passées. Tu peux réclamer la reconnaissance des dieux ou comprendre enfin pourquoi le rocher revient toujours.", "choices":["Accepter le reflet (+7 Révolte).", "Déchiffrer le cycle (+320 savoir, +0,30 savoir/s)."]},
	17: {"title":"La porte du firmament", "text":"À 8 500 mètres, la montagne s’ouvre sur une porte suspendue dans le ciel. Une dernière décision sépare la puissance brute de l’héritage que tu laisseras derrière toi.", "choices":["Laisser une trace éternelle (+8 Révolte, +0,35 savoir/s).", "Briser la porte (+6 force active, +3 force passive)."]},
	18: {"title":"La forge des bâtisseurs", "text":"À 9 000 mètres, une forge antique reconnaît les machines que tu as construites. Son feu réagit à la qualité de ton atelier.", "choices":["Consacrer l’atelier (+force passive, éclats).", "Étudier les plans (+savoir, savoir/s)."]},
	19: {"title":"Le conseil des mécanismes", "text":"À 9 500 mètres, les artisans divins débattent de la doctrine qui guide ton ascension.", "choices":["Renforcer la doctrine (+bonus lié à ton choix).", "Refuser toute doctrine (+faveur divine)."]},
	20: {"title":"L’héritage de Sisyphe", "text":"À 10 000 mètres, tes constructions forment un réseau vivant. Les dieux proposent de le transmettre ou de le pousser jusqu’à ses limites.", "choices":["Transmettre le réseau (+savoir et récupération).", "Libérer toute la puissance (+force active et passive)."]},
	21: {"title":"Le sanctuaire des trois serments", "text":"À 10 500 mètres, trois autels répondent à ton pacte. Le dieu choisi reconnaît ta fidélité.", "choices":["Recevoir la marque de ton pacte (bonus spécialisé).", "Refuser la marque (+6 Révolte)."]},
	22: {"title":"Le cœur de la montagne", "text":"À 11 000 mètres, le rocher vibre comme un second cœur.", "choices":["Raviver le corps (endurance et élan).", "Écouter la pierre (+1 200 savoir, +0,8 savoir/s)."]},
	23: {"title":"Le tribunal des trois dieux", "text":"À 11 500 mètres, les dieux réclament la preuve que ton pacte a changé ton ascension.", "choices":["Assumer ton serment (+10 Révolte et bonus spécialisé).", "Convertir l’épreuve en matériaux et savoir."]},
	24: {"title":"L’ultime ascension", "text":"À 12 000 mètres, le sommet n’est plus un lieu mais une décision.", "choices":["Concentrer la puissance (+force active et passive).", "Préparer les ascensions futures (+12 Révolte, +savoir/s)."]}
>>>>>>> 4e473d0 (V15.34 — Cohérence : un seul recommencement, Révolte partout, Hermès et Thanatos)
}
var seen: Dictionary = {}

func try_trigger(zone_index: int, _game: Node) -> void:
	# Ne jamais perdre les événements si le joueur franchit plusieurs zones
	# pendant une longue absence ou si une sauvegarde reprend loin devant.
	for event_id in range(1, mini(zone_index, EVENTS.size()) + 1):
		var event_key := str(event_id)
		if not EVENTS.has(event_id) or seen.has(event_key):
			continue
		seen[event_key] = true
		var data: Dictionary = EVENTS[event_id].duplicate(true)
		data["id"] = event_id
		if event_id == 18:
			var upgrades: Dictionary = _game.get("upgrade_levels")
			var workshop_level := int(upgrades.get("machinerie", 0))
			data["text"] += " Atelier actuel : niveau %d." % workshop_level
			data["choices"][0] = "Allumer la forge maîtresse (+2,2 force passive, +18 éclats)." if workshop_level >= 3 else "Restaurer la forge (+1,1 force passive, +9 éclats)."
		elif event_id == 19:
			var doctrine := str(_game.get("automation_doctrine"))
			var doctrine_names := {"traction":"Chaîne de traction", "archive":"Cercle des archivistes", "cooperative":"Atelier coopératif"}
			if doctrine != "":
				data["text"] += " Ta doctrine — %s — détermine la voie la plus efficace." % str(doctrine_names.get(doctrine, doctrine))
				data["choices"][0] = "Perfectionner ta doctrine (+bonus spécialisé)."
			else:
				data["text"] += " Tu as refusé de choisir une doctrine : cette indépendance peut encore être récompensée."
				data["choices"][0] = "Forger ta propre voie (+force active et passive)."
		elif event_id == 20:
			var upgrades: Dictionary = _game.get("upgrade_levels")
			var machine_levels := int(upgrades.get("atelier", 0)) + 2 * int(upgrades.get("machinerie", 0))
			data["text"] += " Ton réseau mécanique totalise %d niveaux d’infrastructure." % machine_levels
			if machine_levels >= 8:
				data["choices"][0] = "Transmettre le grand réseau (+Foi, récupération renforcée)."
				data["choices"][1] = "Libérer la puissance du réseau (+force active et passive majeures)."
		event_requested.emit(data)
		return

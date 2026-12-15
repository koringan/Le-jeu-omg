extends Node

signal event_requested(data: Dictionary)

const EVENTS := {
	1: {"title":"Le serment brisé", "text":"Une stèle porte encore le nom de Sisyphe. Une voix demande si tu regrettes ton défi aux dieux.", "choices":["Je ne regrette rien (+20 effort).","Je veux comprendre (+5 savoir)."]},
	2: {"title":"Le bois silencieux", "text":"Athéna apparaît entre les cyprès. Elle propose une méthode plutôt que de la force.", "choices":["Accepter son conseil (+12 savoir, +production).","Refuser et persévérer (+35 effort)."]},
	3: {"title":"La cendre d'Héphaïstos", "text":"Une forge abandonnée rougeoie sous la roche. Quelque chose peut être réparé.", "choices":["Renforcer le matériel (+puissance).","Étudier les mécanismes (+18 savoir)."]},
	4: {"title":"Le seuil olympien", "text":"Le vent se tait. Une silhouette observe l'ascension depuis les nuages.", "choices":["Défier les dieux (+80 effort).","Demander audience (+30 savoir)."]},
	5: {"title":"Le fleuve des ombres", "text":"Une eau noire traverse le sentier sans jamais mouiller la pierre. Charon tend une main noueuse : il peut t’accorder un souffle, ou te révéler ce que les morts savent du monde.", "choices":["Boire à la source (+endurance et récupération).","Écouter les morts (+45 savoir, +production de savoir)."]},
	6: {"title":"La forge sous la montagne", "text":"Héphaïstos frappe une enclume invisible. Il te propose de consacrer ses braises à la machine ou de tremper tes propres mains dans le feu.", "choices":["Améliorer l’automatisation (+production, +3 éclats).","Renforcer Sisyphe (+force, +100 effort)."]},
	7: {"title":"Le jugement d’Athéna", "text":"La déesse examine les marques laissées par le rocher. Elle ne juge pas la distance parcourue, mais ce que tu as appris en la parcourant.", "choices":["Accepter sa faveur (+1 faveur divine, bonus permanents).","Consigner le savoir (+70 savoir, +production de savoir)."]},
	8: {"title":"Le dernier banquet", "text":"Au bord du seuil, les dieux dressent une table. Pour la première fois, ils te demandent ce que tu désires vraiment : leur reconnaissance, ou la force de repartir.", "choices":["Réclamer deux faveurs divines (+2 faveur).","Reprendre des forces (+250 effort, endurance restaurée)."]},
	9: {"title":"L’épreuve du Tartare", "text":"À 4 500 mètres, une faille s’ouvre sous le sentier. Les voix des damnés promettent un raccourci, mais le prix n’est jamais gratuit.", "choices":["Marchander avec les ombres (+3 faveurs divines).","Étudier la faille (+120 savoir, +0,08 savoir/s)."]},
	10: {"title":"Le dernier verrou", "text":"À 5 000 mètres, le rocher s’arrête devant une porte de marbre. Zeus offre une dernière épreuve : renforcer ton ascension ou libérer la puissance accumulée dans tes machines.", "choices":["Briser le verrou (+2 force active, +200 effort).","Éveiller les machines (+0,65 force passive, +6 éclats)."]}
}
var seen: Dictionary = {}

func try_trigger(zone_index: int, _game: Node) -> void:
	var event_key := str(zone_index)
	if not EVENTS.has(zone_index) or seen.has(event_key):
		return
	seen[event_key] = true
	var data: Dictionary = EVENTS[zone_index].duplicate(true)
	data["id"] = zone_index
	event_requested.emit(data)

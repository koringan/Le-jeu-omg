extends Node

signal event_requested(data: Dictionary)

const EVENTS := {
	1: {"title":"Le serment brisé", "text":"Une stèle porte encore le nom de Sisyphe. Une voix demande si tu regrettes ton défi aux dieux.", "choices":["Je ne regrette rien (+20 effort).","Je veux comprendre (+5 savoir)."]},
	2: {"title":"Le bois silencieux", "text":"Athéna apparaît entre les cyprès. Elle propose une méthode plutôt que de la force.", "choices":["Accepter son conseil (+12 savoir, +production).","Refuser et persévérer (+35 effort)."]},
	3: {"title":"La cendre d'Héphaïstos", "text":"Une forge abandonnée rougeoie sous la roche. Quelque chose peut être réparé.", "choices":["Renforcer le matériel (+puissance).","Étudier les mécanismes (+18 savoir)."]},
	4: {"title":"Le seuil olympien", "text":"Le vent se tait. Une silhouette observe l'ascension depuis les nuages.", "choices":["Défier les dieux (+80 effort).","Demander audience (+30 savoir)."]}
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

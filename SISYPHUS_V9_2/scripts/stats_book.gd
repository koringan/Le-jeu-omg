extends Node
# V16.14 — Registre (I) en vraie page de statistiques (interface PC) :
# 1) la Foi par seconde détaillée par source (10 dernières secondes) et les multiplicateurs ;
# 2) le dernier sommet (temps, Foi gagnée) et les 10 derniers en petit tableau ;
# 3) les totaux de la partie (Foi gagnée, sommets, chutes, temps joué) ;
# 4) le réglage d'affichage des nombres (1,17 M ou 1,17e6).
# Mesure seulement : ne change ni la Foi ni la progression. Clé de sauvegarde OPTIONNELLE
# "stats_book" (vide sur une ancienne partie : les compteurs partent de zéro).

const Progression = preload("res://scripts/progression.gd")
const Forge = preload("res://scripts/forge.gd")

const WINDOW := 10.0
const HISTORY := 10
const SOURCES := [
	["push", "Poussée et ascension"],
	["furrow", "Reprise du chemin (sillon, sous le record)"],
	["edge", "Bord du ravin (bonus)"],
	["temoins", "Fidèles"],
	["priere", "Prière muette"],
	["passive_other", "Autres revenus passifs"],
	["gifts", "Sommets, chutes et dons"],
]

var game: Node
var history: Array = []         # [{n, seconds, faith, height}], le plus récent à la fin
var total_faith := 0.0          # Foi gagnée (les dépenses ne la diminuent pas)
var play_seconds := 0.0
var falls := 0
var summit_seconds := 0.0       # temps depuis le dernier sommet
var summit_faith := 0.0         # Foi gagnée depuis le dernier sommet
var _samples: Array = []        # [horodatage, source, montant]
var _clock := 0.0
var _last_effort := -1.0

func setup(main_node: Node) -> void:
	game = main_node
	name = "StatsBook"
	if game.has_signal("summit_reached"):
		game.summit_reached.connect(_on_summit)

func to_save() -> Dictionary:
	return {"history": history, "total_faith": total_faith, "play_seconds": play_seconds, "falls": falls,
		"summit_seconds": summit_seconds, "summit_faith": summit_faith, "scientific": Progression.scientific_numbers}

func load_from(value) -> void:
	if not (value is Dictionary):
		return
	var data: Dictionary = value
	history.clear()
	var saved = data.get("history", [])
	if saved is Array:
		for entry in saved:
			if entry is Dictionary:
				history.append({"n": int(entry.get("n", 0)), "seconds": float(entry.get("seconds", 0.0)), "faith": float(entry.get("faith", 0.0)), "height": float(entry.get("height", 0.0))})
	while history.size() > HISTORY:
		history.pop_front()
	total_faith = maxf(0.0, float(data.get("total_faith", 0.0)))
	play_seconds = maxf(0.0, float(data.get("play_seconds", 0.0)))
	falls = maxi(0, int(data.get("falls", 0)))
	summit_seconds = maxf(0.0, float(data.get("summit_seconds", 0.0)))
	summit_faith = maxf(0.0, float(data.get("summit_faith", 0.0)))
	Progression.scientific_numbers = bool(data.get("scientific", false))
	_last_effort = -1.0

func _on_summit(count: int, reached: float) -> void:
	history.append({"n": count, "seconds": summit_seconds, "faith": summit_faith, "height": reached})
	while history.size() > HISTORY:
		history.pop_front()
	falls += 1
	summit_seconds = 0.0
	summit_faith = 0.0

func _process(delta: float) -> void:
	if game == null or bool(game.game_paused):
		return
	var effort: float = float(game.effort)
	if _last_effort < 0.0:
		# Premier passage (après le chargement et le rapport d'absence) : point de départ.
		_last_effort = effort
		return
	play_seconds += delta
	summit_seconds += delta
	_clock += delta
	var gained := effort - _last_effort
	_last_effort = effort
	if gained > 0.0:
		total_faith += gained
		summit_faith += gained
		_attribute(gained, delta)
	while not _samples.is_empty() and _clock - float(_samples[0][0]) > WINDOW:
		_samples.pop_front()

# Répartit le gain de l'image entre les sources (estimation : la part passive d'abord, au prorata
# des formules ; le reste selon la phase et la position du rocher).
func _attribute(gained: float, delta: float) -> void:
	var passive: float = minf(gained, float(game._passive_faith()) * delta) if game.has_method("_passive_faith") else 0.0
	if passive > 0.0:
		var levels: Dictionary = game.upgrade_levels
		var obst := Progression.obstination_multiplier(levels)
		var prayer := 0.15 * Progression.level_of(levels, "priere") * obst
		var witnesses := 0.4 * Progression.level_of(levels, "temoins") * (1.0 + float(game.distance_m) / 2000.0) * obst
		var base := maxf(0.0001, prayer + witnesses)
		var raw := Progression.passive_faith_per_second(levels, float(game.distance_m))
		var named_share := clampf(base / maxf(0.0001, raw), 0.0, 1.0) if raw > 0.0 else 0.0
		_add("priere", passive * named_share * prayer / base)
		_add("temoins", passive * named_share * witnesses / base)
		_add("passive_other", passive * (1.0 - named_share))
	var rest := gained - passive
	if rest <= 0.0:
		return
	if str(game.ascent_phase) != "climb":
		_add("gifts", rest)
		return
	# Un gros saut d'un coup (offrande, palier, don d'un dieu) n'est pas de la poussée.
	var per_meter := float(game._faith_per_meter(game.push_momentum, true)) if game.has_method("_faith_per_meter") else 1.0
	if rest > per_meter * 40.0:
		_add("gifts", rest)
		return
	if game.has_method("climb_position_m") and float(game.climb_position_m()) < float(game.distance_m) - 1.0:
		_add("furrow", rest)
		return
	var edge_mult := 1.0
	var hazards = game.get("hazards")
	if hazards != null and is_instance_valid(hazards) and hazards.has_method("edge_faith_multiplier"):
		edge_mult = maxf(1.0, float(hazards.edge_faith_multiplier()))
	var edge := rest * (1.0 - 1.0 / edge_mult)
	_add("edge", edge)
	_add("push", rest - edge)

func _add(source: String, amount: float) -> void:
	if amount > 0.0:
		_samples.append([_clock, source, amount])

func rates() -> Dictionary:
	var out := {}
	var span := clampf(_clock, 1.0, WINDOW)
	for sample in _samples:
		out[sample[1]] = float(out.get(sample[1], 0.0)) + float(sample[2]) / span
	return out

static func fmt(value: float) -> String:
	if absf(value) >= 1.0e4:
		return Progression.format_amount(value)
	if absf(value) >= 100.0:
		return "%.0f" % value
	return "%.1f" % value

static func duration(seconds: float) -> String:
	var s := int(seconds)
	if s >= 3600:
		return "%d h %02d min" % [s / 3600, (s % 3600) / 60]
	if s >= 60:
		return "%d min %02d s" % [s / 60, s % 60]
	return "%d s" % s

# Les sections de statistiques, en tête du Registre.
func lines() -> Array[String]:
	var out: Array[String] = []
	var r := rates()
	var total := 0.0
	for v in r.values():
		total += float(v)
	out.append("FOI PAR SECONDE, PAR SOURCE (10 dernières secondes, estimation)")
	for src in SOURCES:
		var v := float(r.get(src[0], 0.0))
		if v <= 0.0 and src[0] != "push":
			continue
		out.append("   %s : %s/s (%.0f %%)" % [str(src[1]), fmt(v), 100.0 * v / maxf(0.0001, total)])
	out.append("   Total : %s/s" % fmt(total))
	var levels: Dictionary = game.upgrade_levels
	var mults: Array[String] = ["Obstination ×%s" % _mult(Progression.obstination_multiplier(levels))]
	for key in ["priere", "temoins"]:
		var m := Progression.rank_milestone_multiplier(levels, key)
		if m > 1.001:
			mults.append("paliers %s ×%s" % [str(Progression.NODES[key].name), _mult(m)])
	var amulet := Forge.faith_multiplier(str(game.amulet)) if game.get("amulet") != null else 1.0
	if amulet > 1.001:
		mults.append("Forge (amulette) ×%s" % _mult(amulet))
	var ferveur := Progression.level_of(levels, "ferveur")
	if ferveur > 0:
		mults.append("Ferveur ×%s (élan ≥ 60 %%)" % _mult(1.0 + 0.25 * ferveur))
	out.append("   Multiplicateurs : " + " · ".join(mults))
	out.append("")
	out.append("DERNIER SOMMET")
	if history.is_empty():
		out.append("   Aucun sommet enregistré pour l'instant.")
	else:
		var last: Dictionary = history[history.size() - 1]
		out.append("   Sommet n°%d en %s · %s Foi gagnée · %s/s" % [int(last.n), duration(float(last.seconds)), fmt(float(last.faith)), fmt(float(last.faith) / maxf(1.0, float(last.seconds)))])
		out.append("   En cours : %s depuis le sommet, %s Foi" % [duration(summit_seconds), fmt(summit_faith)])
		out.append("")
		out.append("   LES %d DERNIERS — sommet · temps · Foi · hauteur" % history.size())
		for i in range(history.size() - 1, -1, -1):
			var e: Dictionary = history[i]
			out.append("   n°%d · %s · %s Foi · %s m" % [int(e.n), duration(float(e.seconds)), fmt(float(e.faith)), fmt(float(e.height))])
	out.append("")
	out.append("TOTAUX DE LA PARTIE")
	out.append("   Foi gagnée : %s · sommets : %d · chutes : %d · temps joué : %s" % [fmt(total_faith), int(game.summit_count), falls, duration(play_seconds)])
	out.append("   (compteurs tenus depuis la V16.14 : une partie plus ancienne les commence à zéro)")
	return out

static func _mult(m: float) -> String:
	return "%.2f" % m if m < 100.0 else fmt(m)

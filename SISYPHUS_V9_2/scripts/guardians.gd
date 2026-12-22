extends RefCounted

# Rencontres des gardiens (V15.13) : chaque gardien barre le chemin à son altitude.
# Le rocher s'arrête devant lui et une épreuve se joue avec les gestes du jeu :
# pousser (Z), retenir (S ou C), garder l'élan. Une erreur fait reculer le rocher.

const SPECS := {
	"atlas": {"name":"Atlas", "statue":"Atlas", "gate":6000.0, "revolt_height":3000.0, "reward":3,
		"intro":"ATLAS BARRE LE COL — il repousse le rocher. Pousse plus fort que lui, retiens-le (S) pour souffler."},
	"cerberus": {"name":"Cerbère", "statue":"Cerberus", "gate":25000.0, "revolt_height":6000.0, "reward":4,
		"intro":"CERBÈRE GARDE LE PASSAGE — garde ton élan au-dessus de 75. S'il te voit faiblir, il mord."},
	"athena": {"name":"Sentinelle d’Athéna", "statue":"AthenaSentinel", "gate":56000.0, "revolt_height":9000.0, "reward":5,
		"intro":"LA SENTINELLE D’ATHÉNA T’ÉPROUVE — quand elle lève sa lance, lâche Z et retiens le rocher (S)."},
	"hades": {"name":"Gardien du Tartare", "statue":"TartarusWarden", "gate":104000.0, "revolt_height":12000.0, "reward":6,
		"intro":"LE GARDIEN DU TARTARE — les ombres tirent le rocher. Pousse sans relâche ; caler ne fait que les retenir."}
}
const ORDER := ["atlas", "cerberus", "athena", "hades"]
# V16.03 « Les Jalons » : les portes sont étalées sur toute la montagne (6 / 25 / 56 / 104 km,
# vers les sommets 6, 10, 14 et 20). La victoire est enregistrée par gardien, jamais par hauteur.
# Chaque gardien rapporte la Révolte de son ancienne porte (revolt_height) : aucune récompense neuve.
# Une porte non prise n'est jamais perdue : plus de fenêtre, une montée reprise au-dessus d'elle
# déclenche la rencontre une seule fois (main.gd ne la relance pas tant qu'elle est ouverte).

var key := ""
var gauge := 0.0
var timer := 0.0
var idle_time := 0.0
var window_open := false
var window_braced := false
var window_struck := false
var successes := 0
# Échecs subis pendant l'épreuve : après ASSIST_AFTER, l'épreuve aide le joueur.
var strikes := 0
const ASSIST_AFTER := 3

static func gate_of(guardian_key: String) -> float:
	return float(SPECS[guardian_key].gate)

static func revolt_height_of(guardian_key: String) -> float:
	return float(SPECS[guardian_key].get("revolt_height", SPECS[guardian_key].gate))

# Premier gardien invaincu, dans l'ordre, quelle que soit la hauteur (position_m gardé pour les appels).
static func next_gate(claimed: Array, _position_m: float = 0.0) -> Dictionary:
	for guardian_key in ORDER:
		if claimed.has(guardian_key):
			continue
		return {"key":guardian_key, "gate":gate_of(guardian_key)}
	return {}

func start(guardian_key: String) -> void:
	key = guardian_key
	timer = 0.0
	idle_time = 0.0
	successes = 0
	strikes = 0
	window_open = false
	window_braced = false
	window_struck = false
	gauge = 50.0 if key == "atlas" else 0.0

# Avance l'épreuve. Renvoie {result: "" | "won", setback_m: mètres de recul, signal: texte bref ou ""}.
func update(delta: float, pushing: bool, bracing: bool, momentum: float) -> Dictionary:
	timer += delta
	var setback := 0.0
	var signal_text := ""
	match key:
		"atlas":
			if pushing:
				gauge += 12.0 * (1.0 + momentum / 100.0) * delta
				gauge -= 10.0 * delta
			elif not bracing:
				gauge -= 10.0 * delta
			if gauge <= 0.0:
				gauge = 50.0
				setback = 40.0
				signal_text = "ATLAS T’A REPOUSSÉ"
		"cerberus":
			if pushing and momentum >= 75.0:
				gauge += 100.0 / 12.0 * delta
			elif momentum < 40.0:
				gauge -= 15.0 * delta
			idle_time = 0.0 if pushing else idle_time + delta
			if idle_time >= 4.0 and timer > 3.0:
				idle_time = 0.0
				setback = 25.0
				gauge -= 20.0
				signal_text = "CERBÈRE A MORDU"
		"athena":
			# La lance se lève à 3,0 s (avertissement) et frappe qui pousse à partir de 3,6 s.
			# Aide (V15.7x) : après 3 coups de lance, elle se lève plus tôt et il suffit de lâcher Z.
			var phase := fmod(timer, 5.0)
			var raised := phase >= (2.4 if assisted() else 3.0)
			var striking := phase >= 3.6
			if raised and not window_open:
				window_open = true
				window_braced = false
				window_struck = false
				signal_text = "LA LANCE SE LÈVE — LÂCHE Z !" if assisted() else "LA LANCE SE LÈVE — LÂCHE Z, RETIENS (S) !"
			if window_open and raised:
				if striking and pushing and not window_struck:
					window_struck = true
					strikes += 1
					setback = 20.0
					gauge -= 25.0
					signal_text = "LA LANCE A FRAPPÉ"
				elif not pushing and (bracing or assisted()):
					window_braced = true
			if window_open and not raised:
				window_open = false
				if window_braced and not window_struck:
					gauge += 25.0
					successes += 1
		"hades":
			if pushing:
				gauge += 5.0 * delta
				idle_time = 0.0
			elif bracing:
				gauge -= 2.0 * delta
				idle_time = 0.0
			else:
				gauge -= 8.0 * delta
				idle_time += delta
				if idle_time >= 2.0:
					idle_time = 0.0
					setback = 10.0
					signal_text = "LES OMBRES TIRENT LE ROCHER"
	gauge = clampf(gauge, 0.0, 100.0)
	return {"result":"won" if gauge >= 100.0 else "", "setback_m":setback, "signal":signal_text}

# Coût d'endurance de la poussée pendant l'épreuve.
func stamina_multiplier() -> float:
	match key:
		"atlas": return 1.5
		"hades": return 1.4
	return 1.0

func assisted() -> bool:
	return strikes >= ASSIST_AFTER

# Consigne courte et grosse, au centre de l'écran (V15.7x) : ce qu'il faut faire maintenant.
func prompt_text() -> String:
	match key:
		"atlas": return "ATLAS POUSSE — TIENS Z, RETIENS (S) POUR SOUFFLER"
		"cerberus": return "CERBÈRE — GARDE L'ÉLAN : NE LÂCHE PAS Z" if idle_time < 2.0 else "CERBÈRE VA MORDRE — REPRENDS Z !"
		"athena":
			if window_open:
				return "LANCE LEVÉE — LÂCHE Z !" if assisted() else "LANCE LEVÉE — LÂCHE Z, RETIENS (S) !"
			return "SENTINELLE D'ATHÉNA — POUSSE, ET LÂCHE QUAND LA LANCE SE LÈVE"
		"hades": return "LES OMBRES TIRENT — NE T'ARRÊTE PAS"
	return ""

func status_text() -> String:
	var spec: Dictionary = SPECS[key]
	match key:
		"atlas": return "%s — bras de fer : %.0f %%" % [str(spec.name).to_upper(), gauge]
		"cerberus": return "%s — élan tenu : %.0f %% · ne relâche pas plus de 4 s" % [str(spec.name).to_upper(), gauge]
		"athena": return "%s — lances parées : %d / 4 %s" % [str(spec.name).to_upper(), int(round(gauge / 25.0)), "· LANCE LEVÉE : RETIENS (S) !" if window_open else ""]
		"hades": return "%s — résistance aux ombres : %.0f %%" % [str(spec.name).to_upper(), gauge]
	return ""

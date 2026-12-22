extends RefCounted

# V16.32 — Coup d'épaule frappé. Tenir Z pousse seul, pas après pas (V15.63).
# En plus, et sans obligation : frapper ESPACE (ou clic) sur le pas, au moment où
# le pied part, donne un coup plus fort et fait monter la série d'un cran de plus.
# Le joueur attentif monte plus vite ; celui qui tient Z avance comme avant.
# Rater ne coûte rien, sauf le bonus du pas suivant ; marteler ne paie pas.
# Règles pures : main.gd appelle press() à l'appui et on_step() à chaque pas.

const TOLERANCE := 0.15      # secondes, de chaque côté du pas
const MIN_GAP := 0.3         # deux frappes plus rapprochées : martèlement, raté
const STRENGTH_MULT := 1.3   # force du coup frappé
const STREAK_EXTRA := 1      # crans de série en plus

var pending := false
var locked := false
var since_press := 99.0
var struck := 0
var missed := 0
var best_run := 0
var run := 0
var feedback := ""
var feedback_timer := 0.0

func update(delta: float) -> void:
	since_press += delta
	feedback_timer = maxf(0.0, feedback_timer - delta)

# since : temps depuis le dernier pas ; interval : intervalle du pas en cours.
# « now » : le pas qui vient de partir est frappé ; « pending » : le prochain le sera ;
# « miss » : hors du temps (pas de pénalité de série) ; « » : ignoré.
func press(since: float, interval: float) -> String:
	var gap := since_press
	since_press = 0.0
	if gap < MIN_GAP:
		pending = false
		locked = true
		return _miss()
	if locked:
		return ""
	if since <= TOLERANCE and since < interval * 0.5:
		return _hit()
	if interval - since <= TOLERANCE:
		pending = true
		return "pending"
	locked = true
	return _miss()

# Appelé à chaque pas. Vrai si ce pas était annoncé par une frappe juste avant.
func on_step() -> bool:
	var was := pending
	pending = false
	locked = false
	if was:
		_hit()
	return was

func reset() -> void:
	pending = false
	locked = false
	run = 0

func _hit() -> String:
	struck += 1
	run += 1
	best_run = maxi(best_run, run)
	feedback = "FRAPPÉ"
	feedback_timer = 0.6
	return "now"

func _miss() -> String:
	missed += 1
	run = 0
	feedback = "À CONTRETEMPS"
	feedback_timer = 0.6
	return "miss"

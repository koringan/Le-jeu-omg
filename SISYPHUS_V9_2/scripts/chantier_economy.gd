extends Node
## Chantier libre (prototype, fil gameplay) : la boucle de gain en main.
## Chaque pierre livrée au chantier des Fidèles rapporte un éclat (la monnaie de la Forge) ;
## au chantier, R forge sur place le prochain outil utile (harnais, mains, levier, pieds),
## dans la limite des paliers ouverts par les cols (Forge.col_gate). Porter → livrer → gagner
## → acheter un panier, une masse, une grue → porter plus, casser plus vite.

const Forge = preload("res://scripts/forge.gd")
const PassPlan = preload("res://scripts/pass_plan.gd")
const PRIORITY := ["harnais", "mains", "levier", "pieds"]
const SHOP_RADIUS := 2.4

var site: Node
var earned := 0
var faith_earned := 0.0
var forged := 0
var auto_buy := false

func setup(pass_site: Node) -> void:
	site = pass_site
	name = "ChantierEconomy"

func on_deposit(stones: int) -> void:
	if site == null or site.game == null:
		return
	site.game.stone_fragments = int(site.game.stone_fragments) + stones
	earned += stones
	# Et la Foi de quelques secondes de prière des Fidèles (branché sur l'économie du jeu).
	if site.game.has_method("_passive_faith"):
		var faith := float(stones) * PassPlan.STONE_FAITH_SECONDS * maxf(1.0, float(site.game._passive_faith()))
		site.game.effort = float(site.game.effort) + faith
		faith_earned += faith

## On forge au muret des Fidèles, et aussi au mur qu'on bâtit (cols 7 et plus).
func at_shop() -> bool:
	if site == null or not bool(site.active) or not is_instance_valid(site._depot):
		return false
	var w: Vector3 = site.walker
	if site.build.near(w):
		return true
	var d: Vector3 = site._depot.global_position
	return Vector2(d.x - w.x, d.z - w.z).length() <= SHOP_RADIUS

## Le prochain outil à forger : [slot, coût] ou [] s'il n'y en a pas d'ouvert.
func next_offer() -> Array:
	var game = site.game
	var order: Array = PRIORITY.duplicate()
	# Un rocher trop lourd attend : la grue d'abord.
	if site.boulders.heavy_left() and int(game.tools.get("levier", 0)) < PassPlan.CRANE_TIER:
		order.erase("levier")
		order.push_front("levier")
	for slot in order:
		if Forge.lock_reason(game.upgrade_levels, slot) != "":
			continue
		var cost := Forge.next_cost(game.tools, slot)
		if cost.is_empty():
			continue
		return [slot, cost]
	return []

func affordable(offer: Array) -> bool:
	if offer.is_empty():
		return false
	var cost: Array = offer[1]
	return int(site.game.stone_fragments) >= int(cost[0]) and float(site.game.effort) >= float(cost[1])

func buy() -> bool:
	var offer := next_offer()
	if not affordable(offer):
		return false
	var slot: String = offer[0]
	var before := Forge.tier_of(site.game.tools, slot)
	site.game._forge_tool(slot)
	if Forge.tier_of(site.game.tools, slot) > before:
		forged += 1
		var tier := Forge.tier_of(site.game.tools, slot)
		site._banner("FORGÉ AU CHANTIER : %s" % str(Forge.SLOTS[slot].tiers[tier]).to_upper(), 3.0)
		return true
	return false

func _process(_delta: float) -> void:
	if auto_buy and at_shop() and int(site.carried) == 0:
		buy()

func _unhandled_input(event: InputEvent) -> void:
	if site == null or not bool(site.active) or bool(site.game.game_paused):
		return
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_R and at_shop():
		buy()
		get_viewport().set_input_as_handled()

func status_text() -> String:
	if site == null or not bool(site.active):
		return ""
	var s := " · Éclats : %d" % int(site.game.stone_fragments)
	if at_shop():
		var offer := next_offer()
		if not offer.is_empty():
			var slot: String = offer[0]
			var tier := Forge.tier_of(site.game.tools, slot) + 1
			s += "\nR : forger %s (%s)%s" % [str(Forge.SLOTS[slot].tiers[tier]), Forge.cost_label(offer[1]), "" if affordable(offer) else " — pas assez"]
	return s

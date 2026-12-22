extends Node

# V16.12 — Outils actifs (validés par mARIUS avec les automates) : chaque outil de la Forge
# gagne un geste, sur les touches 1 à 4, avec une longue recharge. Pas de fenêtre de
# timing ni de pénalité : un geste prêt attend le joueur. Au palier 4, l'outil peut être
# « confié aux Fidèles » : il part seul dès qu'il est prêt, sur son terrain.
# Les passifs et variantes de la Forge (forge.gd) ne changent pas. Aucune ressource neuve.
# Sauvegarde : clés optionnelles "tool_cooldowns" (secondes restantes) et "tool_auto".

const Forge = preload("res://scripts/forge.gd")
const Omens = preload("res://scripts/omens.gd")

const ORDER := ["mains", "pieds", "levier", "harnais"]
const GESTURES := {
	"mains": {"key": KEY_1, "name": "Briser", "cooldown": 90.0,
		"detail": "Les éboulis devant le rocher volent en éclats (et en éclats de pierre)"},
	"pieds": {"key": KEY_2, "name": "Prendre appui", "cooldown": 120.0,
		"detail": "Un moment, le rocher ne recule plus et le Dévers n'a plus prise"},
	"levier": {"key": KEY_3, "name": "Pesée", "cooldown": 180.0,
		"detail": "Le rocher bondit, et un gardien perd une part de sa résistance"},
	"harnais": {"key": KEY_4, "name": "Atteler les Fidèles", "cooldown": 240.0,
		"detail": "Un moment, la force automatique triple et Sisyphe souffle en poussant"},
}
const AUTO_TIER := 4
# Chantier libre (22/12, validé par mARIUS) : les outils se prennent en main au chantier
# (pass_site.gd). Les gestes 1-4 en montée sont retirés ; leurs clés de sauvegarde
# (tool_cooldowns, tool_auto) sont lues puis ignorées, et plus écrites.
const REPLACED_BY_CHANTIER := true
# Effets par palier t (1..4).
const BREAK_RANGE_BASE := 40.0
const BREAK_RANGE_PER_TIER := 10.0
const ANCHOR_BASE := 6.0
const ANCHOR_PER_TIER := 2.0
const HEAVE_METERS_PER_TIER := 3.0
const HEAVE_GAUGE_BASE := 10.0
const HEAVE_GAUGE_PER_TIER := 5.0
const HARNESS_BASE := 15.0
const HARNESS_PER_TIER := 5.0
const HARNESS_MULT_PER_TIER := 0.5
const HARNESS_BREATH := 6.0

var game: Node
var cooldowns := {"mains": 0.0, "pieds": 0.0, "levier": 0.0, "harnais": 0.0}
var auto := {"mains": false, "pieds": false, "levier": false, "harnais": false}
var anchor_left := 0.0
var harness_left := 0.0
var harness_mult := 1.0
var used := {"mains": 0, "pieds": 0, "levier": 0, "harnais": 0}
# Joueur simulé : se sert des gestes comme le feraient les Fidèles.
var autopilot := false

func setup(main_node: Node) -> void:
	game = main_node
	name = "ToolGestures"

# --- Règles pures ---------------------------------------------------------------

static func tier(tools: Dictionary, slot: String) -> int:
	return Forge.tier_of(tools, slot)

static func break_range_m(t: int) -> float:
	return BREAK_RANGE_BASE + BREAK_RANGE_PER_TIER * float(t)

static func anchor_seconds(t: int) -> float:
	return ANCHOR_BASE + ANCHOR_PER_TIER * float(t)

static func harness_seconds(t: int) -> float:
	return HARNESS_BASE + HARNESS_PER_TIER * float(t)

static func harness_multiplier(t: int) -> float:
	return 1.0 + HARNESS_MULT_PER_TIER * float(t)

static func heave_gauge(t: int) -> float:
	return HEAVE_GAUGE_BASE + HEAVE_GAUGE_PER_TIER * float(t)

static func can_auto(tools: Dictionary, slot: String) -> bool:
	return tier(tools, slot) >= AUTO_TIER

func unlocked(slot: String) -> bool:
	return not REPLACED_BY_CHANTIER and game != null and tier(game.tools, slot) > 0

func gesture_ready(slot: String) -> bool:
	return unlocked(slot) and float(cooldowns.get(slot, 0.0)) <= 0.0

func cooldown_ratio(slot: String) -> float:
	return clampf(float(cooldowns.get(slot, 0.0)) / float(GESTURES[slot].cooldown), 0.0, 1.0)

func set_auto(slot: String, enabled: bool) -> void:
	auto[slot] = enabled and game != null and can_auto(game.tools, slot)

# --- Effets lus par main.gd / path_hazards.gd ---------------------------------------

func anchored() -> bool:
	return anchor_left > 0.0

func passive_multiplier() -> float:
	return harness_mult if harness_left > 0.0 else 1.0

# --- Déclenchement ----------------------------------------------------------------

func _can_use() -> bool:
	if REPLACED_BY_CHANTIER or game == null or str(game.ascent_phase) != "climb" or bool(game.game_paused):
		return false
	var panel = game.get("event_panel")
	return not (panel != null and is_instance_valid(panel) and panel.visible)

func trigger(slot: String) -> bool:
	if not GESTURES.has(slot) or not gesture_ready(slot) or not _can_use():
		return false
	var t := tier(game.tools, slot)
	match slot:
		"mains":
			var broken := _break_rubble(break_range_m(t))
			var shards := maxi(1, t) + broken * maxi(1, int(Omens.shard_reward(int(game.summit_count)) / 4))
			game.stone_fragments += shards
			game.push_momentum = minf(100.0, float(game.push_momentum) + 8.0)
			_banner("BRISER — %d éboulis en éclats · +%d éclats" % [broken, shards])
		"pieds":
			anchor_left = anchor_seconds(t)
			_banner("PRENDRE APPUI — le rocher ne recule plus (%d s)" % int(anchor_left))
		"levier":
			var boulder: RigidBody3D = game.boulder
			if is_instance_valid(boulder) and game.encounter == null:
				var uphill := Vector3(0.0, float(game.CLIMB_SLOPE), -1.0).normalized()
				boulder.apply_central_impulse(uphill * HEAVE_METERS_PER_TIER * float(t) * float(game.WORLD_Z_PER_METER) * 18.1)
			if game.encounter != null:
				game.encounter.gauge = minf(99.0, float(game.encounter.gauge) + heave_gauge(t))
			game.push_momentum = 100.0
			_banner("PESÉE — le levier soulève le rocher")
		"harnais":
			harness_left = harness_seconds(t)
			harness_mult = harness_multiplier(t)
			_banner("LES FIDÈLES S'ATTELLENT — force automatique ×%.1f (%d s)" % [harness_mult, int(harness_left)])
	cooldowns[slot] = float(GESTURES[slot].cooldown)
	used[slot] = int(used[slot]) + 1
	return true

# Terrain où le geste sert : c'est là que les Fidèles (et le joueur simulé) le lancent.
func wants(slot: String) -> bool:
	if not gesture_ready(slot) or not _can_use():
		return false
	match slot:
		"mains":
			return _rubble_ahead(break_range_m(tier(game.tools, slot))) > 0
		"pieds":
			return str(game.current_slope_kind) == "raidillon" or (game.encounter != null and str(game.encounter.key) == "athena")
		"levier":
			return game.encounter != null
		"harnais":
			return game.encounter == null and str(game.current_slope_kind) != "replat"
	return false

func _process(delta: float) -> void:
	if game == null or REPLACED_BY_CHANTIER:
		return
	for slot in ORDER:
		cooldowns[slot] = maxf(0.0, float(cooldowns[slot]) - delta)
	if str(game.ascent_phase) != "climb":
		anchor_left = 0.0
		harness_left = 0.0
	anchor_left = maxf(0.0, anchor_left - delta)
	harness_left = maxf(0.0, harness_left - delta)
	if harness_left > 0.0 and bool(game.active_push) and not bool(game.exhausted):
		game.stamina = minf(float(game._max_stamina()), float(game.stamina) + HARNESS_BREATH * delta)
	for slot in ORDER:
		if (autopilot or (bool(auto[slot]) and can_auto(game.tools, slot))) and wants(slot):
			trigger(slot)

func _input(event: InputEvent) -> void:
	if REPLACED_BY_CHANTIER or game == null or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var tutorial = game.get("tutorial_panel")
	if tutorial != null and is_instance_valid(tutorial) and tutorial.visible:
		return
	for slot in ORDER:
		if event.physical_keycode == int(GESTURES[slot].key) or event.keycode == int(GESTURES[slot].key):
			if trigger(slot):
				get_viewport().set_input_as_handled()
			return

# --- Éboulis ------------------------------------------------------------------------

func _rubble_ahead(range_m: float) -> int:
	return _scan_rubble(range_m, false)

func _break_rubble(range_m: float) -> int:
	return _scan_rubble(range_m, true)

func _scan_rubble(range_m: float, smash: bool) -> int:
	var hazards = game.get("hazards")
	if hazards == null or not is_instance_valid(hazards) or not is_instance_valid(game.boulder):
		return 0
	var z0: float = game.boulder.global_position.z
	var reach := range_m * float(game.WORLD_Z_PER_METER)
	var count := 0
	for item in hazards.items:
		if str(item.kind) != "rubble" or bool(item.done):
			continue
		var z := float(item.z)
		if z <= z0 and z >= z0 - reach:
			count += 1
			if smash:
				item.done = true
				var node = item.node
				if is_instance_valid(node):
					node.visible = false
				hazards.smashed += 1
	return count

func _banner(text: String) -> void:
	var hud = game.get("hud_reveal")
	if hud != null and is_instance_valid(hud) and hud.has_method("show_banner"):
		hud.show_banner(text)

# --- Sauvegarde ---------------------------------------------------------------------

func to_save() -> Dictionary:
	if REPLACED_BY_CHANTIER:
		return {}
	return {"tool_cooldowns": cooldowns.duplicate(), "tool_auto": auto.duplicate()}

func load_from(parsed: Dictionary) -> void:
	var saved_cd = parsed.get("tool_cooldowns", {})
	var saved_auto = parsed.get("tool_auto", {})
	for slot in ORDER:
		var cd := 0.0
		if typeof(saved_cd) == TYPE_DICTIONARY:
			cd = float(saved_cd.get(slot, 0.0)) if typeof(saved_cd.get(slot, 0.0)) in [TYPE_INT, TYPE_FLOAT] else 0.0
		cooldowns[slot] = clampf(cd, 0.0, float(GESTURES[slot].cooldown))
		var on := false
		if typeof(saved_auto) == TYPE_DICTIONARY:
			var v = saved_auto.get(slot, false)
			on = typeof(v) == TYPE_BOOL and v
		auto[slot] = on and game != null and can_auto(game.tools, slot)

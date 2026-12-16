extends RefCounted

# V15.7 — La Forge : outils de Sisyphe.
# Quatre emplacements forgés palier par palier (éclats + Foi) et une amulette.
# Un outil change le geste (endurance, recul, Sursaut, calage) et se voit sur Sisyphe.
# Données et règles pures ; main.gd lit les multiplicateurs et appelle apply_visuals.

const MAX_TIER := 4

const SLOTS := {
	"mains": {
		"title":"MAINS", "icon":"✋",
		"tiers":["Mains nues", "Bandelettes de lin", "Gants de cuir", "Gantelets de bronze", "Poings d’airain"],
		"effect":"+12 % force active et −5 % d’endurance dépensée par palier",
		"requires":{}, "lock":"",
		"colors":["c99a72", "e6dcc4", "7a5236", "b98a46", "6f5a2c"],
	},
	"pieds": {
		"title":"PIEDS", "icon":"▟",
		"tiers":["Pieds nus", "Sandales cloutées", "Bottes lacées", "Grèves de bronze", "Talons de Talos"],
		"effect":"−15 % de recul et +10 % de récupération en calant par palier",
		"requires":{}, "lock":"",
		"colors":["493629", "5d4330", "6b4a2e", "b0874a", "8f6b3a"],
	},
	"levier": {
		"title":"LEVIER", "icon":"╱",
		"tiers":["Aucun levier", "Bâton d’olivier", "Levier de chêne", "Levier cerclé de fer", "Pieu de Prométhée"],
		"effect":"Poussée héroïque (série ×10) +0,25 de force et −8 % de recharge par palier",
		"requires":{"stonework":1}, "lock":"Taille de pierre rang 1",
		"colors":["000000", "8a7a4a", "6e4a2a", "5c5c5c", "d98c3a"],
	},
	"harnais": {
		"title":"HARNAIS", "icon":"⌇",
		"tiers":["Aucun harnais", "Corde de chanvre", "Harnais de cuir", "Joug de bronze", "Chaînes brisées"],
		"effect":"+0,25 force automatique et −6 % d’endurance dépensée par palier",
		"requires":{"assistant":1}, "lock":"Aides mécaniques rang 1",
		"colors":["000000", "b39b6a", "6a4630", "a87e42", "4a4a50"],
	},
}

# Coût du palier t (1..4) : [éclats, Foi].
const TIER_COSTS := [[0, 0.0], [4, 80.0], [15, 600.0], [45, 4000.0], [120, 25000.0]]

const AMULETS := {
	"olivier": {"name":"Rameau d’olivier", "detail":"+25 % de Foi", "cost":[10, 1500.0]},
	"obole": {"name":"Obole de Charon", "detail":"+10 % de Foi pour chaque mètre regagné sous ton record", "cost":[25, 3000.0]},
	"icare": {"name":"Plume d’Icare", "detail":"L’élan monte 25 % plus vite", "cost":[20, 2500.0]},
}
const AMULET_REQUIREMENT := {"priere":3}

static func empty_tools() -> Dictionary:
	var tools := {}
	for key in SLOTS.keys():
		tools[key] = 0
	return tools

static func tier_of(tools: Dictionary, slot: String) -> int:
	return clampi(int(tools.get(slot, 0)), 0, MAX_TIER)

static func lock_reason(levels: Dictionary, slot: String) -> String:
	var requires: Dictionary = SLOTS[slot].requires
	for key in requires.keys():
		if int(levels.get(key, 0)) < int(requires[key]):
			return "Prérequis : " + str(SLOTS[slot].lock)
	return ""

static func next_cost(tools: Dictionary, slot: String) -> Array:
	var tier := tier_of(tools, slot)
	if tier >= MAX_TIER:
		return []
	return TIER_COSTS[tier + 1]

static func amulet_lock_reason(levels: Dictionary) -> String:
	if int(levels.get("priere", 0)) < int(AMULET_REQUIREMENT.priere):
		return "Prérequis : Prière muette rang 3"
	return ""

static func cost_label(cost: Array) -> String:
	if cost.is_empty():
		return "PALIER MAX"
	return "%d éclats · %s Foi" % [int(cost[0]), "%.0f" % float(cost[1])]

# --- Effets -------------------------------------------------------------

static func active_force_multiplier(tools: Dictionary) -> float:
	return 1.0 + 0.12 * tier_of(tools, "mains")

static func stamina_drain_multiplier(tools: Dictionary) -> float:
	return maxf(0.35, (1.0 - 0.05 * tier_of(tools, "mains")) * (1.0 - 0.06 * tier_of(tools, "harnais")))

static func rollback_multiplier(tools: Dictionary) -> float:
	return maxf(0.3, 1.0 - 0.15 * tier_of(tools, "pieds"))

static func brace_recovery_bonus(tools: Dictionary) -> float:
	return 1.0 + 0.10 * tier_of(tools, "pieds")

static func heroic_force_bonus(tools: Dictionary) -> float:
	return 0.25 * tier_of(tools, "levier")

static func heroic_cooldown_multiplier(tools: Dictionary) -> float:
	return 1.0 - 0.08 * tier_of(tools, "levier")

static func passive_force_bonus(tools: Dictionary) -> float:
	return 0.25 * tier_of(tools, "harnais")

static func faith_multiplier(amulet: String) -> float:
	return 1.25 if amulet == "olivier" else 1.0

static func faith_kept_bonus(amulet: String) -> float:
	return 0.10 if amulet == "obole" else 0.0

static func momentum_gain_multiplier(amulet: String) -> float:
	return 1.25 if amulet == "icare" else 1.0

# --- Visuels ------------------------------------------------------------

static func _mat(hex: String, metal: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(hex)
	material.metallic = metal
	material.roughness = 0.45 if metal > 0.0 else 0.85
	return material

static func _clear(parent: Node, node_name: String) -> void:
	if not is_instance_valid(parent):
		return
	var old := parent.get_node_or_null(node_name)
	if old:
		parent.remove_child(old)
		old.queue_free()

# Habille Sisyphe selon ses outils. Les pièces sont des enfants des membres,
# elles suivent donc l'animation de poussée.
static func apply_visuals(root: Node3D, arms: Array, legs: Array, tools: Dictionary) -> void:
	if not is_instance_valid(root):
		return
	var metal_tiers := [0.0, 0.0, 0.0, 0.55, 0.7]
	var mains := tier_of(tools, "mains")
	for arm in arms:
		_clear(arm, "ForgeGauntlet")
		if mains > 0 and is_instance_valid(arm):
			var gauntlet := MeshInstance3D.new()
			gauntlet.name = "ForgeGauntlet"
			var mesh := CylinderMesh.new()
			# V15.24 : le bras part de l'épaule vers l'avant (-Z) ; brassard sur le biceps.
			mesh.top_radius = 0.066
			mesh.bottom_radius = 0.07 + 0.005 * mains
			mesh.height = 0.12 + 0.025 * mains
			gauntlet.mesh = mesh
			gauntlet.position = Vector3(0.0, 0.0, -0.2)
			gauntlet.rotation_degrees.x = 90.0
			gauntlet.material_override = _mat(SLOTS.mains.colors[mains], metal_tiers[mains])
			arm.add_child(gauntlet)
	var pieds := tier_of(tools, "pieds")
	for leg in legs:
		_clear(leg, "ForgeGreave")
		if is_instance_valid(leg):
			_clear(leg.get_node_or_null("Knee"), "ForgeGreave")
		if pieds > 0 and is_instance_valid(leg):
			var greave := MeshInstance3D.new()
			greave.name = "ForgeGreave"
			var mesh := CylinderMesh.new()
			mesh.top_radius = 0.075
			mesh.bottom_radius = 0.06
			mesh.height = 0.1 + 0.05 * pieds
			greave.mesh = mesh
			greave.position = Vector3(0.0, -0.2, 0.0)
			greave.material_override = _mat(SLOTS.pieds.colors[pieds], metal_tiers[pieds])
			# Jambière sur le tibia (sous le genou) quand le modèle en a un.
			var knee: Node = leg.get_node_or_null("Knee")
			if knee:
				knee.add_child(greave)
			else:
				leg.add_child(greave)
	# Levier et harnais suivent le buste (pivot BodyCompensation) quand il existe.
	var torso: Node3D = root.find_child("BodyCompensation", true, false) as Node3D
	var on_torso := torso != null
	if torso == null:
		torso = root
	_clear(root, "ForgeLever")
	_clear(torso, "ForgeLever")
	var levier := tier_of(tools, "levier")
	if levier > 0:
		var lever := MeshInstance3D.new()
		lever.name = "ForgeLever"
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.03 + 0.006 * levier
		mesh.bottom_radius = 0.04 + 0.006 * levier
		mesh.height = 1.3 + 0.15 * levier
		lever.mesh = mesh
		# Porté en travers du dos.
		lever.position = Vector3(0.0, 0.36, 0.17) if on_torso else Vector3(0.0, 1.35, 0.32)
		lever.rotation_degrees = Vector3(0.0, 0.0, 58.0)
		var lever_mat := _mat(SLOTS.levier.colors[levier], metal_tiers[levier])
		if levier == MAX_TIER:
			lever_mat.emission_enabled = true
			lever_mat.emission = Color("ff9a3c")
			lever_mat.emission_energy_multiplier = 0.8
		lever.material_override = lever_mat
		torso.add_child(lever)
	_clear(root, "ForgeHarness")
	_clear(torso, "ForgeHarness")
	var harnais := tier_of(tools, "harnais")
	if harnais > 0:
		var harness := Node3D.new()
		harness.name = "ForgeHarness"
		var strap_mat := _mat(SLOTS.harnais.colors[harnais], metal_tiers[harnais])
		for side in [-1.0, 1.0]:
			var strap := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			mesh.size = Vector3(0.045 + 0.01 * harnais, 0.6, 0.3) if on_torso else Vector3(0.09 + 0.015 * harnais, 0.95, 0.7)
			strap.mesh = mesh
			strap.position = Vector3(side * 0.12, 0.32, 0.0) if on_torso else Vector3(side * 0.2, 1.3, -0.05)
			strap.rotation_degrees = Vector3(0.0, 0.0, side * 14.0)
			strap.material_override = strap_mat
			harness.add_child(strap)
		torso.add_child(harness)

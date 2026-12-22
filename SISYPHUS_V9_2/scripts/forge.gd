extends RefCounted

# V15.7 — La Forge : outils de Sisyphe.
# Quatre emplacements forgés palier par palier (éclats + Foi) et une amulette.
# Un outil change le geste (endurance, recul, Sursaut, calage) et se voit sur Sisyphe.
# Données et règles pures ; main.gd lit les multiplicateurs et appelle apply_visuals.

const RuinsKit = preload("res://scripts/ruins_kit.gd")
const SisyphusRig = preload("res://scripts/sisyphus_rig.gd")
const MAX_TIER := 4

# V15.43 — Plus de « +% » : à chaque palier, on forge l'une de deux variantes, et la
# variante change un geste. Le palier mesure la force de l'effet ; la variante
# choisie au dernier palier forgé vaut pour tout l'outil (clé de sauvegarde
# « tool_variants », optionnelle). Un outil d'avant V15.43 garde son palier et
# reçoit la variante la plus proche de son ancien effet (DEFAULT_VARIANT).
const SLOTS := {
	"mains": {
		"title":"MAINS", "icon":"✋",
		"tiers":["Mains nues", "Bandelettes de lin", "Gants de cuir", "Gantelets de bronze", "Poings d’airain"],
		"variants":{
			"a":{"name":"Gantelets de bronze", "effect":"Un pas d'épaule donné juste avant un éboulis le brise (0,35 s, +0,1 s par palier)"},
			"b":{"name":"Gants lestés", "effect":"La série monte un cran plus haut par palier (×11 … ×14)"},
		},
		"requires":{}, "lock":"",
		"colors":["c99a72", "e6dcc4", "7a5236", "b98a46", "6f5a2c"],
	},
	"pieds": {
		"title":"PIEDS", "icon":"▟",
		"tiers":["Pieds nus", "Sandales cloutées", "Bottes lacées", "Grèves de bronze", "Talons de Talos"],
		"variants":{
			"a":{"name":"Grèves d’appui", "effect":"Après chaque coup, le rocher ne recule pas pendant 0,4 s par palier"},
			"b":{"name":"Sandales ailées", "effect":"À la redescente, Sisyphe ramasse les éclats de 0,3 m plus loin par palier"},
		},
		"requires":{}, "lock":"",
		"colors":["493629", "5d4330", "6b4a2e", "b0874a", "8f6b3a"],
	},
	"levier": {
		"title":"LEVIER", "icon":"╱",
		"tiers":["Aucun levier", "Bâton d’olivier", "Levier de chêne", "Levier cerclé de fer", "Pieu de Prométhée"],
		"variants":{
			"a":{"name":"Pieu de Prométhée", "effect":"La poussée héroïque dure 1 s de plus, frappe plus fort et revient plus vite, à chaque palier"},
			"b":{"name":"Levier de chêne", "effect":"La poussée héroïque part plus tôt : dès ×9 (paliers 1-2), dès ×8 (paliers 3-4)"},
		},
		"requires":{"machinerie":1}, "lock":"Treuil et contrepoids rang 1",
		"colors":["000000", "8a7a4a", "6e4a2a", "5c5c5c", "d98c3a"],
	},
	"harnais": {
		"title":"HARNAIS", "icon":"⌇",
		"tiers":["Aucun harnais", "Corde de chanvre", "Harnais de cuir", "Joug de bronze", "Chaînes brisées"],
		"variants":{
			"a":{"name":"Joug d’épaule", "effect":"Entre deux pas, tenir Z appuie plus fort (+25 % de la poussée tenue par palier)"},
			"b":{"name":"Corde de halage", "effect":"+0,25 force automatique par palier : le rocher monte sans toi"},
		},
		"requires":{"atelier":1}, "lock":"Atelier des Fidèles rang 1",
		"colors":["000000", "b39b6a", "6a4630", "a87e42", "4a4a50"],
	},
}
const DEFAULT_VARIANT := {"mains":"b", "pieds":"a", "levier":"a", "harnais":"b"}
const HARNESS_PASSIVE := 0.25

# Coût du palier t (1..4) : [éclats, Foi].
const TIER_COSTS := [[0, 0.0], [4, 80.0], [15, 600.0], [45, 4000.0], [120, 25000.0]]

const AMULETS := {
	"olivier": {"name":"Rameau d’olivier", "detail":"+25 % de Foi", "cost":[10, 1500.0]},
	"obole": {"name":"Obole de Charon", "detail":"+10 % de Foi pour chaque mètre regagné sous ton record", "cost":[25, 3000.0]},
	"icare": {"name":"Plume d’Icare", "detail":"L’élan monte 25 % plus vite", "cost":[20, 2500.0]},
}
const AMULET_REQUIREMENT := {"priere":3}

static func empty_variants() -> Dictionary:
	return DEFAULT_VARIANT.duplicate()

static func variant_of(variants: Dictionary, slot: String) -> String:
	var v := str(variants.get(slot, DEFAULT_VARIANT.get(slot, "a")))
	return v if v == "a" or v == "b" else str(DEFAULT_VARIANT.get(slot, "a"))

static func variant_name(slot: String, variant: String) -> String:
	return str(SLOTS[slot].variants[variant].name)

# Palier effectif d'une variante : le palier de l'outil si c'est sa variante, sinon 0.
static func tier_as(tools: Dictionary, variants: Dictionary, slot: String, variant: String) -> int:
	return tier_of(tools, slot) if variant_of(variants, slot) == variant else 0

static func empty_tools() -> Dictionary:
	var tools := {}
	for key in SLOTS.keys():
		tools[key] = 0
	return tools

static func tier_of(tools: Dictionary, slot: String) -> int:
	return clampi(int(tools.get(slot, 0)), 0, MAX_TIER)

# V15.72 — la Forge s'ouvre au premier sommet.
const FORGE_SUMMIT := 1

static func lock_reason(levels: Dictionary, slot: String) -> String:
	if int(load("res://scripts/progression.gd").summits_reached) < FORGE_SUMMIT:
		return "Prérequis : Sommet n°%d" % FORGE_SUMMIT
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

# Mains — Gantelets : délai (s) après un coup parfait pendant lequel un éboulis est brisé.
static func smash_window(tools: Dictionary, variants: Dictionary) -> float:
	var t := tier_as(tools, variants, "mains", "a")
	return 0.0 if t <= 0 else 0.25 + 0.1 * t

# Mains — Gants lestés : crans de série en plus.
static func streak_cap_bonus(tools: Dictionary, variants: Dictionary) -> int:
	return tier_as(tools, variants, "mains", "b")

# Pieds — Grèves : durée (s) sans recul après un coup.
static func no_rollback_seconds(tools: Dictionary, variants: Dictionary) -> float:
	return 0.4 * tier_as(tools, variants, "pieds", "a")

# Pieds — Sandales ailées : rayon de ramassage en plus à la redescente.
static func pick_radius_bonus(tools: Dictionary, variants: Dictionary) -> float:
	return 0.3 * tier_as(tools, variants, "pieds", "b")

# Levier — Pieu : secondes de poussée héroïque en plus.
static func heroic_extra_seconds(tools: Dictionary, variants: Dictionary) -> float:
	return 1.0 * tier_as(tools, variants, "levier", "a")

# Levier — Pieu : force de la poussée héroïque en plus (multiplicateur 1,8 + bonus) et recharge.
static func heroic_force_bonus(tools: Dictionary, variants: Dictionary) -> float:
	return 0.25 * tier_as(tools, variants, "levier", "a")

static func heroic_cooldown_multiplier(tools: Dictionary, variants: Dictionary) -> float:
	return 1.0 - 0.08 * tier_as(tools, variants, "levier", "a")

# Levier — Levier de chêne : série qui déclenche la poussée héroïque.
static func heroic_streak(tools: Dictionary, variants: Dictionary, base: int) -> int:
	var t := tier_as(tools, variants, "levier", "b")
	return base - int(ceil(float(t) / 2.0))

# Harnais — Joug : part de la poussée tenue (maintenir sans frapper) en plus.
static func hold_bonus(tools: Dictionary, variants: Dictionary) -> float:
	return 0.25 * tier_as(tools, variants, "harnais", "a")

# Harnais — Corde de halage : force automatique comprise dans passive_power.
static func harness_passive(tools: Dictionary, variants: Dictionary) -> float:
	return HARNESS_PASSIVE * tier_as(tools, variants, "harnais", "b")

static func faith_multiplier(amulet: String) -> float:
	return 1.25 if amulet == "olivier" else 1.0

static func faith_kept_bonus(amulet: String) -> float:
	return 0.10 if amulet == "obole" else 0.0

static func momentum_gain_multiplier(amulet: String) -> float:
	return 1.25 if amulet == "icare" else 1.0

# --- Visuels ------------------------------------------------------------

# Levier porté en travers du dos (pivot BodyCompensation quand il existe) :
# V15.95 : bâton tourné aux bouts adoucis (RuinsKit.drum) au lieu d'un cylindre.
static func _lever(root: Node3D, tools: Dictionary, metal_tiers: Array, skeleton: Skeleton3D = null) -> void:
	var torso: Node3D = root.find_child("BodyCompensation", true, false) as Node3D
	var on_torso := torso != null
	if torso == null:
		torso = root
	_clear(root, "ForgeLever")
	_clear(torso, "ForgeLever")
	if skeleton != null:
		_clear(skeleton, "ForgeLeverMount")
	var levier := tier_of(tools, "levier")
	if levier <= 0:
		return
	var lever := MeshInstance3D.new()
	lever.name = "ForgeLever"
	var spine := skeleton.find_bone("spine_03") if skeleton != null else -1
	if spine >= 0:
		# Corps du kit : en bandoulière dans le dos, de l'épaule droite à la hanche
		# gauche, porté par l'os du haut du dos (suit la poussée).
		lever.mesh = RuinsKit.drum(0.85 + 0.08 * levier, 0.024 + 0.004 * levier, 0.019 + 0.004 * levier, false)
		var mount := BoneAttachment3D.new()
		mount.name = "ForgeLeverMount"
		mount.bone_name = "spine_03"
		skeleton.add_child(mount)
		var rest := skeleton.get_bone_global_rest(spine)
		# Espace du squelette (face +Z) : derrière le dos, penché de 50°.
		var wanted := Transform3D(Basis(Vector3.BACK, deg_to_rad(-50.0)), rest.origin + Vector3(0.0, -0.08, -0.17))
		lever.transform = rest.affine_inverse() * wanted
		mount.add_child(lever)
	else:
		lever.mesh = RuinsKit.drum(1.3 + 0.15 * levier, 0.04 + 0.006 * levier, 0.03 + 0.006 * levier, false)
		lever.position = Vector3(0.0, 0.36, 0.17) if on_torso else Vector3(0.0, 1.35, 0.32)
		lever.rotation_degrees = Vector3(0.0, 0.0, 58.0)
	var lever_mat := _mat(SLOTS.levier.colors[levier], metal_tiers[levier])
	if levier == MAX_TIER:
		lever_mat.emission_enabled = true
		lever_mat.emission = Color("ff9a3c")
		lever_mat.emission_energy_multiplier = 0.8
	lever.material_override = lever_mat
	if lever.get_parent() == null:
		torso.add_child(lever)


## V15.95 : coques moulées sur le corps, par pièce et par palier (géométrie en cache).
static var _shells := {}

static func _moulded_pieces(skeleton: Skeleton3D, body: MeshInstance3D, tools: Dictionary, metal_tiers: Array) -> void:
	for piece in ["ForgeGauntlet", "ForgeGreave", "ForgeHarness"]:
		_clear(skeleton, piece)
	var marks := {}
	for bone in ["pelvis", "neck_01", "lowerarm_l", "hand_l", "calf_l", "foot_l"]:
		var i := skeleton.find_bone(bone)
		marks[bone] = skeleton.get_bone_global_rest(i).origin if i >= 0 else Vector3.ZERO
	var all := []
	for specs in [["mains", "ForgeGauntlet", 0.013], ["pieds", "ForgeGreave", 0.013], ["harnais", "ForgeHarness", 0.02]]:
		var slot: String = specs[0]
		var tier := tier_of(tools, slot)
		if tier <= 0:
			continue
		var key := "%s:%d:%d" % [slot, tier, body.mesh.get_instance_id()]
		if not _shells.has(key):
			if all.is_empty():
				for surface in body.mesh.get_surface_count():
					all.append(body.mesh.surface_get_arrays(surface))
			var keep := _piece_region(slot, tier, marks)
			_shells[key] = SisyphusRig.SisyphusDress._shell(all, float(specs[2]), keep,
				func(_v: Vector3, _n: Vector3) -> Color: return Color.WHITE)
		var mesh: ArrayMesh = _shells[key]
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		var node := MeshInstance3D.new()
		node.name = specs[1]
		node.mesh = mesh
		var material := _mat(SLOTS[slot].colors[tier], metal_tiers[tier])
		if slot == "harnais":
			# Sangles de cuir sombre : à la teinte du palier, elles se perdaient sur la peau.
			material.albedo_color = material.albedo_color.darkened(0.45)
		material.cull_mode = BaseMaterial3D.CULL_DISABLED
		node.material_override = material
		skeleton.add_child(node)
		node.skin = body.skin
		node.skeleton = NodePath("..")


## Zone du corps (pose en T) couverte par une pièce ; elle grandit avec le palier.
static func _piece_region(slot: String, tier: int, marks: Dictionary) -> Callable:
	var elbow: Vector3 = marks.lowerarm_l
	var wrist: Vector3 = marks.hand_l
	var knee: Vector3 = marks.calf_l
	var ankle: Vector3 = marks.foot_l
	var waist: float = marks.pelvis.y + 0.06
	var neck: float = marks.neck_01.y - 0.05
	match slot:
		"mains":
			# Avant-bras, du poignet vers le coude : plus long à chaque palier.
			var x_w := absf(wrist.x)
			var x_e := absf(elbow.x)
			var start := x_w - (x_w - x_e) * (0.4 + 0.12 * float(tier))
			return func(v: Vector3, _n: Vector3) -> bool: return absf(v.x) > start and absf(v.x) < x_w - 0.005 and v.y > elbow.y - 0.2
		"pieds":
			# Tibia, de la cheville vers le genou.
			var bottom := ankle.y + 0.05
			var top := minf(knee.y - 0.02, bottom + 0.16 + 0.05 * float(tier))
			return func(v: Vector3, _n: Vector3) -> bool: return v.y > bottom and v.y < top and absf(v.x) < 0.3
		_:
			# Harnais : deux sangles croisées sur la poitrine et le dos.
			var centre := (waist + neck) * 0.5
			var width := 0.032 + 0.007 * float(tier)
			return func(v: Vector3, _n: Vector3) -> bool:
				if v.y < waist + 0.04 or v.y > neck or absf(v.x) > 0.24:
					return false
				return minf(absf(v.y - (centre + 1.3 * v.x)), absf(v.y - (centre - 1.3 * v.x))) < width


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
# V15.95 : sur le corps du kit (V15.74), gantelets, jambières et harnais sont moulés
# sur le corps (coques skinnées, comme l'exomis) au lieu de cylindres et de boîtes
# posés sur les pivots ; le levier est un bâton tourné (RuinsKit.drum).
static func apply_visuals(root: Node3D, arms: Array, legs: Array, tools: Dictionary) -> void:
	if not is_instance_valid(root):
		return
	var metal_tiers := [0.0, 0.0, 0.0, 0.55, 0.7]
	var skeletons := root.find_children("*", "Skeleton3D", true, false)
	var skeleton := skeletons[0] as Skeleton3D if not skeletons.is_empty() else null
	var body := skeleton.find_child("BodyMesh", false, false) as MeshInstance3D if skeleton != null else null
	if body != null:
		for arm in arms:
			_clear(arm, "ForgeGauntlet")
		for leg in legs:
			_clear(leg, "ForgeGreave")
			if is_instance_valid(leg):
				_clear(leg.get_node_or_null("Knee"), "ForgeGreave")
		_moulded_pieces(skeleton, body, tools, metal_tiers)
		_lever(root, tools, metal_tiers, skeleton)
		_clear(root, "ForgeHarness")
		var torso_node := root.find_child("BodyCompensation", true, false)
		if torso_node != null:
			_clear(torso_node, "ForgeHarness")
		return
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
	_lever(root, tools, metal_tiers)
	var torso: Node3D = root.find_child("BodyCompensation", true, false) as Node3D
	var on_torso := torso != null
	if torso == null:
		torso = root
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

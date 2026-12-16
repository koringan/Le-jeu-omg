extends RefCounted

# V15.11 — La montagne aménagée.
# Constructions posées sur la pente (cales, marches) et ouvrages au pied
# (autel des Fidèles, treuil de réserve) à horloges décalées : ils se
# remplissent en 20 min et 2 h, même hors ligne, sans pénalité d'absence.
# Données et règles pures ; main.gd place les maillages et lit les effets.

const CALE_COST := [6, 150.0]
const MARCHE_COST := [12, 400.0]
const MAX_CALES := 12
const MAX_MARCHES := 8
# Une marche adoucit la pente sur MARCHE_HALF_SPAN mètres de part et d'autre.
const MARCHE_HALF_SPAN := 18.0
const MARCHE_RESISTANCE_FACTOR := 0.35
# Une cale arrête le recul quand le rocher redescend jusqu'à elle.
const CALE_MARGIN := 0.6

const ALTAR_CYCLE_SECONDS := 1200.0
const ALTAR_COST := [20, 800.0]
const RESERVE_CYCLE_SECONDS := 7200.0
const RESERVE_COST := [30, 2500.0]

static func empty_state() -> Dictionary:
	return {"cales": [], "marches": [], "altar": false, "altar_fill": 0.0, "reserve": false, "reserve_fill": 0.0}

static func sanitize(raw) -> Dictionary:
	var state := empty_state()
	if typeof(raw) != TYPE_DICTIONARY:
		return state
	for key in ["cales", "marches"]:
		var values: Array = []
		for value in raw.get(key, []):
			values.append(maxf(0.0, float(value)))
		values.sort()
		state[key] = values
	state.altar = bool(raw.get("altar", false))
	state.reserve = bool(raw.get("reserve", false))
	state.altar_fill = clampf(float(raw.get("altar_fill", 0.0)), 0.0, 1.0)
	state.reserve_fill = clampf(float(raw.get("reserve_fill", 0.0)), 0.0, 1.0)
	return state

# Plus haute cale située sous la position (ou -1 s'il n'y en a pas).
static func cale_below(state: Dictionary, position_m: float) -> float:
	var best := -1.0
	for cale in state.cales:
		if float(cale) <= position_m + CALE_MARGIN and float(cale) > best:
			best = float(cale)
	return best

# Toutes les cales posées : la plus basse est arrachée pour être replantée plus haut.
static func lowest_cale_index(state: Dictionary) -> int:
	var index := -1
	var lowest := INF
	for i in range(state.cales.size()):
		if float(state.cales[i]) < lowest:
			lowest = float(state.cales[i])
			index = i
	return index

static func has_cale_near(state: Dictionary, position_m: float) -> bool:
	for cale in state.cales:
		if absf(float(cale) - position_m) < 5.0:
			return true
	return false

static func resistance_multiplier(state: Dictionary, position_m: float, factor: float = MARCHE_RESISTANCE_FACTOR) -> float:
	for marche in state.marches:
		if absf(float(marche) - position_m) <= MARCHE_HALF_SPAN:
			return factor
	return 1.0

# Remplissage d'une horloge : fraction 0..1 ajoutée pour une durée donnée.
static func fill_step(seconds: float, cycle: float) -> float:
	return maxf(0.0, seconds) / cycle

# Foi que rend l'autel plein : 20 minutes de la Foi passive, au moins 300.
static func altar_reward(passive_faith_per_second: float) -> float:
	return maxf(300.0, passive_faith_per_second * ALTAR_CYCLE_SECONDS * 0.6)

# Éclats de la réserve du treuil, selon le niveau de treuil et le record.
static func reserve_reward(winch_level: int, record_m: float) -> int:
	return 10 + 4 * winch_level + int(record_m / 250.0)

static func cost_label(cost: Array) -> String:
	return "%d éclats · %.0f Foi" % [int(cost[0]), float(cost[1])]

# --- Visuels ------------------------------------------------------------

static func _mat(hex: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(hex)
	material.roughness = 0.9
	return material

static func build_cale() -> Node3D:
	var root := Node3D.new()
	root.name = "Cale"
	var wedge := MeshInstance3D.new()
	var mesh := PrismMesh.new()
	mesh.size = Vector3(0.8, 0.5, 2.6)
	wedge.mesh = mesh
	wedge.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	# Côté aval du rocher : la cale le bloque quand il recule.
	wedge.position = Vector3(0.15, 0.25, 1.05)
	wedge.material_override = _mat("7a5a3a")
	root.add_child(wedge)
	for side in [-1.0, 1.0]:
		var stake := MeshInstance3D.new()
		var stake_mesh := CylinderMesh.new()
		stake_mesh.top_radius = 0.05
		stake_mesh.bottom_radius = 0.06
		stake_mesh.height = 0.8
		stake.mesh = stake_mesh
		stake.position = Vector3(0.15 + side * 1.4, 0.3, 1.25)
		stake.material_override = _mat("4d3826")
		root.add_child(stake)
	return root

static func build_marches() -> Node3D:
	var root := Node3D.new()
	root.name = "Marches"
	var stone := _mat("b9ab92")
	var step_count := 7
	for i in range(step_count):
		var step := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(3.6, 0.1, 0.36)
		step.mesh = mesh
		step.position = Vector3(0.15, 0.0, (float(i) - float(step_count - 1) / 2.0) * 0.42)
		step.material_override = stone
		root.add_child(step)
	return root

static func build_altar() -> Node3D:
	var root := Node3D.new()
	root.name = "AutelFideles"
	var base := MeshInstance3D.new()
	var base_mesh := BoxMesh.new()
	base_mesh.size = Vector3(1.4, 0.9, 1.0)
	base.mesh = base_mesh
	base.position = Vector3(0.0, 0.45, 0.0)
	base.material_override = _mat("d8cdb6")
	root.add_child(base)
	var flame := MeshInstance3D.new()
	flame.name = "Flame"
	var flame_mesh := SphereMesh.new()
	flame_mesh.radius = 0.22
	flame_mesh.height = 0.5
	flame.mesh = flame_mesh
	flame.position = Vector3(0.0, 1.15, 0.0)
	var flame_mat := StandardMaterial3D.new()
	flame_mat.albedo_color = Color("ffb347")
	flame_mat.emission_enabled = true
	flame_mat.emission = Color("ff8a2a")
	flame_mat.emission_energy_multiplier = 2.0
	flame.material_override = flame_mat
	root.add_child(flame)
	return root

static func build_reserve() -> Node3D:
	var root := Node3D.new()
	root.name = "ReserveTreuil"
	var frame_mat := _mat("6b4a2e")
	for side in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var post_mesh := BoxMesh.new()
		post_mesh.size = Vector3(0.18, 1.6, 0.18)
		post.mesh = post_mesh
		post.position = Vector3(side * 0.8, 0.8, 0.0)
		post.material_override = frame_mat
		root.add_child(post)
	var drum := MeshInstance3D.new()
	var drum_mesh := CylinderMesh.new()
	drum_mesh.top_radius = 0.32
	drum_mesh.bottom_radius = 0.32
	drum_mesh.height = 1.5
	drum.mesh = drum_mesh
	drum.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	drum.position = Vector3(0.0, 1.3, 0.0)
	drum.material_override = _mat("8f6b3a")
	root.add_child(drum)
	var pile := MeshInstance3D.new()
	pile.name = "Pile"
	var pile_mesh := PrismMesh.new()
	pile_mesh.size = Vector3(1.0, 0.6, 0.8)
	pile.mesh = pile_mesh
	pile.position = Vector3(0.0, 0.3, 0.9)
	pile.material_override = _mat("e8c27a")
	root.add_child(pile)
	return root

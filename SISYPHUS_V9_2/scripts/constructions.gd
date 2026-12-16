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
# V15.36 — DA « Une journée d'Hellade », lot 6 : bois et bronze. Plus aucune
# primitive : cale taillée et piquets à bagues de bronze, marches en dalles de
# calcaire, autel à degrés avec vasque et flamme, treuil à cabestan (chevalets
# en A, tambour cerclé de bronze, manivelle, corde), tas d'éclats de pierre.
# Les nœuds « Flame » et « Pile » gardent leur nom : main.gd les anime.

const RuinsKit = preload("res://scripts/ruins_kit.gd")
const TerrainSurface = preload("res://scripts/terrain_surface.gd")
const BARK_ALBEDO := preload("res://assets/textures/Bark015_1K-JPG_Color.jpg")
const BARK_NORMAL := preload("res://assets/textures/Bark015_1K-JPG_NormalGL.jpg")

static var _materials: Dictionary = {}

static func _material(role: String) -> Material:
	if _materials.has(role):
		return _materials[role]
	var m := StandardMaterial3D.new()
	match role:
		"wood":
			# Bois de chêne grisé : écorce photo étirée en fil le long des pièces.
			m.albedo_texture = BARK_ALBEDO
			m.normal_enabled = true
			m.normal_texture = BARK_NORMAL
			m.normal_scale = 0.6
			m.albedo_color = Color(0.86, 0.7, 0.52)
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(1.6, 0.35, 1.6)
			m.roughness = 0.88
		"wood_wedge":
			m.albedo_texture = BARK_ALBEDO
			m.normal_enabled = true
			m.normal_texture = BARK_NORMAL
			m.normal_scale = 0.6
			m.albedo_color = Color(0.86, 0.7, 0.52)
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(0.35, 1.6, 1.6)
			m.roughness = 0.88
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		"wood_dark":
			m.albedo_texture = BARK_ALBEDO
			m.normal_enabled = true
			m.normal_texture = BARK_NORMAL
			m.albedo_color = Color(0.58, 0.44, 0.32)
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(1.6, 0.35, 1.6)
			m.roughness = 0.92
		"bronze":
			m.albedo_color = Color("b07a3e")
			m.metallic = 0.85
			m.roughness = 0.38
		"rope":
			m.albedo_color = Color("9a8158")
			m.roughness = 1.0
		"stone":
			m.albedo_texture = TerrainSurface.ROCK_ALBEDO
			m.normal_enabled = true
			m.normal_texture = TerrainSurface.ROCK_NORMAL
			m.albedo_color = Color(1.0, 0.95, 0.86)
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_scale = Vector3(0.55, 0.55, 0.55)
			m.roughness = 0.9
		"flame":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_color = Color("ffb347")
			m.emission_enabled = true
			m.emission = Color("ff8a2a")
			m.emission_energy_multiplier = 2.4
	_materials[role] = m
	return m

static func _part(parent: Node3D, mesh: Mesh, role: String, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = _material(role)
	part.position = pos
	part.rotation_degrees = rot_deg
	parent.add_child(part)
	return part

# Pièce ronde le long de y (piquet, essieu, tambour) : tambour lisse du kit.
static func _rod(length: float, radius: float) -> Mesh:
	return RuinsKit.drum(length, radius, radius, false)

# Poutre équarrie le long de z.
static func _beam(length: float, width: float, height: float, seed: int = 0) -> Mesh:
	return RuinsKit.block(Vector3(width, height, length), 0.25, seed % 3)

# Cale : coin taillé (face verticale côté aval, rampe vers le rocher), largeur x.
static func _wedge_mesh(width: float, depth: float, height: float) -> ArrayMesh:
	var key := "wedge_%.2f_%.2f_%.2f" % [width, depth, height]
	if _materials.has(key):
		return _materials[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := width * 0.5
	var z0 := -depth * 0.5
	var z1 := depth * 0.5
	# Section dans le plan zy : (z0, 0) – (z1, 0) – (z1, height).
	var faces := [
		# Rampe (vers -z, en haut).
		[[Vector3(-hw, 0.0, z0), Vector3(hw, 0.0, z0), Vector3(hw, height, z1), Vector3(-hw, height, z1)], Vector3(0.0, depth, -height).normalized()],
		# Dos vertical (+z).
		[[Vector3(-hw, 0.0, z1), Vector3(-hw, height, z1), Vector3(hw, height, z1), Vector3(hw, 0.0, z1)], Vector3(0.0, 0.0, 1.0)],
		# Dessous.
		[[Vector3(-hw, 0.0, z0), Vector3(-hw, 0.0, z1), Vector3(hw, 0.0, z1), Vector3(hw, 0.0, z0)], Vector3(0.0, -1.0, 0.0)],
	]
	for face in faces:
		var q: Array = face[0]
		var n: Vector3 = face[1]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_normal(n)
			st.set_uv(Vector2(q[idx].x, q[idx].y + q[idx].z))
			st.add_vertex(q[idx])
	for side in [-1.0, 1.0]:
		var n := Vector3(side, 0.0, 0.0)
		var tri := [Vector3(side * hw, 0.0, z0), Vector3(side * hw, 0.0, z1), Vector3(side * hw, height, z1)]
		for v in tri:
			st.set_normal(n)
			st.set_uv(Vector2(v.z, v.y))
			st.add_vertex(v)
	var mesh := st.commit()
	_materials[key] = mesh
	return mesh

static func build_cale() -> Node3D:
	var root := Node3D.new()
	root.name = "Cale"
	# Côté aval du rocher : la cale le bloque quand il recule.
	_part(root, _wedge_mesh(2.4, 0.85, 0.52), "wood_wedge", Vector3(0.15, 0.0, 1.05))
	# Deux frettes de bronze cerclent le coin.
	for side in [-0.7, 0.7]:
		_part(root, RuinsKit.block(Vector3(0.07, 0.04, 0.9), 0.2, 0), "bronze", Vector3(0.15 + side, 0.3, 1.03), Vector3(-31.0, 0.0, 0.0))
	for side in [-1.0, 1.0]:
		var x: float = 0.15 + side * 1.4
		_part(root, _rod(0.85, 0.06), "wood_dark", Vector3(x, 0.3, 1.25))
		_part(root, _rod(0.09, 0.075), "bronze", Vector3(x, 0.7, 1.25))
	# Corde tendue d'un piquet à l'autre, en travers du dos de la cale.
	_part(root, _rod(2.8, 0.025), "rope", Vector3(0.15, 0.46, 1.27), Vector3(0.0, 0.0, 90.0))
	return root

static func build_marches() -> Node3D:
	var root := Node3D.new()
	root.name = "Marches"
	var step_count := 7
	for i in range(step_count):
		var z := (float(i) - float(step_count - 1) / 2.0) * 0.42
		_part(root, RuinsKit.block(Vector3(3.6, 0.14, 0.38), 0.45, i % 3), "stone", Vector3(0.15, 0.02, z), Vector3(0.0, (float(i % 3) - 1.0) * 0.8, 0.0))
	# Bordures de bois qui tiennent les dalles.
	for side in [-1.0, 1.0]:
		_part(root, _beam(3.0, 0.14, 0.16, 1), "wood_dark", Vector3(0.15 + side * 1.9, 0.05, 0.0))
	return root

static func build_altar() -> Node3D:
	var root := Node3D.new()
	root.name = "AutelFideles"
	_part(root, RuinsKit.block(Vector3(1.8, 0.24, 1.4), 0.5, 0), "stone", Vector3(0.0, 0.12, 0.0))
	_part(root, RuinsKit.block(Vector3(1.45, 0.22, 1.1), 0.5, 1), "stone", Vector3(0.0, 0.35, 0.0))
	_part(root, RuinsKit.block(Vector3(1.1, 0.62, 0.8), 0.4, 2), "stone", Vector3(0.0, 0.77, 0.0))
	_part(root, RuinsKit.bowl(0.42, 0.24, 0.22), "bronze", Vector3(0.0, 1.19, 0.0))
	var flame := Node3D.new()
	flame.name = "Flame"
	flame.position = Vector3(0.0, 1.24, 0.0)
	root.add_child(flame)
	# Flamme en goutte, plus haute que large.
	var rings := [[0.0, 0.18, 0.18], [0.12, 0.24, 0.24], [0.3, 0.2, 0.2], [0.5, 0.11, 0.11], [0.66, 0.03, 0.03]]
	var section := func(_a: float) -> float:
		return 1.0
	_part(flame, RuinsKit._loft(rings, 14, section, true, true), "flame", Vector3.ZERO)
	var glow := OmniLight3D.new()
	glow.light_color = Color("ff9a3c")
	glow.light_energy = 0.9
	glow.omni_range = 5.0
	glow.position = Vector3(0.0, 0.4, 0.0)
	flame.add_child(glow)
	return root

static func build_reserve() -> Node3D:
	var root := Node3D.new()
	root.name = "ReserveTreuil"
	# Deux chevalets en A sur leurs semelles.
	for side in [-1.0, 1.0]:
		var x: float = side * 0.95
		_part(root, _beam(1.6, 0.16, 0.14, 0), "wood_dark", Vector3(x, 0.07, 0.0))
		for lean in [-1.0, 1.0]:
			_part(root, _beam(1.55, 0.13, 0.13, 1), "wood", Vector3(x, 0.72, lean * 0.36), Vector3(90.0 - lean * 26.0, 0.0, 0.0))
		_part(root, _beam(0.7, 0.1, 0.1, 2), "wood", Vector3(x, 0.62, 0.0))
	# Essieu de bronze, tambour de bois cerclé, corde enroulée.
	_part(root, _rod(2.4, 0.05), "bronze", Vector3(0.0, 1.38, 0.0), Vector3(0.0, 0.0, 90.0))
	_part(root, _rod(1.4, 0.3), "wood", Vector3(0.0, 1.38, 0.0), Vector3(0.0, 0.0, 90.0))
	for band in [-0.66, 0.0, 0.66]:
		_part(root, _rod(0.06, 0.315), "bronze", Vector3(band, 1.38, 0.0), Vector3(0.0, 0.0, 90.0))
	_part(root, _rod(0.5, 0.33), "rope", Vector3(-0.3, 1.38, 0.0), Vector3(0.0, 0.0, 90.0))
	# Corde qui descend du tambour vers un anneau scellé au sol, côté pente.
	_part(root, _rod(1.45, 0.028), "rope", Vector3(-0.3, 0.62, -0.76), Vector3(45.0, 0.0, 0.0))
	_part(root, RuinsKit.block(Vector3(0.4, 0.22, 0.4), 0.6, 1), "stone", Vector3(-0.3, 0.08, -1.25))
	# Manivelle de bronze au bout de l'essieu.
	_part(root, _beam(0.5, 0.06, 0.06, 0), "bronze", Vector3(1.22, 1.38, -0.22), Vector3(0.0, 0.0, 0.0))
	_part(root, _rod(0.32, 0.035), "bronze", Vector3(1.36, 1.38, -0.46), Vector3(0.0, 0.0, 90.0))
	# Tas d'éclats de pierre (visible quand la réserve est pleine).
	var pile := Node3D.new()
	pile.name = "Pile"
	pile.position = Vector3(0.0, 0.0, 0.95)
	root.add_child(pile)
	var shards := [[Vector3(0.0, 0.14, 0.0), Vector3(0.5, 0.28, 0.42)], [Vector3(-0.32, 0.1, 0.12), Vector3(0.36, 0.2, 0.3)], [Vector3(0.3, 0.1, -0.08), Vector3(0.34, 0.22, 0.32)], [Vector3(0.06, 0.32, 0.04), Vector3(0.3, 0.2, 0.26)], [Vector3(-0.1, 0.08, 0.3), Vector3(0.28, 0.16, 0.24)]]
	for i in range(shards.size()):
		_part(pile, RuinsKit.block(shards[i][1], 0.9, i), "stone", shards[i][0], Vector3(0.0, float(i) * 37.0, float(i % 2) * 9.0))
	return root

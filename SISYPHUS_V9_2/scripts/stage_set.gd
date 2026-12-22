extends Node3D

# V15.31 — DA « Une journée d'Hellade », lot 7 : ruines mises en scène.
# L'image de référence tient à quelques pièces placées près du rocher : colonne
# brisée et tambours tombés au bord du chemin, muret de pierres sèches, gros
# blocs calcaires au premier plan, escalier vers un sanctuaire flanqué d'un
# brasero, temple en contrebas dans la vallée avec ses cyprès.
# Ces pièces occupent des emplacements fixes le long de la montagne (même
# décor à l'aller, pendant la chute et à la redescente). Un petit stock de
# chaque pièce est déplacé vers les emplacements situés près du rocher.

const Vegetation = preload("res://scripts/vegetation.gd")
const RuinsKit = preload("res://scripts/ruins_kit.gd")

# Bord visible du chemin : lu dans MountainZone.PATH_EDGE au montage.
var PATH_EDGE := 3.9

# Fenêtre d'emplacements occupés autour du rocher (unités monde).
const AHEAD := 170.0
const BEHIND := 24.0

# spacing : écart entre deux emplacements ; pool : pièces en stock (au moins
# le nombre d'emplacements que la fenêtre peut contenir).
const KINDS := {
	"edge_left": {"spacing": 19.0, "phase": 7.0, "pool": 12},
	"edge_right": {"spacing": 15.0, "phase": 2.0, "pool": 14},
	"stair_shrine": {"spacing": 74.0, "phase": 41.0, "pool": 4},
	"valley_temple": {"spacing": 112.0, "phase": 52.0, "pool": 3},
	# V16.24 (cadrage) : grands rochers au premier plan, comme les masses de calcaire
	# qui encadrent le bas de l'image de référence. Côté montagne, sur le talus qui
	# monte (x ≈ 7-9 m) ; côté vallée, sur la lèvre du talus.
	# Le rocher avance lentement (1 unité monde ≈ 12,6 m affichés) : pour qu'un groupe
	# encadre souvent le bas de l'image, ils sont rapprochés, mais ne sont posés que
	# jusqu'à 90 unités devant (« ahead »), au-delà la brume les noie.
	"foreground_right": {"spacing": 17.0, "phase": 1.0, "pool": 8, "ahead": 90.0},
	"foreground_left": {"spacing": 29.0, "phase": 9.0, "pool": 5, "ahead": 90.0},
}

var zone: Node3D
var pools: Dictionary = {}

func setup(owner_zone: Node3D) -> void:
	zone = owner_zone
	name = "StagedRuins"
	PATH_EDGE = float(owner_zone.get_script().get_script_constant_map().get("PATH_EDGE", PATH_EDGE))

func rebuild() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	pools.clear()
	for kind in KINDS.keys():
		var spec: Dictionary = KINDS[kind]
		var nodes: Array[Node3D] = []
		for i in range(int(spec.pool)):
			var piece := Node3D.new()
			piece.name = "%s_%02d" % [kind, i]
			piece.visible = false
			add_child(piece)
			match kind:
				"edge_left": _build_edge_left(piece, i)
				"edge_right": _build_edge_right(piece, i)
				"stair_shrine": _build_stair_shrine(piece, i)
				"valley_temple": _build_valley_temple(piece, i)
				"foreground_right": _build_foreground_right(piece, i)
				"foreground_left": _build_foreground_left(piece, i)
			# Pièces posées par d'autres aides (braseros, lampes) : même tri par taille ;
			# les flammes restent visibles de loin.
			for node in piece.find_children("*", "MeshInstance3D", true, false):
				if node.name != "FlameCard" and (node as MeshInstance3D).visibility_range_end == 0.0:
					_cull_by_size(node)
			nodes.append(piece)
		pools[kind] = {"nodes": nodes, "slots": []}
		for i in range(nodes.size()):
			(pools[kind].slots as Array).append(-1)

# Appelé à chaque image avec la position z du rocher.
func update(player_z: float) -> void:
	for kind in pools.keys():
		var spec: Dictionary = KINDS[kind]
		var spacing := float(spec.spacing)
		var phase := float(spec.phase)
		var pool: Dictionary = pools[kind]
		var nodes: Array = pool.nodes
		var slots: Array = pool.slots
		var k_min := maxi(0, int(ceil((-(player_z + BEHIND) - phase) / spacing)))
		var k_max := int(floor((-(player_z - float(spec.get("ahead", AHEAD))) - phase) / spacing))
		var used := {}
		for k in range(k_min, k_max + 1):
			var index := k % nodes.size()
			used[index] = true
			if int(slots[index]) == k:
				continue
			slots[index] = k
			_place(kind, nodes[index], k, spacing, phase)
		for index in range(nodes.size()):
			if not used.has(index) and (nodes[index] as Node3D).visible:
				(nodes[index] as Node3D).visible = false
				slots[index] = -1

func _hash(k: int, salt: float) -> float:
	var h := sin(float(k) * 12.9898 + salt * 78.233) * 43758.5453
	return h - floorf(h)

func _place(kind: String, piece: Node3D, k: int, spacing: float, phase: float) -> void:
	var z := -(phase + float(k) * spacing) + (_hash(k, 1.0) - 0.5) * spacing * 0.3
	var x := 0.0
	match kind:
		"edge_left": x = -PATH_EDGE - 0.6 - _hash(k, 2.0) * 0.5
		"edge_right": x = PATH_EDGE + 0.6 + _hash(k, 2.0) * 0.6
		"stair_shrine": x = PATH_EDGE + 0.35
		# V15.98 : sur la terrasse sous le chemin (mountain_zone, SHELF_DEPTH).
		"valley_temple": x = -25.0 - _hash(k, 2.0) * 4.0
		"foreground_right": x = PATH_EDGE + 3.4 + _hash(k, 2.0) * 1.6
		"foreground_left": x = -PATH_EDGE - 2.0 - _hash(k, 2.0) * 0.8
	piece.position = Vector3(x, zone._terrain_height_at(x, z), z)
	# L'escalier monte en biais vers l'avant : on voit ses marches depuis la caméra.
	if kind == "stair_shrine":
		piece.rotation.y = 0.72
	# V16.26 : rien ne se pose sur une statue de gardien (l'emplacement reste vide).
	if kind != "valley_temple" and zone.guardian_gap(signf(x), z) < (6.5 if kind.begins_with("edge") else 9.5):
		piece.visible = false
		return
	piece.visible = true
	_settle(piece)
	if kind == "stair_shrine":
		_fit_stairs(piece)
	elif kind == "valley_temple":
		_fit_temple(piece)

# Pose chaque élément marqué "ground" sur le terrain à sa propre position.
func _settle(piece: Node3D) -> void:
	for child in piece.get_children():
		if child is Node3D and child.has_meta("ground"):
			var node := child as Node3D
			var p := piece.transform * Vector3(node.position.x, 0.0, node.position.z)
			node.position.y = zone._terrain_height_at(p.x, p.z) - piece.position.y + float(node.get_meta("ground"))

# --- Pièces -----------------------------------------------------------------

# V16.01 : pierre taillée claire (colonnes, tambours, marches, murets), comme le
# calcaire presque blanc de l'image de référence ; la pierre « ridge_light » des
# falaises, plus sombre, donnait des colonnes brun-gris, noires à contre-jour.
const WORKED_STONE := [
	[Color("e9dcc6"), Color("c8b9a2")],
	[Color("d9cdb8"), Color("b8ab96")],
	[Color("c4bab0"), Color("a39a91")],
	[Color("eeebe4"), Color("cfcac1")],
]
static var _worked := {}

func _worked_stone(shadow: bool) -> StandardMaterial3D:
	var zone_index := clampi(int(zone.current_zone), 0, WORKED_STONE.size() - 1)
	var key := "%d:%s" % [zone_index, shadow]
	if not _worked.has(key):
		var material := StandardMaterial3D.new()
		material.albedo_texture = zone.TerrainSurface.ROCK_ALBEDO
		material.normal_enabled = true
		material.normal_texture = zone.TerrainSurface.ROCK_NORMAL
		material.albedo_color = WORKED_STONE[zone_index][1 if shadow else 0]
		material.uv1_triplanar = true
		material.uv1_world_triplanar = true
		material.uv1_scale = Vector3(0.55, 0.55, 0.55)
		material.roughness = 0.85
		_worked[key] = material
	return _worked[key]

## Remplace la pierre des falaises (mountain_zone) par la pierre taillée claire.
func _rework(root: Node) -> void:
	var light: Material = zone._shared_material("ridge_light")
	var shadow: Material = zone._shared_material("stone")
	for node in root.find_children("*", "GeometryInstance3D", true, false):
		var g := node as GeometryInstance3D
		if g.material_override == light:
			g.material_override = _stone()
		elif g.material_override == shadow:
			g.material_override = _stone_shadow()

func _stone() -> Material:
	return _worked_stone(false)

func _stone_shadow() -> Material:
	return _worked_stone(true)

func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, rot: Vector3, material: Material, ground: float = 0.0, settle: bool = true) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	instance.rotation = rot
	instance.material_override = material
	if settle:
		instance.set_meta("ground", ground)
	parent.add_child(instance)
	_cull_by_size(instance)
	return instance

# V15.67 (perf des zones hautes) : mesuré au sommet de 2 600 m pendant la chute,
# les ruines du décor coûtaient 500 appels de dessin sur 890 (ombres comprises).
# Les petites pièces (tambours, blocs, pierres) ne se dessinent plus au loin et ne
# portent plus d'ombre ; les grandes (colonnes, temples, arbres) restent.
const SMALL_PIECE := 1.3
const MEDIUM_PIECE := 3.2

static func _cull_by_size(instance: GeometryInstance3D) -> void:
	var mesh_size := 0.0
	if instance is MeshInstance3D and (instance as MeshInstance3D).mesh != null:
		var extent := (instance as MeshInstance3D).mesh.get_aabb().size * instance.scale.abs()
		mesh_size = maxf(extent.x, maxf(extent.y, extent.z))
	instance.visibility_range_end_margin = 8.0
	if mesh_size < SMALL_PIECE:
		instance.visibility_range_end = 70.0
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif mesh_size < MEDIUM_PIECE:
		instance.visibility_range_end = 120.0

func _rock(parent: Node3D, model: String, pos: Vector3, scale: float, yaw: float, sink: float = 0.18) -> void:
	var instance := _mesh(parent, zone._scanned_rock_mesh(model), pos, Vector3(0.0, yaw, 0.0), zone._scanned_rock_material(model), -sink * scale)
	instance.scale = Vector3(scale, scale * 0.85, scale)
	_cull_by_size(instance)

func _shrub(parent: Node3D, pos: Vector3, scale: float = 1.0) -> void:
	var key := "stage_shrub"
	if not zone.shared_materials.has(key):
		var mesh := Vegetation.build_shrub(907 + zone.current_zone)
		mesh.surface_set_material(0, Vegetation.shrub_material(zone.current_zone))
		zone.shared_materials[key] = mesh
	var shrub := MeshInstance3D.new()
	shrub.mesh = zone.shared_materials[key]
	shrub.position = pos
	shrub.rotation.y = pos.z * 2.3
	shrub.scale = Vector3.ONE * scale
	shrub.set_meta("ground", -0.05)
	shrub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shrub.visibility_range_end = 90.0
	shrub.visibility_range_end_margin = 8.0
	parent.add_child(shrub)

func _tree(parent: Node3D, pos: Vector3, scale: float, cypress: bool) -> void:
	var key := "stage_cypress" if cypress else "stage_olive"
	if not zone.shared_materials.has(key):
		# Les cyprès gardent leur vert sombre dans tous les biomes.
		var tree_zone: int = 1 if cypress else int(zone.current_zone)
		var mesh := Vegetation.build_tree(tree_zone, (5501 if cypress else 3307) + zone.current_zone * 31)
		mesh.surface_set_material(0, Vegetation.bark_material(tree_zone))
		if mesh.get_surface_count() > 1:
			mesh.surface_set_material(1, Vegetation.leaf_material(tree_zone))
		zone.shared_materials[key] = mesh
	var tree := MeshInstance3D.new()
	tree.mesh = zone.shared_materials[key]
	tree.position = pos
	tree.rotation.y = pos.x * 1.3 + pos.z
	tree.scale = Vector3.ONE * scale
	tree.set_meta("ground", -0.1)
	parent.add_child(tree)

# Colonne brisée debout sur sa base, avec ses tambours tombés autour.
func _column_ruin(parent: Node3D, pos: Vector3, height: float, seed: int) -> void:
	var base := _mesh(parent, RuinsKit.block(Vector3(1.05, 0.5, 1.05), 0.6, seed % 3), pos + Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.2 * float(seed % 3), 0.0), _stone_shadow(), 0.12)
	base.set_meta("ground", 0.12)
	var shaft := _mesh(parent, RuinsKit.column(height, 0.38, 0.33, 0.9, seed), pos, Vector3(0.0, float(seed) * 0.7, 0.03), _stone(), 0.37 + height * 0.5)
	shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func _fallen_drum(parent: Node3D, pos: Vector3, yaw: float, length: float = 0.62) -> void:
	_mesh(parent, RuinsKit.drum(length, 0.36, 0.35, true), pos, Vector3(0.0, yaw, PI * 0.5), _stone(), 0.3)

func _fallen_column(parent: Node3D, pos: Vector3, yaw: float, length: float, seed: int) -> void:
	_mesh(parent, RuinsKit.column(length, 0.34, 0.31, 0.6, seed), pos, Vector3(0.05, yaw, PI * 0.5), _stone(), 0.27)

func _block(parent: Node3D, size: Vector3, pos: Vector3, yaw: float, seed: int, ground: float = -1.0) -> MeshInstance3D:
	return _mesh(parent, RuinsKit.block(size, 0.7, seed % 3), pos, Vector3(0.0, yaw, 0.0), _stone(), size.y * 0.5 - 0.06 if ground < 0.0 else ground)

# Bord gauche du chemin, côté vallée : colonnes, muret, blocs calcaires.
func _build_edge_left(piece: Node3D, variant: int) -> void:
	match variant % 4:
		0:
			_column_ruin(piece, Vector3(-0.9, 0.0, 0.0), 2.3 + float(variant % 3) * 0.35, variant)
			_fallen_drum(piece, Vector3(0.05, 0.0, 1.5), 0.4)
			_fallen_drum(piece, Vector3(-1.6, 0.0, -1.2), -0.7, 0.55)
			_fallen_column(piece, Vector3(-2.4, 0.0, 1.6), 0.25, 1.9, variant)
			_block(piece, Vector3(0.9, 0.45, 0.6), Vector3(-0.2, 0.0, -2.2), 0.5, variant)
			_shrub(piece, Vector3(-1.9, 0.0, 0.1), 0.9)
		1:
			# Muret de pierres sèches, deux assises, quelques pierres manquantes.
			for i in range(7):
				var z := -3.6 + float(i) * 1.18
				if (i + variant) % 5 == 4:
					continue
				_block(piece, Vector3(0.62, 0.5, 1.1), Vector3(-0.15, 0.0, z), 0.05 * float(i % 3 - 1), i + variant)
				if i % 3 != 2:
					_block(piece, Vector3(0.55, 0.38, 0.95), Vector3(-0.15, 0.0, z + 0.35), -0.06, i + 1, 0.62)
			_fallen_drum(piece, Vector3(-1.3, 0.0, 0.8), 1.2)
			_shrub(piece, Vector3(-1.6, 0.0, -2.0), 1.1)
		2:
			_rock(piece, "namaqualand_boulder_04", Vector3(-1.7, 0.0, 0.0), 1.25, 0.6 + float(variant))
			_rock(piece, "namaqualand_boulder_02", Vector3(-2.6, 0.0, 2.2), 1.5, 2.1)
			_rock(piece, "namaqualand_boulder_02", Vector3(-0.6, 0.0, -2.1), 0.7, 4.0)
			_shrub(piece, Vector3(-0.5, 0.0, 1.3), 1.0)
		3:
			_mesh(piece, RuinsKit.stele(0.85, 1.7, 0.26), Vector3(-0.8, 0.0, 0.3), Vector3(0.08, 1.4, -0.06), _stone(), 0.75)
			_block(piece, Vector3(1.2, 0.55, 0.8), Vector3(-0.3, 0.0, -1.4), 0.3, variant)
			_block(piece, Vector3(0.7, 0.4, 0.7), Vector3(-1.8, 0.0, 1.6), 1.1, variant + 1)
			_fallen_column(piece, Vector3(-2.2, 0.0, -0.8), -0.15, 2.4, variant + 3)
			_shrub(piece, Vector3(0.1, 0.0, 1.9), 0.8)

# Bord droit, côté montagne : gros blocs calcaires au premier plan, olivier,
# affleurement, brasero.
func _build_edge_right(piece: Node3D, variant: int) -> void:
	match variant % 5:
		0:
			_rock(piece, "namaqualand_boulder_04", Vector3(1.4, 0.0, 0.0), 1.9, 0.4 + float(variant))
			_rock(piece, "namaqualand_boulder_02", Vector3(2.8, 0.0, 2.6), 2.3, 1.7)
			_rock(piece, "namaqualand_boulder_02", Vector3(0.8, 0.0, -2.4), 1.0, 3.1)
			_shrub(piece, Vector3(0.6, 0.0, 1.7), 1.2)
		1:
			_tree(piece, Vector3(4.6, 0.0, 0.0), 1.15, false)
			_rock(piece, "namaqualand_boulder_02", Vector3(1.0, 0.0, 1.6), 1.1, 0.9)
			_shrub(piece, Vector3(0.7, 0.0, -1.2), 1.0)
		2:
			_rock(piece, "rock_face_02", Vector3(3.4, 0.0, 0.0), 1.7, -PI * 0.5 + 0.3, 0.3)
			_rock(piece, "namaqualand_boulder_04", Vector3(1.1, 0.0, -1.8), 1.3, 2.0)
			_shrub(piece, Vector3(0.9, 0.0, 1.4), 1.1)
		3:
			var plinth := _block(piece, Vector3(1.0, 0.8, 1.0), Vector3(0.9, 0.0, 0.0), 0.2, variant)
			plinth.set_meta("ground", 0.3)
			var brazier := Node3D.new()
			brazier.position = Vector3(0.9, 0.0, 0.0)
			brazier.set_meta("ground", 0.68)
			piece.add_child(brazier)
			zone._add_brazier(brazier, Vector3.ZERO)
			_rock(piece, "namaqualand_boulder_02", Vector3(2.4, 0.0, -1.4), 1.6, 0.5)
			_shrub(piece, Vector3(2.0, 0.0, 1.5), 1.0)
		4:
			_rock(piece, "namaqualand_boulder_04", Vector3(2.0, 0.0, 0.6), 2.4, 1.2 + float(variant))
			_block(piece, Vector3(1.1, 0.5, 0.7), Vector3(0.7, 0.0, -1.6), 0.4, variant)
			_shrub(piece, Vector3(0.6, 0.0, 1.9), 1.3)

# V16.24 : masse de rochers au premier plan, côté montagne (cadrage). Trois blocs
# scannés de tailles décroissantes, serrés, avec buissons et parfois un olivier.
func _build_foreground_right(piece: Node3D, variant: int) -> void:
	var yaw := float(variant) * 1.37
	match variant % 3:
		0:
			_rock(piece, "namaqualand_boulder_04", Vector3(1.2, 0.0, 0.0), 3.6, yaw, 0.22)
			_rock(piece, "namaqualand_boulder_02", Vector3(3.6, 0.0, 2.4), 2.6, yaw + 1.9, 0.2)
			_rock(piece, "namaqualand_boulder_02", Vector3(-0.4, 0.0, 2.9), 1.5, yaw + 0.8)
			_shrub(piece, Vector3(-0.9, 0.0, 1.1), 1.4)
			_shrub(piece, Vector3(2.6, 0.0, -1.9), 1.2)
		1:
			_rock(piece, "namaqualand_boulder_02", Vector3(1.6, 0.0, 0.6), 3.9, yaw, 0.24)
			_rock(piece, "namaqualand_boulder_04", Vector3(-0.3, 0.0, -1.8), 1.8, yaw + 2.4)
			_tree(piece, Vector3(4.4, 0.0, -2.6), 1.25, false)
			_shrub(piece, Vector3(-0.6, 0.0, 1.9), 1.3)
		2:
			_rock(piece, "namaqualand_boulder_04", Vector3(2.2, 0.0, -0.4), 3.2, yaw, 0.2)
			_rock(piece, "namaqualand_boulder_04", Vector3(0.2, 0.0, 1.8), 2.1, yaw + 1.1)
			_rock(piece, "namaqualand_boulder_02", Vector3(3.9, 0.0, 2.6), 2.4, yaw + 2.7)
			_shrub(piece, Vector3(-0.5, 0.0, -0.9), 1.2)

# V16.24 : côté vallée, rochers et colonne couchée sur la lèvre du talus, assez bas
# pour laisser voir la vallée par-dessus.
func _build_foreground_left(piece: Node3D, variant: int) -> void:
	var yaw := float(variant) * 0.91
	match variant % 2:
		0:
			_rock(piece, "namaqualand_boulder_02", Vector3(-0.8, 0.0, 0.0), 1.9, yaw, 0.22)
			_rock(piece, "namaqualand_boulder_04", Vector3(0.6, 0.0, 1.9), 1.3, yaw + 1.4)
			_fallen_column(piece, Vector3(0.4, 0.0, -2.0), 0.35 + yaw, 2.2, variant)
			_shrub(piece, Vector3(-0.2, 0.0, 1.0), 1.3)
		1:
			_rock(piece, "namaqualand_boulder_04", Vector3(-1.0, 0.0, 0.4), 2.1, yaw, 0.22)
			_rock(piece, "namaqualand_boulder_02", Vector3(0.5, 0.0, -1.5), 1.2, yaw + 2.0)
			_shrub(piece, Vector3(0.4, 0.0, 1.3), 1.4)

# Escalier taillé qui monte vers un petit sanctuaire, côté montagne.
const STAIR_STEPS := 11
const STAIR_RUN := 0.74
const STAIR_WIDTH := 4.6

func _build_stair_shrine(piece: Node3D, variant: int) -> void:
	var steps := Node3D.new()
	steps.name = "Steps"
	piece.add_child(steps)
	for i in range(STAIR_STEPS):
		var x := 0.35 + (float(i) + 0.5) * STAIR_RUN
		var step := _mesh(steps, RuinsKit.block(Vector3(STAIR_RUN + 0.06, 1.0, STAIR_WIDTH), 0.35, i % 3), Vector3(x, 0.0, 0.0), Vector3(0.0, 0.015 * float(i % 3 - 1), 0.0), _stone(), 0.0, false)
		step.set_meta("step", i)
		for side in [-1.0, 1.0]:
			var cheek := _mesh(steps, RuinsKit.block(Vector3(STAIR_RUN + 0.04, 1.0, 0.55), 0.6, (i + 1) % 3), Vector3(x, 0.0, side * (STAIR_WIDTH * 0.5 + 0.27)), Vector3.ZERO, _stone_shadow(), 0.0, false)
			cheek.set_meta("cheek", i)
	var landing_x := 0.35 + float(STAIR_STEPS) * STAIR_RUN + 1.3
	var landing := _mesh(steps, RuinsKit.block(Vector3(2.6, 1.0, STAIR_WIDTH + 1.4), 0.5, variant % 3), Vector3(landing_x, 0.0, 0.0), Vector3.ZERO, _stone_shadow(), 0.0, false)
	landing.set_meta("landing", true)
	for side in [-1.0, 1.0]:
		var column := _mesh(steps, RuinsKit.column(2.6 + 0.4 * float((variant + int(side)) % 2), 0.34, 0.3, 0.8, variant + int(side) + 2), Vector3(landing_x + 0.4, 0.0, side * 1.7), Vector3(0.0, side, 0.0), _stone(), 0.0, false)
		column.set_meta("landing_column", 1.3 + 0.2 * float((variant + int(side)) % 2))
	# Brasero au pied de l'escalier, contre la joue amont.
	var brazier_base := _block(piece, Vector3(0.9, 0.7, 0.9), Vector3(0.0, 0.0, -(STAIR_WIDTH * 0.5 + 0.9)), 0.1, variant)
	brazier_base.set_meta("ground", 0.26)
	var brazier := Node3D.new()
	brazier.position = Vector3(0.0, 0.0, -(STAIR_WIDTH * 0.5 + 0.9))
	brazier.set_meta("ground", 0.6)
	piece.add_child(brazier)
	zone._add_brazier(brazier, Vector3.ZERO)
	_fallen_drum(piece, Vector3(0.2, 0.0, STAIR_WIDTH * 0.5 + 1.2), 0.9)
	_tree(piece, Vector3(landing_x + 1.6, 0.0, 3.2), 1.2, false)
	_shrub(piece, Vector3(1.2, 0.0, STAIR_WIDTH * 0.5 + 2.2), 1.2)

# Ajuste les marches à la pente réelle de l'emplacement : contremarches égales
# tant que le talus le permet, toujours un peu au-dessus du terrain (le talus
# est bombé : une rampe droite s'y enfouirait), et chaque bloc descend sous le
# terrain pour ne jamais flotter.
func _ground_at(piece: Node3D, local: Vector3) -> float:
	var p := piece.transform * Vector3(local.x, 0.0, local.z)
	return float(zone._terrain_height_at(p.x, p.z)) - piece.position.y

func _fit_stairs(piece: Node3D) -> void:
	var steps := piece.get_node("Steps") as Node3D
	var landing_x := 0.35 + float(STAIR_STEPS) * STAIR_RUN + 1.3
	var top := clampf(_ground_at(piece, Vector3(landing_x, 0.0, 0.0)) + 0.25, 1.6, 6.0)
	var step_surface: Array[float] = []
	var previous := 0.0
	for i in range(STAIR_STEPS):
		var x := 0.35 + (float(i) + 0.5) * STAIR_RUN
		var bank := maxf(_ground_at(piece, Vector3(x, 0.0, -STAIR_WIDTH * 0.5)), _ground_at(piece, Vector3(x, 0.0, STAIR_WIDTH * 0.5)))
		var surface := maxf(top * (float(i) + 1.0) / float(STAIR_STEPS + 1), bank + 0.22)
		surface = clampf(surface, previous + 0.08, top)
		step_surface.append(surface)
		previous = surface
	for child in steps.get_children():
		var node := child as Node3D
		var ground := _ground_at(piece, node.position)
		var surface := top
		if node.has_meta("step"):
			surface = step_surface[int(node.get_meta("step"))]
		elif node.has_meta("cheek"):
			surface = step_surface[int(node.get_meta("cheek"))] + 0.4
		elif node.has_meta("landing_column"):
			var h := float(node.get_meta("landing_column"))
			node.position.y = top + h
			continue
		var bottom := minf(ground, 0.0) - 0.7
		node.scale.y = maxf(surface - bottom, 0.2)
		node.position.y = (surface + bottom) * 0.5

# Temple en contrebas dans la vallée, sur un soubassement taillé, avec cyprès.
func _build_valley_temple(piece: Node3D, variant: int) -> void:
	# Le soubassement porte aussi les marches frontales, tournées vers le chemin.
	var foundation := _mesh(piece, RuinsKit.block(Vector3(11.6, 1.0, 12.6), 0.4, variant % 3), Vector3(0.9, 0.0, 0.0), Vector3.ZERO, _stone_shadow(), 0.0, false)
	foundation.name = "Foundation"
	var temple := Node3D.new()
	temple.name = "Temple"
	temple.rotation.y = deg_to_rad(90.0)
	temple.scale = Vector3.ONE * 1.3
	piece.add_child(temple)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4401 + variant * 37
	zone._add_ruined_temple(temple, rng, variant + 1)
	# V16.01 : le temple de mountain_zone garde la pierre des falaises ; ici, pierre taillée.
	_rework(temple)
	_tree(piece, Vector3(-2.5, 0.0, -9.0), 1.25, true)
	_tree(piece, Vector3(-4.6, 0.0, -7.6), 1.05, true)
	_tree(piece, Vector3(-3.0, 0.0, 8.6), 1.2, true)
	_tree(piece, Vector3(6.5, 0.0, -9.5), 1.1, false)
	_tree(piece, Vector3(-9.0, 0.0, 3.0), 1.2, false)
	_tree(piece, Vector3(-11.0, 0.0, -4.0), 1.0, true)

func _fit_temple(piece: Node3D) -> void:
	var origin := piece.position
	var heights: Array[float] = []
	for corner in [Vector2(-4.9, -6.3), Vector2(6.7, -6.3), Vector2(-4.9, 6.3), Vector2(6.7, 6.3), Vector2.ZERO]:
		heights.append(zone._terrain_height_at(origin.x + corner.x, origin.z + corner.y) - origin.y)
	var top: float = float(heights.max()) + 0.25
	var bottom: float = float(heights.min()) - 1.5
	var foundation := piece.get_node("Foundation") as Node3D
	foundation.scale.y = top - bottom
	foundation.position.y = (top + bottom) * 0.5
	(piece.get_node("Temple") as Node3D).position.y = top - 0.02

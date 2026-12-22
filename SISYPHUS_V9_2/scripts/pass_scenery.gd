extends Node3D

# Col éboulé du chantier libre (fil terrain, prototype hors main).
# scripts/pass_site.gd (fil idées) règle le jeu : quand casser, porter, ouvrir le col.
# Ce fichier pose le décor où Sisyphe marche et travaille :
# - un éventail d'éboulis non cassables sur le chemin et les deux talus (gravier,
#   gros blocs), qui dit « le col est fermé » de loin ;
# - les blocs cassables : un nœud par bloc (site_night et strike_effects s'y
#   accrochent), tandis que l'éboulis de décor (gravier, gros blocs) est en
#   instances, un MultiMesh par modèle ;
# - le tronçon à bâtir : un muret de soutènement au bord du chemin, côté vallée, qui
#   monte pierre à pierre par assises, avec ses piquets, son cordeau et le dépôt des
#   pierres à côté ;
# - la marche hors du chemin : hauteur du sol (chemin ou talus) et limites, avec les
#   blocs et les gros éboulis comme obstacles.
#
# Points d'accroche pour pass_site.gd :
#   build(zone, col_z, seed, block_count)   habille le col (z monde du col)
#   ground_y(x, z), clamp_walk(p)           marche libre autour du chemin
#   block_count(), block_node(i), block_position(i), block_radius(i), is_broken(i)
#   hit_block(i), break_block(i)            secousse, puis bloc masqué et gravats
#   depot_node(), depot_position(), wall_slot(n), lay_stone(n), laid_count()
#   stone_node()                            une pierre (portée, posée au sol)
#   clear()

const Constructions = preload("res://scripts/constructions.gd")
const RuinsKit = preload("res://scripts/ruins_kit.gd")
const TerrainSurface = preload("res://scripts/terrain_surface.gd")

const MODELS := ["namaqualand_boulder_02", "namaqualand_boulder_04"]
# Les blocs à casser : boulder_04 seulement (boulder_02 est un tas de petites pierres).
const BLOCK_MODEL := "namaqualand_boulder_04"
const PATH_EDGE := 3.9
# Marche : du bord du chemin jusqu'à la lèvre du talus côté vallée, jusqu'au bas du
# talus côté montagne ; de 10 m en aval du col à 5 m dans l'éboulis.
const WALK_LEFT := 4.4
const WALK_RIGHT := 4.2
const WALK_BACK := 10.0
const WALK_AHEAD := 5.0
const BODY_RADIUS := 0.32
# Blocs cassables : en travers du chemin, juste au-delà du col.
const LANE := 3.3
const BLOCK_SIZE_MIN := 1.1
const BLOCK_SIZE_MAX := 1.5
# Muret de soutènement (tronçon à bâtir), côté vallée, en aval du col.
const WALL_X := -(PATH_EDGE - 0.15)
const WALL_START := 2.2
const WALL_STONE := Vector3(0.3, 0.24, 0.46)
const WALL_PER_COURSE := 8
const WALL_COURSES := 4
const DEPOT_OFFSET := Vector3(-2.3, 0.0, 4.6)

var zone: Node3D
var col_z := 0.0
var _rng := RandomNumberGenerator.new()
var _blocks: Array[Dictionary] = []
var _obstacles: Array[Vector3] = []   # x, z, rayon (gros éboulis non cassables)
var _wall_root: Node3D
var _depot: Node3D
var _laid := 0
var _rows := 1             # rangées de blocs (5 par rangée, une de plus tous les 5 blocs)
var _depot_dz := DEPOT_OFFSET.z
## Chantier des cols 7+ (site_build.gd) : le mur bâti est plus bas que le dépôt, on doit pouvoir y aller.
var walk_back_extra := 0.0
var _wall_start := WALL_START
var _shaking := 0

static var _stone_mesh: ArrayMesh
static var _stone_materials: Dictionary = {}

func _init() -> void:
	name = "PassScenery"
	# Coordonnées monde directes, quel que soit le parent (pass_site, main).
	top_level = true

## depot_dz : distance du dépôt en aval du col (PassPlan.depot_offset) ; le muret
## se bâtit juste avant lui.
func build(owner_zone: Node3D, z: float, seed: int, count: int, depot_dz: float = DEPOT_OFFSET.z) -> void:
	clear()
	zone = owner_zone
	col_z = z
	_rng.seed = seed
	_rows = maxi(1, ceili(float(count) / 5.0))
	_depot_dz = depot_dz
	_wall_start = maxf(WALL_START, depot_dz - 4.4)
	_build_blocks(count)
	_build_scree()
	_build_wall_site()

# --- Sol et marche -------------------------------------------------------------------

## Hauteur du sol sous (x, z) : dessus du chemin, ou terrain du talus.
func ground_y(x: float, z: float) -> float:
	if zone == null:
		return 0.6 + (1.0 - z) * tan(deg_to_rad(8.0))
	if absf(x) <= PATH_EDGE:
		return zone._surface_height(z)
	return maxf(zone._terrain_height_at(x, z), zone._surface_height(z) - 0.4)

## Ramène un point de marche dans le col praticable, hors des blocs et des gros
## éboulis, posé sur le sol (y = sol).
func clamp_walk(p: Vector3) -> Vector3:
	var x := clampf(p.x, -(PATH_EDGE + WALK_LEFT), PATH_EDGE + WALK_RIGHT)
	var z := clampf(p.z, col_z - WALK_AHEAD - 1.5 * float(_rows - 1), col_z + maxf(WALK_BACK, _depot_dz + 3.0 + walk_back_extra))
	for i in range(_blocks.size()):
		if not _blocks_way(i):
			continue
		var c: Vector3 = _blocks[i].pos
		var out := _push_out(Vector2(x, z), Vector2(c.x, c.z), float(_blocks[i].radius) * 0.8 + BODY_RADIUS)
		x = out.x
		z = out.y
	for o in _obstacles:
		var out := _push_out(Vector2(x, z), Vector2(o.x, o.y), o.z + BODY_RADIUS)
		x = out.x
		z = out.y
	return Vector3(x, ground_y(x, z), z)

## Le bloc barre-t-il encore le passage ? Un bloc libéré ailleurs (queue_free par le
## chantier ou par les Fidèles) ne gêne plus, même sans break_block().
func _blocks_way(i: int) -> bool:
	var b := _blocks[i]
	if bool(b.broken) or not is_instance_valid(b.node):
		return false
	var node := b.node as Node3D
	return node.visible and not node.is_queued_for_deletion()

func _push_out(p: Vector2, c: Vector2, r: float) -> Vector2:
	var d := p - c
	var l := d.length()
	if l >= r:
		return p
	if l < 0.001:
		d = Vector2(0.0, 1.0)
		l = 1.0
	return c + d / l * r

# --- Blocs cassables (instances) -----------------------------------------------------

func block_count() -> int:
	return _blocks.size()

func block_position(i: int) -> Vector3:
	return _blocks[i].pos

func block_radius(i: int) -> float:
	return float(_blocks[i].radius)

func is_broken(i: int) -> bool:
	return bool(_blocks[i].broken)

func block_node(i: int) -> MeshInstance3D:
	return _blocks[i].node

## Un coup : le bloc tremble un quart de seconde.
func hit_block(i: int) -> void:
	if i < 0 or i >= _blocks.size() or bool(_blocks[i].broken):
		return
	if float(_blocks[i].shake) <= 0.0:
		_shaking += 1
	_blocks[i].shake = 0.25

## Le bloc éclate : il disparaît (pass_site peut aussi le libérer), quelques
## gravats restent au sol.
func break_block(i: int) -> void:
	if i < 0 or i >= _blocks.size() or bool(_blocks[i].broken):
		return
	var b := _blocks[i]
	b.broken = true
	if float(b.shake) > 0.0:
		_shaking -= 1
	b.shake = 0.0
	if is_instance_valid(b.node):
		(b.node as Node3D).visible = false
	var size := float(b.radius) * 2.0
	for k in range(3):
		var bit := stone_node(0.18 + 0.1 * float(k % 2))
		add_child(bit)
		var a := TAU * float(k) / 3.0 + float(i)
		var at := Vector3(b.pos.x + cos(a) * size * 0.35, 0.0, b.pos.z + sin(a) * size * 0.35)
		bit.global_position = Vector3(at.x, ground_y(at.x, at.z) + 0.04, at.z)
		bit.rotation = Vector3(0.3 * float(k), a, 0.2)

func _process(delta: float) -> void:
	if _shaking <= 0:
		return
	for b in _blocks:
		var t := float(b.shake)
		if t <= 0.0:
			continue
		t = maxf(0.0, t - delta)
		b.shake = t
		if t <= 0.0:
			_shaking -= 1
		if is_instance_valid(b.node):
			var offset := Vector3(sin(t * 90.0) * 0.05 * t * 4.0, 0.0, cos(t * 70.0) * 0.02 * t * 4.0)
			(b.node as Node3D).global_position = (b.pos as Vector3) + offset

func _build_blocks(count: int) -> void:
	for i in range(count):
		# Rangées de 5 en travers du chemin, de plus en plus profondes avec les cols.
		var row := i / 5
		var in_row := mini(5, count - row * 5)
		var t := 0.5 if in_row <= 1 else float(i % 5) / float(in_row - 1)
		var x := lerpf(-LANE, LANE, t) + _rng.randf_range(-0.25, 0.25) + (0.4 if row % 2 == 1 else 0.0)
		# Serrés en barrière, en léger arc vers l'amont au milieu du chemin.
		var z := col_z - 1.5 - 1.5 * float(row) - 0.5 * (1.0 - absf(t * 2.0 - 1.0)) - _rng.randf_range(0.0, 0.7)
		var size := _rng.randf_range(BLOCK_SIZE_MIN, BLOCK_SIZE_MAX)
		var basis := _rock_basis(BLOCK_MODEL, size, Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf_range(-PI, PI), _rng.randf_range(-0.2, 0.2)), _rng.randf_range(0.8, 1.1))
		var pos := Vector3(x, _rest_y(BLOCK_MODEL, basis, x, z, 0.12 * size), z)
		var node := MeshInstance3D.new()
		node.name = "Block_%d" % i
		node.mesh = _rock_mesh(BLOCK_MODEL)
		node.material_override = zone._scanned_rock_material(BLOCK_MODEL)
		add_child(node)
		node.global_transform = Transform3D(basis, pos)
		_blocks.append({"node": node, "pos": pos, "radius": size * 0.5, "broken": false, "shake": 0.0})

# --- Éboulis du col (décor) ----------------------------------------------------------

func _build_scree() -> void:
	# Gros éboulis sur les talus, de part et d'autre des blocs : ils ferment le col de
	# loin et servent d'obstacles. Côté montagne ils montent sur le talus ; côté vallée
	# ils restent sur la lèvre.
	var big: Dictionary = {}
	var spots := [
		[-PATH_EDGE - 1.2, -2.4, 1.7], [-PATH_EDGE - 2.9, -4.1, 1.3], [-PATH_EDGE - 0.6, -5.6, 2.1],
		[PATH_EDGE + 0.9, -2.0, 1.9], [PATH_EDGE + 2.6, -3.6, 2.5], [PATH_EDGE + 1.4, -6.0, 2.2],
		[PATH_EDGE + 3.6, -1.0, 1.4], [-1.2, -6.4, 1.8], [1.9, -7.2, 2.3], [-0.2, -8.8, 2.6],
		# L'éboulement vient de la montagne : une coulée de blocs descend le talus droit.
		[PATH_EDGE + 4.6, -4.4, 2.8], [PATH_EDGE + 5.8, -2.2, 2.4], [PATH_EDGE + 3.4, -7.6, 2.6],
		[PATH_EDGE + 6.4, -6.0, 3.0],
	]
	for s in spots:
		var model: String = MODELS[_rng.randi() % MODELS.size()]
		var size: float = float(s[2]) * _rng.randf_range(0.9, 1.1)
		var x: float = float(s[0]) + _rng.randf_range(-0.3, 0.3)
		var z: float = col_z + float(s[1]) + _rng.randf_range(-0.4, 0.4)
		if absf(float(s[0])) < PATH_EDGE:
			z -= 1.5 * float(_rows - 1)   # derrière la dernière rangée de blocs
		else:
			# Jamais collé à un bloc : chaque bloc (et ses pierres) reste accessible à pied.
			for b in _blocks:
				var gap := Vector2(x - (b.pos as Vector3).x, z - (b.pos as Vector3).z).length()
				var need := size * 0.42 + BODY_RADIUS + 0.9
				if gap < need:
					x += signf(x) * (need - gap)
		var basis := _rock_basis(model, size, Vector3(_rng.randf_range(-0.25, 0.25), _rng.randf_range(-PI, PI), _rng.randf_range(-0.25, 0.25)), _rng.randf_range(0.7, 0.95))
		if not big.has(model):
			big[model] = []
		(big[model] as Array).append(Transform3D(basis, Vector3(x, _rest_y(model, basis, x, z, 0.2 * size), z)))
		_obstacles.append(Vector3(x, z, size * 0.42))
	for model in big.keys():
		var mmi := _multimesh(model, big[model], "ScreeBoulders_" + str(model))
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	# Gravier en éventail, plus dense au milieu du col, qui déborde en aval sur le chemin.
	var gravel: Dictionary = {}
	for i in range(220):
		var model: String = MODELS[i % MODELS.size()]
		var a := _rng.randf_range(-PI, PI)
		var r := pow(_rng.randf(), 0.7)
		# Éventail centré un peu côté montagne, d'où vient la coulée.
		var x := 1.2 + sin(a) * r * 7.0
		var z := col_z - 3.2 + cos(a) * r * 5.5
		var size := _rng.randf_range(0.1, 0.34) * (1.2 - 0.5 * r)
		var basis := _rock_basis(model, size, Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(-PI, PI), _rng.randf_range(-0.6, 0.6)), _rng.randf_range(0.6, 1.0))
		if not gravel.has(model):
			gravel[model] = []
		(gravel[model] as Array).append(Transform3D(basis, Vector3(x, _rest_y(model, basis, x, z, 0.3 * size), z)))
	for model in gravel.keys():
		var mmi := _multimesh(model, gravel[model], "ScreeGravel_" + str(model))
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = 90.0

# --- Tronçon à bâtir : muret de soutènement ------------------------------------------

func depot_node() -> Node3D:
	return _depot

func depot_position() -> Vector3:
	var p := Vector3(DEPOT_OFFSET.x, 0.0, col_z + _depot_dz)
	return Vector3(p.x, ground_y(p.x, p.z), p.z)

func laid_count() -> int:
	return _laid

## Place (monde) de la n-ième pierre du muret : assises de WALL_PER_COURSE pierres,
## décalées d'une demi-pierre une assise sur deux.
func wall_slot(n: int) -> Vector3:
	var course := n / WALL_PER_COURSE
	var i := n % WALL_PER_COURSE
	var stagger := 0.5 if course % 2 == 1 else 0.0
	var z := col_z + _wall_start + (float(i) + 0.5 + stagger) * WALL_STONE.z
	var base := _wall_base(z)
	return Vector3(WALL_X, base + (float(course) + 0.5) * WALL_STONE.y, z)

## Pose la n-ième pierre dans le muret (et rend le nœud posé).
func lay_stone(n: int) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = _wall_stone_mesh(n)
	node.material_override = _stone_material(n % 3 == 0)
	node.name = "WallStone_%d" % n
	_wall_root.add_child(node)
	node.global_position = wall_slot(n)
	node.rotation = Vector3(0.0, 0.04 * float((n * 7) % 5 - 2), 0.03 * float((n * 3) % 3 - 1))
	_laid = maxi(_laid, n + 1)
	return node

func _wall_base(z: float) -> float:
	# Le muret part un peu sous le bord du chemin, là où le talus plonge.
	return minf(ground_y(WALL_X, z), zone._surface_height(z) if zone != null else ground_y(0.0, z)) - 0.14

func _build_wall_site() -> void:
	_wall_root = Node3D.new()
	_wall_root.name = "RetainingWall"
	add_child(_wall_root)
	# Assise ancienne à moitié enfouie : on voit où le mur doit aller.
	for i in range(WALL_PER_COURSE):
		if _rng.randf() < 0.45:
			continue
		var z := col_z + _wall_start + (float(i) + 0.5) * WALL_STONE.z
		var old := MeshInstance3D.new()
		old.mesh = _wall_stone_mesh(100 + i)
		old.material_override = _stone_material(true)
		_wall_root.add_child(old)
		old.global_position = Vector3(WALL_X - 0.05, _wall_base(z) - 0.06, z)
		old.rotation = Vector3(0.12, 0.2 * float(i % 3 - 1), -0.15)
	# Piquets et cordeau : le tracé du muret.
	var length := float(WALL_PER_COURSE) * WALL_STONE.z
	var top := float(WALL_COURSES) * WALL_STONE.y
	var site := Node3D.new()
	site.name = "WallLine"
	add_child(site)
	for end in [0.0, length + 0.25]:
		var z0: float = col_z + _wall_start - 0.15 + end
		var stake := Constructions._part(site, Constructions._rod(top + 0.55, 0.035), "wood_dark", Vector3.ZERO)
		stake.global_position = Vector3(WALL_X - 0.05, _wall_base(z0) + (top + 0.55) * 0.5 - 0.1, z0)
	var cord := Constructions._part(site, Constructions._rod(length + 0.25, 0.008), "rope", Vector3.ZERO, Vector3(90.0, 0.0, 0.0))
	var zc := col_z + _wall_start - 0.15 + (length + 0.25) * 0.5
	cord.global_position = Vector3(WALL_X - 0.05, _wall_base(zc) + top + 0.05, zc)
	# Dépôt (origine au sol) : deux poteaux de 1,8 m à (±0,9 ; -0,7) où site_night
	# pose ses torches, poutres au sol, hotte d'osier, pierres déjà triées.
	_depot = Node3D.new()
	_depot.name = "ChantierDepot"
	add_child(_depot)
	_depot.global_position = depot_position()
	for side in [-1.0, 1.0]:
		Constructions._part(_depot, Constructions._rod(1.8, 0.055), "wood_dark", Vector3(side * 0.9, 0.9, -0.7))
	Constructions._part(_depot, Constructions._beam(1.9, 0.1, 0.1, 2), "wood", Vector3(0.0, 1.62, -0.7), Vector3(0.0, 90.0, 0.0))
	for k in range(3):
		Constructions._part(_depot, Constructions._beam(1.7, 0.14, 0.12, k), "wood", Vector3(-0.35 + 0.17 * float(k), 0.07 + (0.12 if k == 1 else 0.0), -1.25), Vector3(0.0, 90.0 + 8.0 * float(k - 1), 0.0))
	Constructions._part(_depot, RuinsKit.bowl(0.3, 0.22, 0.34), "wood_dark", Vector3(0.95, 0.02, 0.25))
	for k in range(4):
		var s := stone_node(0.3)
		_depot.add_child(s)
		s.position = Vector3(-0.3 + 0.28 * float(k % 2), 0.1 + 0.14 * float(k / 2), 0.25 * float(k % 3))
		s.rotation.y = float(k) * 1.1

# --- Pierres -------------------------------------------------------------------------

## Une pierre brute (portée, au sol ou au dépôt), d'environ `size` mètres.
func stone_node(size: float = 0.4) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = _wall_stone_mesh(int(size * 100.0))
	node.material_override = _stone_material(false)
	node.scale = Vector3.ONE * (size / WALL_STONE.z)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func _wall_stone_mesh(seed: int) -> Mesh:
	# Moellon : bloc taillé grossièrement (usure forte), trois variantes.
	return RuinsKit.block(WALL_STONE, 0.95, seed % 3)

func _stone_material(shadow: bool) -> StandardMaterial3D:
	var zone_index := 0 if zone == null else clampi(int(zone.current_zone), 0, 3)
	var key := "%d:%s" % [zone_index, shadow]
	if not _stone_materials.has(key):
		var tints := [Color("d8c7aa"), Color("c9b89e"), Color("b3a99f"), Color("e2ddd3")]
		var m := StandardMaterial3D.new()
		m.albedo_texture = TerrainSurface.ROCK_ALBEDO
		m.normal_enabled = true
		m.normal_texture = TerrainSurface.ROCK_NORMAL
		m.albedo_color = (tints[zone_index] as Color) * (0.82 if shadow else 1.0)
		m.albedo_color.a = 1.0
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(0.8, 0.8, 0.8)
		m.roughness = 0.9
		_stone_materials[key] = m
	return _stone_materials[key]

# --- Aides ---------------------------------------------------------------------------

func _rock_mesh(model: String) -> Mesh:
	return zone._scanned_rock_mesh(model)

func _rock_basis(model: String, size: float, euler: Vector3, flatten: float) -> Basis:
	var aabb: AABB = _rock_mesh(model).get_aabb()
	var k := size / maxf(0.001, aabb.get_longest_axis_size())
	return Basis.from_euler(euler).scaled(Vector3(k, k * flatten, k))

# Origine d'une roche posée sur le sol en (x, z), enfoncée de `sink` mètres.
func _rest_y(model: String, basis: Basis, x: float, z: float, sink: float) -> float:
	var aabb: AABB = _rock_mesh(model).get_aabb()
	var lowest := INF
	for c in range(8):
		lowest = minf(lowest, (basis * aabb.get_endpoint(c)).y)
	return ground_y(x, z) - lowest - sink

func _multimesh(model: String, transforms: Array, node_name: String) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _rock_mesh(model)
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = zone._scanned_rock_material(model)
	add_child(mmi)
	return mmi

func clear() -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_blocks.clear()
	_obstacles.clear()
	_wall_root = null
	_depot = null
	_laid = 0
	_shaking = 0

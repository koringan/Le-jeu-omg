extends Node3D

# V16.29 — Le muret devient la route.
# Les pierres posées au chantier d'un col pavent la route qui part de ce col vers le
# suivant : PAVE_M_PER_STONE mètres par pierre, jamais au-delà du sommet suivant.
# Sur le pavé, le raidillon résiste moins et la pente aide un peu le rocher : ce que
# Sisyphe a bâti rend la montée suivante plus rapide, et on le voit (dalles au sol).
# Règles pures + dalles visibles autour du rocher. Sauvegarde : liste "paved" dans la
# clé optionnelle "chantier" (anciennes parties : aucune route, rien de perdu).

const AscentCycle = preload("res://scripts/ascent_cycle.gd")

const PAVE_M_PER_STONE := 20.0
const RAIDILLON_FACTOR := 0.4     # résistance du raidillon gardée sur le pavé
const PAVED_AID := 0.25           # aide de roulement (unités de force, comme le replat)
const PAVED_SPEED := 1.6          # au-delà du record, l'élan sur le pavé (×, comme la mémoire du chemin)
const SHOW_BEHIND_M := 120.0
const SHOW_AHEAD_M := 260.0
const SLAB_STEP := 0.55           # unités monde entre deux rangées de dalles
const SLABS_PER_ROW := 6
const REBUILD_EVERY_M := 40.0

var game: Node
# Tronçons pavés [début_m, fin_m], triés.
var paved: Array = []
var _mm: MultiMeshInstance3D
var _built_around := -INF

func setup(main_node: Node) -> void:
	game = main_node
	name = "PavedRoad"

# --- Règles -----------------------------------------------------------------------------

## Route pavée par le chantier du col `col` (1 = premier sommet) avec `stones` pierres.
static func range_for(col: int, stones: int) -> Array:
	var start := AscentCycle.summit_height(col - 1)
	var end := minf(AscentCycle.summit_height(col), start + PAVE_M_PER_STONE * float(maxi(0, stones)))
	return [start, end]

func add_col(col: int, stones: int) -> void:
	var r := range_for(col, stones)
	if float(r[1]) <= float(r[0]):
		return
	for i in range(paved.size()):
		if is_equal_approx(float(paved[i][0]), float(r[0])):
			paved[i][1] = maxf(float(paved[i][1]), float(r[1]))
			_built_around = -INF
			return
	paved.append(r)
	paved.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	_built_around = -INF

func is_paved(position_m: float) -> bool:
	for r in paved:
		if position_m >= float(r[0]) and position_m <= float(r[1]):
			return true
	return false

## Résistance de pente sur le pavé (main.gd) : raidillon adouci, roulement aidé.
func resistance(base: float, position_m: float) -> float:
	if not is_paved(position_m):
		return base
	if base > 0.0:
		base *= RAIDILLON_FACTOR
	return base - PAVED_AID

## Multiplicateur de la force utile sur le pavé (main.gd, hors mémoire du chemin).
func speed_multiplier(position_m: float) -> float:
	return PAVED_SPEED if is_paved(position_m) else 1.0

## Mètres pavés devant la position (bandeau de début de montée).
func paved_ahead(position_m: float) -> float:
	var total := 0.0
	for r in paved:
		total += maxf(0.0, float(r[1]) - maxf(float(r[0]), position_m))
	return total

func to_save() -> Array:
	var out: Array = []
	for r in paved:
		out.append([snappedf(float(r[0]), 0.1), snappedf(float(r[1]), 0.1)])
	return out

func load_from(raw) -> void:
	paved.clear()
	_built_around = -INF
	if typeof(raw) != TYPE_ARRAY:
		return
	for r in raw:
		if typeof(r) != TYPE_ARRAY or r.size() < 2:
			continue
		if not (typeof(r[0]) in [TYPE_INT, TYPE_FLOAT] and typeof(r[1]) in [TYPE_INT, TYPE_FLOAT]):
			continue
		var a := clampf(float(r[0]), 0.0, AscentCycle.SUMMIT_CAP)
		var b := clampf(float(r[1]), 0.0, AscentCycle.SUMMIT_CAP)
		if b > a:
			paved.append([a, b])
	paved.sort_custom(func(x, y): return float(x[0]) < float(y[0]))

# --- Dalles visibles ----------------------------------------------------------------------

func _process(_delta: float) -> void:
	if game == null or paved.is_empty() or game.get("boulder") == null:
		if is_instance_valid(_mm):
			_mm.visible = false
		return
	var pos: float = maxf(0.0, (float(game.BOULDER_START_Z) - float(game.boulder.global_position.z)) / float(game.WORLD_Z_PER_METER))
	if absf(pos - _built_around) >= REBUILD_EVERY_M:
		_rebuild(pos)

func _rebuild(pos: float) -> void:
	_built_around = pos
	var zone = game.get("zone")
	if zone == null or not zone.has_method("_scanned_rock_mesh"):
		return
	if not is_instance_valid(_mm):
		_mm = MultiMeshInstance3D.new()
		_mm.name = "Dalles"
		_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_mm)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = zone._scanned_rock_mesh("namaqualand_boulder_04")
		_mm.multimesh = mm
	_mm.material_override = zone._scanned_rock_material("namaqualand_boulder_04")
	var mesh_size: float = maxf(0.001, _mm.multimesh.mesh.get_aabb().get_longest_axis_size())
	var k := 1.0 / mesh_size
	var wpm: float = float(game.WORLD_Z_PER_METER)
	var transforms: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	for r in paved:
		var a := maxf(float(r[0]), pos - SHOW_BEHIND_M)
		var b := minf(float(r[1]), pos + SHOW_AHEAD_M)
		if b <= a:
			continue
		# Rangées calées sur une grille absolue : elles ne glissent pas quand on reconstruit.
		var z_start: float = float(game.BOULDER_START_Z) - a * wpm
		var z_end: float = float(game.BOULDER_START_Z) - b * wpm
		var row := ceili(-z_start / SLAB_STEP)
		while -float(row) * SLAB_STEP >= z_end:
			var z := -float(row) * SLAB_STEP
			rng.seed = row * 7919
			for i in range(SLABS_PER_ROW):
				var x := lerpf(-2.1, 2.1, float(i) / float(SLABS_PER_ROW - 1)) + rng.randf_range(-0.12, 0.12) + (0.17 if row % 2 == 0 else -0.17)
				var s := 0.62 * k * rng.randf_range(0.85, 1.1)
				var basis := Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)).scaled(Vector3(s, s * 0.16, s))
				transforms.append(Transform3D(basis, Vector3(x, float(game._surface_y(z)) - 0.02, z)))
			row += 1
	_mm.multimesh.instance_count = transforms.size()
	for i in range(transforms.size()):
		_mm.multimesh.set_instance_transform(i, transforms[i])
	_mm.visible = transforms.size() > 0

extends RefCounted

# V15.37 — Le Sillon. La mémoire du chemin n'est plus un bonus abstrait : chaque
# montée creuse une ornière, tranche de 10 m par tranche de 10 m. Sous le record,
# la remontée n'est rapide que DANS le sillon (jusqu'à ×3) ; dehors, le joueur
# dirige librement (bord du ravin, offrandes). Hermès efface une part du sillon à
# chaque chute (jamais sous 40 %) ; brisé, il ne l'efface plus.
# Le creux n'existe qu'en calcul et à l'image (texture RG8 lue par le terrain).

const SLICE_M := 10.0
const MAX_SLICES := 12000
const NEW_DEPTH := 0.8
const DIG_DEPTH := 0.2
const DIG_FOLLOW := 0.25
const NEAR := 0.75
const FAR := 1.5
const FLOOR_DEPTH := 0.4
const ERODE_PER_FALL := 0.25
const WINDOW := 256
const WINDOW_BEHIND := 48

var lane_max := 2.0
var xs := PackedFloat32Array()
var depths := PackedFloat32Array()
var last_slice := -1
var _image: Image
var _texture: ImageTexture
var _window_origin := -1

func _init(lane: float = 2.0) -> void:
	lane_max = maxf(0.5, lane)

func slice_of(position_m: float) -> int:
	return clampi(int(floor(maxf(0.0, position_m) / SLICE_M)), 0, MAX_SLICES - 1)

func _ensure(count: int) -> void:
	count = mini(count, MAX_SLICES)
	while xs.size() < count:
		xs.append(0.0)
		depths.append(0.0)

# Sauvegardes sans sillon : centré, à pleine profondeur jusqu'au record.
func fill_default(record_m: float) -> void:
	xs.resize(0)
	depths.resize(0)
	if record_m <= 0.0:
		return
	var count := slice_of(record_m) + 1
	_ensure(count)
	for i in range(mini(count, MAX_SLICES)):
		xs[i] = 0.15
		depths[i] = 1.0

func depth_at(position_m: float) -> float:
	var i := slice_of(position_m)
	return depths[i] if i < depths.size() else 0.0

func x_at(position_m: float) -> float:
	var i := slice_of(position_m)
	return xs[i] if i < xs.size() else 0.15

static func proximity(dx: float, reach: float = 0.0) -> float:
	var d := absf(dx)
	if d <= NEAR + reach:
		return 1.0
	return clampf(1.0 - (d - NEAR - reach) / (FAR - NEAR), 0.0, 1.0)

# Ornière large (arbre, V15.43) : mètres de portée en plus de chaque côté.
var reach := 0.0

# Multiplicateur de la mémoire du chemin à cette position (sous le record).
func memory_multiplier(position_m: float, rock_x: float) -> float:
	return 1.0 + 2.0 * depth_at(position_m) * proximity(rock_x - x_at(position_m), reach)

# Le rocher passe une tranche. Sous le record, il creuse et attire le sillon vers lui ;
# au-delà, il trace une ornière neuve. Rend true si une tranche a changé.
func pass_over(position_m: float, rock_x: float, record_m: float) -> bool:
	var i := slice_of(position_m)
	if i == last_slice:
		return false
	last_slice = i
	var below := position_m < record_m - 0.5 and i < depths.size() and depths[i] > 0.0
	_ensure(i + 1)
	if below:
		xs[i] = lerpf(xs[i], rock_x, DIG_FOLLOW)
		depths[i] = minf(1.0, depths[i] + DIG_DEPTH)
	else:
		xs[i] = rock_x
		depths[i] = maxf(depths[i], NEW_DEPTH)
	return true

# Après une chute : Hermès efface une part du sillon (severity 1 = intact, 0 = brisé).
func erode(severity: float, floor_depth: float = FLOOR_DEPTH) -> void:
	var amount := ERODE_PER_FALL * clampf(severity, 0.0, 1.0)
	if amount <= 0.0:
		return
	for i in range(depths.size()):
		var d := depths[i]
		if d > 0.0:
			depths[i] = maxf(minf(d, floor_depth), d - amount)

func reset_pass() -> void:
	last_slice = -1

# --- Rendu (API du terrain : MountainZone.set_rut_map) -------------------------

func texture_for(position_m: float) -> Dictionary:
	var origin := maxi(0, slice_of(position_m) - WINDOW_BEHIND)
	if _image == null:
		_image = Image.create(WINDOW, 1, false, Image.FORMAT_RG8)
	for k in range(WINDOW):
		var i := origin + k
		var r := 0.5
		var g := 0.0
		if i < depths.size():
			r = clampf(0.5 + xs[i] / (2.0 * lane_max), 0.0, 1.0)
			g = clampf(depths[i], 0.0, 1.0)
		_image.set_pixel(k, 0, Color(r, g, 0.0))
	if _texture == null:
		_texture = ImageTexture.create_from_image(_image)
	else:
		_texture.update(_image)
	_window_origin = origin
	return {"texture": _texture, "origin_m": float(origin) * SLICE_M}

# --- Sauvegarde ----------------------------------------------------------------

func to_save(record_m: float) -> Dictionary:
	var count := mini(xs.size(), slice_of(record_m) + 1)
	var xb := PackedByteArray()
	var db := PackedByteArray()
	xb.resize(count)
	db.resize(count)
	for i in range(count):
		xb[i] = clampi(int(round(clampf(0.5 + xs[i] / (2.0 * lane_max), 0.0, 1.0) * 255.0)), 0, 255)
		db[i] = clampi(int(round(clampf(depths[i], 0.0, 1.0) * 255.0)), 0, 255)
	if count <= 0:
		return {"x": "", "depth": ""}
	return {"x": Marshalls.raw_to_base64(xb), "depth": Marshalls.raw_to_base64(db)}

func load_from(data, record_m: float) -> void:
	if typeof(data) != TYPE_DICTIONARY or not data.has("x") or not data.has("depth"):
		fill_default(record_m)
		return
	var xs_text := str(data.get("x", ""))
	var depth_text := str(data.get("depth", ""))
	var xb := Marshalls.base64_to_raw(xs_text) if xs_text != "" else PackedByteArray()
	var db := Marshalls.base64_to_raw(depth_text) if depth_text != "" else PackedByteArray()
	var count := mini(mini(xb.size(), db.size()), mini(MAX_SLICES, slice_of(record_m) + 1))
	xs.resize(0)
	depths.resize(0)
	_ensure(count)
	for i in range(count):
		xs[i] = (float(xb[i]) / 255.0 - 0.5) * 2.0 * lane_max
		depths[i] = float(db[i]) / 255.0
	# Tranches manquantes sous le record (sauvegarde tronquée) : sillon par défaut.
	var wanted := mini(MAX_SLICES, slice_of(record_m) + 1)
	if count < wanted and record_m > 0.0:
		_ensure(wanted)
		for i in range(count, wanted):
			xs[i] = 0.15
			depths[i] = 1.0

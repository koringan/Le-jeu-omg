extends Node3D

# Tapis d'herbes rases sur les talus, des deux côtés du chemin. Les grandes
# touffes de mountain_zone.gd restent ; ce tapis habille la terre nue entre elles.
# Quelques bandes de terrain entourent la caméra et sont recyclées au fil de la
# marche. Le contenu d'une bande ne dépend que de sa position : on retrouve les
# mêmes herbes à la montée, pendant la chute et à la redescente.

const Vegetation = preload("res://scripts/vegetation.gd")
const PlantBudget = preload("res://scripts/plant_budget.gd")

const STRIP := 12.0
const STRIPS_AHEAD := 7
const STRIPS_BEHIND := 1
const STRIP_COUNT := STRIPS_AHEAD + STRIPS_BEHIND + 1
const TUFTS := 1050
# Largeur semée au-delà du bord du chemin, de chaque côté.
const REACH := 11.0
# Temps de semis par image, en microsecondes.
const BUDGET_US := 700
const FLOATS := 16
# Part des touffes dessinées par préréglage graphique.
const QUALITY_SHARE := [0.35, 0.55, 1.0]

var host: Node3D
var zone: Node3D
var path_edge := 3.9
var strips: Array[MultiMeshInstance3D] = []
# Numéro de bande porté par chaque instance (UNSET = à semer).
var slots: Array[int] = []
# Semis de chaque bande (16 flottants par touffe), relu par les tests.
var sown: Array[PackedFloat32Array] = []
var material: ShaderMaterial

const UNSET := 1 << 30

var _patches := FastNoiseLite.new()
var _zone_index := -1
var _quality := -1
var _job := -1
var _job_slot := 0
var _job_index := 0
var _job_count := 0
var _low := INF
var _high := -INF
var _buffer := PackedFloat32Array()
var _rng := RandomNumberGenerator.new()

func setup(main_node: Node3D) -> void:
	host = main_node
	zone = host.zone
	name = "Meadow"
	path_edge = float(zone.get_script().get_script_constant_map().get("PATH_EDGE", path_edge))
	_patches.seed = 6021
	_patches.frequency = 0.09
	_patches.fractal_octaves = 2
	var mesh := Vegetation.build_turf()
	for i in range(STRIP_COUNT):
		var multimesh := MultiMesh.new()
		multimesh.transform_format = MultiMesh.TRANSFORM_3D
		multimesh.use_colors = true
		multimesh.mesh = mesh
		multimesh.instance_count = TUFTS
		multimesh.visible_instance_count = 0
		var strip := MultiMeshInstance3D.new()
		strip.name = "Turf_%d" % i
		strip.multimesh = multimesh
		strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		strip.set_meta("sown", 0)
		add_child(strip)
		strips.append(strip)
		slots.append(UNSET)
		sown.append(PackedFloat32Array())

func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or bool(zone.get("rebuilding")):
		return
	update(camera.global_position.z, BUDGET_US)

# Bandes à couvrir, de la plus proche à la plus lointaine.
func update(camera_z: float, budget_us: int) -> void:
	if _zone_index != int(zone.current_zone):
		_zone_index = int(zone.current_zone)
		_job = -1
		material = Vegetation.turf_material(_zone_index)
		for i in range(strips.size()):
			strips[i].material_override = material
			strips[i].multimesh.visible_instance_count = 0
			slots[i] = UNSET
		_quality = -1
	if _quality != int(host.quality_preset):
		_quality = int(host.quality_preset)
		# Même portée que les grandes touffes : au-delà, la bande n'est pas dessinée.
		var reach: float = PlantBudget.level(_quality).grass_reach
		PlantBudget.limit(material, reach, 1.0)
		for strip in strips:
			strip.visibility_range_end = reach + STRIP if reach > 0.0 else 0.0
			_show(strip)
	var started := Time.get_ticks_usec()
	var here := int(floor(-camera_z / STRIP))
	while Time.get_ticks_usec() - started < budget_us:
		if _job < 0 and not _next_job(here):
			return
		_sow_some()

func _next_job(here: int) -> bool:
	for slot in range(here - STRIPS_BEHIND, here + STRIPS_AHEAD + 1):
		if slots.has(slot):
			continue
		for i in range(slots.size()):
			if slots[i] < here - STRIPS_BEHIND or slots[i] > here + STRIPS_AHEAD:
				_job = i
				_job_slot = slot
				_job_index = 0
				_job_count = 0
				_low = INF
				_high = -INF
				_rng.seed = hash(Vector2i(slot, _zone_index))
				_buffer.resize(TUFTS * FLOATS)
				slots[i] = UNSET
				strips[i].multimesh.visible_instance_count = 0
				return true
	return false

func _sow_some() -> void:
	var density := float(Vegetation.palette(_zone_index).grass_density)
	for n in range(20):
		if _job_index >= TUFTS:
			_finish_job()
			return
		_job_index += 1
		var side := -1.0 if _job_index % 2 == 0 else 1.0
		var reach := pow(_rng.randf(), 1.35)
		var x := side * (path_edge + 0.05 + reach * REACH)
		var z := -(float(_job_slot) + _rng.randf()) * STRIP
		var size := _rng.randf_range(0.6, 1.25)
		var turn := _rng.randf_range(0.0, TAU)
		var keep := _rng.randf()
		# Nappes : l'herbe s'épaissit par endroits et laisse la terre ailleurs.
		var patch := _patches.get_noise_2d(x * 1.6, z)
		if keep > density * clampf(0.72 + patch * 1.7, 0.18, 1.0):
			continue
		size *= 1.0 + patch * 0.5
		# Bords de nappe plus verts et plus ras, cœur doré.
		var dry := clampf(0.5 + patch * 1.4 + (keep - 0.4) * 0.3, 0.0, 1.0)
		var tint := Color(0.8, 0.95, 0.72).lerp(Color(1.04, 0.98, 0.9), dry)
		var c := cos(turn) * size
		var s := sin(turn) * size
		var at := _job_count * FLOATS
		_buffer[at] = c
		_buffer[at + 1] = 0.0
		_buffer[at + 2] = s
		_buffer[at + 3] = x
		_buffer[at + 4] = 0.0
		_buffer[at + 5] = size * lerpf(0.75, 1.15, dry)
		_buffer[at + 6] = 0.0
		var ground := float(zone._terrain_height_at(x, z)) - 0.05
		_low = minf(_low, ground)
		_high = maxf(_high, ground)
		_buffer[at + 7] = ground
		_buffer[at + 8] = -s
		_buffer[at + 9] = 0.0
		_buffer[at + 10] = c
		_buffer[at + 11] = z
		_buffer[at + 12] = tint.r
		_buffer[at + 13] = tint.g
		_buffer[at + 14] = tint.b
		_buffer[at + 15] = 1.0
		_job_count += 1

func _finish_job() -> void:
	var strip := strips[_job]
	strip.multimesh.buffer = _buffer
	sown[_job] = _buffer.slice(0, _job_count * FLOATS)
	if _job_count == 0:
		_low = 0.0
		_high = 0.0
	strip.custom_aabb = AABB(Vector3(-path_edge - REACH - 1.0, _low - 1.0, -float(_job_slot + 1) * STRIP - 1.0), Vector3((path_edge + REACH + 1.0) * 2.0, maxf(0.0, _high - _low) + 3.0, STRIP + 2.0))
	strip.set_meta("sown", _job_count)
	slots[_job] = _job_slot
	_show(strip)
	_job = -1

func _show(strip: MultiMeshInstance3D) -> void:
	var share: float = QUALITY_SHARE[clampi(int(host.quality_preset), 0, 2)]
	strip.multimesh.visible_instance_count = int(float(strip.get_meta("sown")) * share)

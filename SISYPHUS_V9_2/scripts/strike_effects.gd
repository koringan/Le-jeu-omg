extends Node3D

# Effets des coups sur la pierre, au chantier : éclats, poussière, étincelles de la
# pioche, fissures qui s'étendent, morceaux qui se détachent et roulent, sons.
# Ne décide de rien : pass_site.gd compte les coups et appelle, au moment du contact :
#   hit(point, normale, outil, usure, bloc)   coup qui ne casse pas (usure de 0 à 1)
#   shatter(bloc, outil)                      le bloc cède ; à appeler AVANT queue_free()
#   settle(point)                             une pierre est posée au chantier
# Réserves fixes : rien n'est créé pendant le jeu, sauf la matière de fissures d'un bloc.

const WorldEffects = preload("res://scripts/world_effects.gd")
const CRACK_SHADER := preload("res://shaders/stone_cracks.gdshader")
const TerrainSurface = preload("res://scripts/terrain_surface.gd")
const ROCK_PHOTO := preload("res://assets/textures/Rock051_1K-JPG_Color.jpg")
const CRASH_SOUND := preload("res://assets/audio/rock_crash.ogg")

# Couleur moyenne (linéaire) de la photo de roche.
const ROCK_PHOTO_MEAN := Color(0.186, 0.176, 0.132)

# Mêmes noms que le signal hit(kind, point) de sisyphus_worker.gd.
const HANDS := "fists"
const PICKAXE := "pick"
const POOL := 3
const SAMPLE_RATE := 22050
# Morceaux qui roulent au sol : une seule réserve, dessinée en un appel.
const CHUNKS := 42
const CHUNKS_PER_BREAK := 14
const CHUNK_LIFE := 3.2
const CHUNK_SINK := 0.7
const GRAVITY := 9.8
# Part des particules par préréglage graphique (Faible, Équilibrée, Élevée).
const QUALITY_SHARE := [0.5, 0.8, 1.0]

# Par outil : éclats, vitesse des éclats, taille de la bouffée, étincelles.
const TOOLS := {
	HANDS: {"chips": 7, "speed": 2.0, "dust": 0.55, "sparks": false},
	PICKAXE: {"chips": 16, "speed": 4.2, "dust": 0.8, "sparks": true},
}

# Formes déjà calculées, par maillage de bloc.
static var _shapes := {}

var host: Node
var bursts: Array[Node3D] = []
var chunks: MultiMeshInstance3D
var players: Array[AudioStreamPlayer] = []
var sounds := {}
# Un dictionnaire par morceau vivant : at, speed, spin, basis, size, age, floor.
var flying: Array[Dictionary] = []

var _next_burst := 0
var _next_player := 0
var _quality := -1
var _rng := RandomNumberGenerator.new()

func setup(main_node: Node) -> void:
	host = main_node
	name = "StrikeEffects"
	_rng.seed = 5077
	var stone := WorldEffects._build_chip()
	for i in range(POOL):
		bursts.append(_build_burst(stone, i))
	_build_chunks()
	for i in range(3):
		var player := AudioStreamPlayer.new()
		add_child(player)
		players.append(player)
	sounds = {HANDS: _knock(0.16, 84.0, 0.0), PICKAXE: _knock(0.2, 150.0, 1.0)}

# --- Appels du chantier -----------------------------------------------------

# Point du bloc que touche une main (ou un fer) venue de `from`, à hauteur de `from`
# si le bloc y monte. La forme réelle de la roche, pas sa boîte.
static func contact_point(block: MeshInstance3D, from: Vector3) -> Vector3:
	var bounds := block.global_transform * block.get_aabb()
	var aim := bounds.get_center()
	aim.y = clampf(from.y, bounds.position.y + bounds.size.y * 0.35, bounds.position.y + bounds.size.y * 0.75)
	if not _shapes.has(block.mesh):
		_shapes[block.mesh] = block.mesh.generate_triangle_mesh()
	var shape: TriangleMesh = _shapes[block.mesh]
	var inverse := block.global_transform.affine_inverse()
	var start := inverse * Vector3(from.x, aim.y, from.z)
	var touch := shape.intersect_ray(start, (inverse * aim - start).normalized()) if shape != null else {}
	return block.global_transform * (touch.position as Vector3) if not touch.is_empty() else aim

func hit(at: Vector3, normal: Vector3, tool: String, wear: float, block: GeometryInstance3D = null) -> void:
	var style := _style(tool)
	_puff(at, normal, float(style.dust), int(style.chips), float(style.speed), bool(style.sparks))
	_play(sounds[tool if sounds.has(tool) else HANDS], _rng.randf_range(0.92, 1.1), 0.0)
	if is_instance_valid(block):
		_crack(block, at, wear)

func shatter(block: GeometryInstance3D, tool: String) -> void:
	if not is_instance_valid(block):
		return
	var style := _style(tool)
	var bounds := block.global_transform * block.get_aabb()
	var center := bounds.get_center()
	_puff(center, Vector3.UP, 1.7, int(style.chips) + 10, float(style.speed) + 0.8, bool(style.sparks))
	_scatter(bounds)
	_play(sounds[tool if sounds.has(tool) else HANDS], 0.85, 0.0)
	_play(CRASH_SOUND, _rng.randf_range(1.25, 1.45), -5.0)

func settle(at: Vector3) -> void:
	_puff(at, Vector3.UP, 0.4, 0, 0.0, false)
	_play(sounds[HANDS], 0.7, -5.0)

static func _style(tool: String) -> Dictionary:
	return TOOLS.get(tool, TOOLS[HANDS])

# --- Fissures ---------------------------------------------------------------

func _crack(block: GeometryInstance3D, at: Vector3, wear: float) -> void:
	var material := block.material_overlay as ShaderMaterial
	if material == null or material.shader != CRACK_SHADER:
		material = ShaderMaterial.new()
		material.shader = CRACK_SHADER
		var size := block.global_basis.get_scale()
		material.set_shader_parameter("block_scale", size)
		material.set_shader_parameter("hit_at", block.to_local(at) * size)
		material.set_shader_parameter("seed", _rng.randf_range(0.0, 40.0))
		block.material_overlay = material
	material.set_shader_parameter("damage", clampf(wear, 0.0, 1.0))

# --- Bouffées ---------------------------------------------------------------

func _build_burst(stone: ArrayMesh, index: int) -> Node3D:
	var burst := Node3D.new()
	burst.name = "Strike_%d" % index
	add_child(burst)
	var dust := CPUParticles3D.new()
	dust.name = "Dust"
	WorldEffects._style_dust(dust, 0.75, 0.8, 0.35, 1.7)
	dust.amount = 12
	dust.lifetime = 1.1
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	dust.spread = 65.0
	dust.initial_velocity_min = 0.5
	dust.initial_velocity_max = 1.7
	dust.damping_min = 1.4
	dust.damping_max = 2.4
	dust.gravity = Vector3(0.1, -0.2, 0.0)
	var chips := CPUParticles3D.new()
	chips.name = "Chips"
	chips.mesh = stone
	var rock := StandardMaterial3D.new()
	rock.roughness = 0.95
	rock.vertex_color_use_as_albedo = true
	rock.vertex_color_is_srgb = true
	chips.material_override = rock
	chips.local_coords = false
	chips.amount = 24
	chips.lifetime = 0.85
	chips.particle_flag_align_y = true
	chips.scale_amount_min = 0.02
	chips.scale_amount_max = 0.06
	chips.scale_amount_curve = _hold_then_vanish()
	chips.spread = 48.0
	chips.gravity = Vector3(0.0, -GRAVITY, 0.0)
	chips.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sparks := CPUParticles3D.new()
	sparks.name = "Sparks"
	sparks.mesh = _spark_mesh()
	sparks.local_coords = false
	sparks.amount = 12
	sparks.lifetime = 0.28
	sparks.particle_flag_align_y = true
	sparks.spread = 55.0
	sparks.initial_velocity_min = 2.5
	sparks.initial_velocity_max = 6.0
	sparks.gravity = Vector3(0.0, -GRAVITY, 0.0)
	sparks.scale_amount_curve = _hold_then_vanish()
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for particles in [dust, chips, sparks]:
		particles.one_shot = true
		# Toutes nées à la même image : Godot dessine en noir, à l'origine de l'émetteur,
		# une particule qui n'est pas encore née.
		particles.explosiveness = 1.0
		particles.emitting = false
		burst.add_child(particles)
	return burst

static func _hold_then_vanish() -> Curve:
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(0.7, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	return curve

# Trait incandescent, aligné sur sa course : deux lames croisées.
static func _spark_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in [Vector3.RIGHT, Vector3.BACK]:
		for p in [Vector3(0.0, 0.09, 0.0), side * 0.006, Vector3(0.0, -0.05, 0.0), Vector3(0.0, 0.09, 0.0), Vector3(0.0, -0.05, 0.0), side * -0.006]:
			st.add_vertex(p)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow.albedo_color = Color(1.0, 0.72, 0.32)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.55, 0.18)
	glow.emission_energy_multiplier = 2.5
	st.set_material(glow)
	return st.commit()

func _puff(at: Vector3, normal: Vector3, size: float, chip_count: int, speed: float, spark: bool) -> void:
	_apply_quality()
	var burst := bursts[_next_burst]
	_next_burst = (_next_burst + 1) % bursts.size()
	burst.global_position = at
	var away := (normal + Vector3.UP * 0.55).normalized()
	var tint := _stone_color()
	var dust := burst.get_node("Dust") as CPUParticles3D
	dust.color = tint.lightened(0.15)
	dust.direction = away
	dust.emission_sphere_radius = 0.12 + 0.2 * size
	dust.scale_amount_min = 0.5 * size
	dust.scale_amount_max = 1.1 * size
	dust.restart()
	var chips := burst.get_node("Chips") as CPUParticles3D
	chips.emitting = false
	if chip_count > 0:
		chips.color = tint
		chips.direction = away
		chips.amount = maxi(3, int(float(chip_count) * _share()))
		chips.initial_velocity_min = speed * 0.45
		chips.initial_velocity_max = speed
		chips.restart()
	var sparks := burst.get_node("Sparks") as CPUParticles3D
	sparks.emitting = false
	if spark:
		sparks.direction = away
		sparks.restart()

func _share() -> float:
	return QUALITY_SHARE[clampi(int(host.quality_preset), 0, 2)]

func _apply_quality() -> void:
	var quality := int(host.quality_preset)
	if quality == _quality:
		return
	_quality = quality
	for burst in bursts:
		(burst.get_node("Dust") as CPUParticles3D).amount = int(12.0 * _share())
		(burst.get_node("Sparks") as CPUParticles3D).amount = int(12.0 * _share())

func _stone_color() -> Color:
	return WorldEffects.DUST_COLORS[clampi(int(host.zone.current_zone), 0, WorldEffects.DUST_COLORS.size() - 1)]

# --- Morceaux ---------------------------------------------------------------

func _build_chunks() -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = _chunk_mesh()
	multimesh.instance_count = CHUNKS
	multimesh.visible_instance_count = 0
	chunks = MultiMeshInstance3D.new()
	chunks.name = "RockChunks"
	chunks.multimesh = multimesh
	chunks.visible = false
	add_child(chunks)
	set_process(false)

# Moellon taillé par la casse : un cube aux coins inégaux, arêtes franches.
func _chunk_mesh() -> ArrayMesh:
	var corners: Array[Vector3] = []
	for i in range(8):
		var corner := Vector3(-0.5 if i & 1 == 0 else 0.5, -0.5 if i & 2 == 0 else 0.5, -0.5 if i & 4 == 0 else 0.5)
		corners.append(corner * Vector3(_rng.randf_range(0.6, 1.1), _rng.randf_range(0.5, 0.95), _rng.randf_range(0.6, 1.1)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
		for triple in [[0, 1, 2], [0, 2, 3]]:
			var points: Array[Vector3] = [corners[face[triple[0]]], corners[face[triple[1]]], corners[face[triple[2]]]]
			var normal := (points[1] - points[0]).cross(points[2] - points[0]).normalized()
			# Godot : faces visibles dans le sens horaire.
			if normal.dot(points[0] + points[1] + points[2]) > 0.0:
				points.reverse()
			else:
				normal = -normal
			var across := normal.cross(Vector3.UP if absf(normal.y) < 0.9 else Vector3.RIGHT).normalized()
			var up := normal.cross(across)
			for p in points:
				st.set_normal(normal)
				st.set_uv(Vector2(p.dot(across), p.dot(up)) * 0.6)
				st.add_vertex(p)
	st.generate_tangents()
	return st.commit()

# Roche fraîche du biome. La matière d'un bloc scanné ne convient pas : sa photo est
# dépliée sur sa propre forme et tacherait les morceaux de noir.
func _tint_chunks() -> void:
	var material := chunks.material_override as StandardMaterial3D
	if material == null:
		material = StandardMaterial3D.new()
		material.albedo_texture = ROCK_PHOTO
		material.roughness = 0.95
		material.metallic_specular = 0.2
		chunks.material_override = material
	var zone_index := clampi(int(host.zone.current_zone), 0, TerrainSurface.BIOME_SURFACES.size() - 1)
	# La photo est sombre : la teinte la ramène au calcaire du biome.
	var rock := (TerrainSurface.BIOME_SURFACES[zone_index].rock as Color).srgb_to_linear() / ROCK_PHOTO_MEAN
	rock.a = 1.0
	material.albedo_color = rock.linear_to_srgb()

func _scatter(bounds: AABB) -> void:
	_tint_chunks()
	var center := bounds.get_center()
	var count := maxi(6, int(float(CHUNKS_PER_BREAK) * _share()))
	while flying.size() + count > CHUNKS:
		flying.pop_front()
	for i in range(count):
		var spot := bounds.position + bounds.size * Vector3(_rng.randf(), _rng.randf_range(0.2, 0.95), _rng.randf())
		var push := (spot - center) * Vector3(1.0, 0.0, 1.0)
		var velocity := push.normalized() * _rng.randf_range(0.6, 2.0) + Vector3.UP * _rng.randf_range(0.8, 2.6)
		var size := bounds.size.length() * _rng.randf_range(0.07, 0.17)
		var axis := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-0.4, 0.4), _rng.randf_range(-1.0, 1.0)).normalized()
		flying.append({"at": spot, "speed": velocity, "spin": axis * _rng.randf_range(3.0, 9.0),
			"basis": Basis(axis, _rng.randf_range(0.0, TAU)), "size": size, "age": _rng.randf_range(0.0, 0.5)})
	chunks.visible = true
	chunks.custom_aabb = bounds.grow(6.0)
	set_process(true)
	_draw_chunks()

func _process(delta: float) -> void:
	if bool(host.game_paused):
		return
	var step := minf(delta, 0.05)
	for i in range(flying.size() - 1, -1, -1):
		var chunk := flying[i]
		chunk.age = float(chunk.age) + step
		if float(chunk.age) >= CHUNK_LIFE:
			flying.remove_at(i)
			continue
		_move(chunk, step)
	if flying.is_empty():
		chunks.visible = false
		set_process(false)
	_draw_chunks()

func _move(chunk: Dictionary, step: float) -> void:
	var speed: Vector3 = chunk.speed
	var at: Vector3 = chunk.at
	speed.y -= GRAVITY * step
	at += speed * step
	var ground := float(host._surface_y(at.z)) + float(chunk.size) * 0.3
	if at.y <= ground:
		at.y = ground
		# Rebond mou, puis roulade courte vers le bas de la pente (+z).
		speed.y = -speed.y * 0.28 if speed.y < -0.9 else 0.0
		var grip := exp(-step * 5.0)
		speed.x *= grip
		speed.z = speed.z * grip + 0.6 * step
		chunk.spin = (chunk.spin as Vector3) * grip
	var turn := (chunk.spin as Vector3) * step
	if turn.length() > 0.0001:
		chunk.basis = Basis(turn.normalized(), turn.length()) * (chunk.basis as Basis)
	chunk.speed = speed
	chunk.at = at

func _draw_chunks() -> void:
	var multimesh := chunks.multimesh
	multimesh.visible_instance_count = flying.size()
	for i in range(flying.size()):
		var chunk := flying[i]
		# En fin de vie, le morceau rapetisse au lieu de disparaître d'un coup.
		var left := clampf((CHUNK_LIFE - float(chunk.age)) / CHUNK_SINK, 0.02, 1.0)
		multimesh.set_instance_transform(i, Transform3D((chunk.basis as Basis).scaled(Vector3.ONE * float(chunk.size) * left), chunk.at))

# --- Sons -------------------------------------------------------------------

func _play(stream: AudioStream, pitch: float, offset_db: float) -> void:
	var volume := float(host.push_feedback.base_volume_db)
	if volume <= -79.0:
		return
	var player := players[_next_player]
	_next_player = (_next_player + 1) % players.size()
	player.stream = stream
	player.volume_db = volume + offset_db
	player.pitch_scale = pitch
	player.play()

func _exit_tree() -> void:
	for player in players:
		player.stop()
		player.stream = null
	_shapes.clear()

# Coup sourd sur la pierre ; `ring` ajoute l'attaque et le tintement du fer.
func _knock(duration: float, frequency: float, ring: float) -> AudioStreamWAV:
	var count := int(duration * SAMPLE_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var grit := 0.0
	for i in range(count):
		var t := float(i) / SAMPLE_RATE
		grit = lerpf(grit, _rng.randf_range(-1.0, 1.0), 0.35 + 0.4 * ring)
		var value := sin(TAU * frequency * t * (1.0 - t)) * exp(-t * 34.0) * 0.7
		value += grit * exp(-t * (46.0 + 30.0 * ring)) * (0.55 + 0.35 * ring)
		value += ring * (sin(TAU * 2350.0 * t) + 0.6 * sin(TAU * 3910.0 * t)) * exp(-t * 28.0) * 0.16
		value *= minf(1.0, float(count - i) / 200.0)
		data.encode_s16(i * 2, int(clampf(value, -1.0, 1.0) * 26000.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.data = data
	return stream

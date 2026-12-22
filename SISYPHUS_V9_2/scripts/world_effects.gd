extends Node3D

# Effets vivants du décor et de la poussée (DA « Une journée d'Hellade ») :
# - poussière du rocher : des volutes éclairées qui gonflent et retombent derrière
#   lui, et des éclats de pierre chassés par son poids ;
# - impacts : une couronne de poussière et des éclats à chaque rebond de la chute
#   et à l'arrivée au pied de la montagne ;
# - feuilles au vent (cendres dans la zone brûlée, pétales au Seuil des Dieux) ;
# - nappes de brume couchées dans la vallée, jamais sur le chemin ;
# - rayons de soleil rasants en travers du chemin, éteints la nuit.
# Lecture seule de l'état du jeu ; rien n'entre dans la sauvegarde.

const PushFeedback = preload("res://scripts/push_feedback.gd")
const DUST_TEXTURE := preload("res://assets/textures/fx_dust.png")
const LEAF_SHADER := preload("res://shaders/wind_leaf.gdshader")
const MIST_SHADER := preload("res://shaders/valley_mist.gdshader")
const SHAFT_SHADER := preload("res://shaders/sun_shaft.gdshader")

const BURST_POOL := 4
const LIGHT_HZ := 10.0
const SHAFT_COUNT := 7
const SHAFT_SPACING := 11.0
const SHAFT_STRENGTH := 0.5
# Budget par préréglage (Faible, Équilibrée, Élevée) : les grandes surfaces
# transparentes coûtent le plus. Un rayon sur `shaft_step` est dessiné (0 = aucun).
const LEVELS := [
	{"mists": 1, "shaft_step": 0, "air": false, "burst_dust": 10, "burst_chips": 10},
	{"mists": 1, "shaft_step": 2, "air": true, "burst_dust": 16, "burst_chips": 16},
	{"mists": 2, "shaft_step": 1, "air": true, "burst_dust": 26, "burst_chips": 22},
]
const MIST_LAYERS := [
	{"drop": 24.0, "size": Vector2(130.0, 330.0), "x": -98.0, "strength": 0.42},
	{"drop": 36.0, "size": Vector2(120.0, 330.0), "x": -92.0, "strength": 0.6},
]
# Deux teintes de particules portées par le vent, par zone.
const DRIFT_COLORS := [
	[Color("8f9a78"), Color("b99a5c")],
	[Color("7d8458"), Color("a8793f")],
	[Color("4a4240"), Color("8d7f78")],
	[Color("efe9e2"), Color("cfd4e2")],
]
# Grains de lumière en suspension, par zone (braises au-dessus de la cendre).
const MOTE_COLORS := [Color("f0d8a8"), Color("e6d3a0"), Color("ff9a64"), Color("dce8f4")]
# Terre soulevée par le rocher, par zone.
const DUST_COLORS := [Color("cdb18a"), Color("bfa88a"), Color("8f7b72"), Color("b9b6b4")]

var host: Node3D
var pebbles: CPUParticles3D
var drift: CPUParticles3D
var bursts: Array[Node3D] = []
var mists: Array[MeshInstance3D] = []
var shafts: Array[MeshInstance3D] = []
var motes: CPUParticles3D
var next_burst := 0
# 1 en plein jour, 0 en pleine nuit : le cycle jour-nuit peut le piloter (set_light).
var day := 1.0

# Le repli Compatibility additionne les couleurs déjà en sRGB : deux fois plus vif.
var _shaft_gain := 0.5 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 1.0
var _first_shaft := -999999
var _light_timer := 0.0
var _zone_index := -1
var _quality := -1
var _stone_mesh: ArrayMesh
var _stone_material: StandardMaterial3D

func setup(main_node: Node3D) -> void:
	host = main_node
	name = "WorldEffects"
	_stone_mesh = _build_chip()
	_stone_material = StandardMaterial3D.new()
	_stone_material.roughness = 0.95
	_stone_material.vertex_color_use_as_albedo = true
	_stone_material.vertex_color_is_srgb = true
	_tune_push_dust()
	_build_pebbles()
	_build_bursts()
	_build_drift()
	_build_motes()
	_build_mist()
	_build_shafts()
	if host.has_signal("fall_bounce"):
		host.connect("fall_bounce", _on_fall_bounce)

# --- Matières ---------------------------------------------------------------

# Volute de poussière éclairée, fondue au contact du sol (plus de coupe nette).
static func dust_mesh(size: float) -> QuadMesh:
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.billboard_keep_scale = true
	material.particles_anim_h_frames = 2
	material.particles_anim_v_frames = 2
	material.particles_anim_loop = false
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.albedo_texture = DUST_TEXTURE
	material.roughness = 1.0
	material.metallic_specular = 0.0
	material.backlight_enabled = true
	material.backlight = Color(0.42, 0.41, 0.39)
	material.disable_receive_shadows = true
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	material.proximity_fade_enabled = true
	material.proximity_fade_distance = 0.22
	var mesh := QuadMesh.new()
	mesh.size = Vector2(size, size)
	mesh.material = material
	return mesh

# Éclat de pierre : octaèdre irrégulier à facettes.
static func _build_chip() -> ArrayMesh:
	var points := [Vector3(1.0, 0.1, 0.2), Vector3(-0.9, -0.1, 0.1), Vector3(0.1, 0.7, -0.1), Vector3(-0.1, -0.6, 0.15), Vector3(0.2, 0.1, 0.8), Vector3(-0.15, 0.05, -0.85)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face in [[0, 2, 4], [4, 2, 1], [1, 2, 5], [5, 2, 0], [4, 3, 0], [1, 3, 4], [5, 3, 1], [0, 3, 5]]:
		var a: Vector3 = points[face[0]]
		var b: Vector3 = points[face[1]]
		var c: Vector3 = points[face[2]]
		var normal := (b - a).cross(c - a).normalized()
		if normal.dot(a + b + c) < 0.0:
			normal = -normal
		else:
			# Godot : faces visibles dans le sens horaire.
			var swap := b
			b = c
			c = swap
		for p in [a, b, c]:
			st.set_normal(normal)
			st.add_vertex(p)
	return st.commit()

static func _swell(from: float, to: float) -> Curve:
	var curve := Curve.new()
	curve.max_value = maxf(from, to)
	curve.add_point(Vector2(0.0, from))
	curve.add_point(Vector2(0.35, lerpf(from, to, 0.65)))
	curve.add_point(Vector2(1.0, to))
	return curve

static func _fade(alpha: float) -> Gradient:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.12, 0.45, 1.0])
	ramp.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, alpha), Color(1, 1, 1, alpha * 0.55), Color(1, 1, 1, 0)])
	return ramp

static func _style_dust(particles: CPUParticles3D, size: float, alpha: float, from: float, to: float) -> void:
	particles.mesh = dust_mesh(size)
	particles.color_ramp = _fade(alpha)
	particles.scale_amount_curve = _swell(from, to)
	particles.angle_min = -180.0
	particles.angle_max = 180.0
	particles.angular_velocity_min = -22.0
	particles.angular_velocity_max = 22.0
	particles.anim_offset_min = 0.0
	particles.anim_offset_max = 1.0
	particles.local_coords = false
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# Godot dessine une particule qui n'est pas encore née à l'origine de l'émetteur, en
# noir opaque : un disque noir flottait en l'air ou sous le rocher pendant toute la
# première durée de vie. Un émetteur continu démarre donc avec une vie d'avance ;
# une bouffée (one_shot) lâche tout à la même image (explosiveness = 1).
static func no_unborn(particles: CPUParticles3D) -> void:
	particles.preprocess = particles.lifetime

func _style_chips(particles: CPUParticles3D, size: float) -> void:
	particles.mesh = _stone_mesh
	particles.material_override = _stone_material
	particles.scale_amount_min = size * 0.4
	particles.scale_amount_max = size
	particles.gravity = Vector3(0.0, -9.0, 0.0)
	particles.local_coords = false
	particles.particle_flag_align_y = true
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# --- Rocher -----------------------------------------------------------------

# main.gd garde la main sur le nombre, la couleur et le déclenchement.
func _tune_push_dust() -> void:
	var dust: CPUParticles3D = host.dust_particles
	if not is_instance_valid(dust):
		return
	_style_dust(dust, 1.0, 0.75, 0.4, 1.6)
	dust.lifetime = 1.5
	no_unborn(dust)
	dust.position = Vector3(0.0, -0.62, 0.7)
	dust.emission_box_extents = Vector3(0.85, 0.04, 0.45)
	dust.direction = Vector3(0.0, 0.6, 1.0)
	dust.spread = 55.0
	dust.gravity = Vector3(0.12, 0.12, 0.1)
	dust.initial_velocity_min = 0.25
	dust.initial_velocity_max = 0.9
	dust.damping_min = 0.5
	dust.damping_max = 0.9
	dust.scale_amount_min = 0.55
	dust.scale_amount_max = 1.0

func _build_pebbles() -> void:
	pebbles = CPUParticles3D.new()
	pebbles.name = "RolledPebbles"
	_style_chips(pebbles, 0.07)
	pebbles.amount = 9
	pebbles.lifetime = 0.55
	no_unborn(pebbles)
	pebbles.emitting = false
	pebbles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	pebbles.emission_box_extents = Vector3(0.7, 0.02, 0.5)
	pebbles.position = Vector3(0.0, -0.9, 0.2)
	pebbles.direction = Vector3(0.0, 1.0, 0.7)
	pebbles.spread = 58.0
	pebbles.initial_velocity_min = 0.8
	pebbles.initial_velocity_max = 2.1
	host.boulder.add_child(pebbles)

func _build_bursts() -> void:
	for i in range(BURST_POOL):
		var burst := Node3D.new()
		burst.name = "ImpactBurst_%d" % i
		var dust := CPUParticles3D.new()
		dust.name = "Dust"
		_style_dust(dust, 1.5, 0.85, 0.4, 2.2)
		dust.amount = 26
		dust.lifetime = 2.2
		dust.one_shot = true
		dust.explosiveness = 1.0
		dust.emitting = false
		dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		dust.emission_ring_axis = Vector3.UP
		dust.emission_ring_radius = 1.2
		dust.emission_ring_inner_radius = 0.5
		dust.emission_ring_height = 0.1
		dust.direction = Vector3.UP
		dust.spread = 85.0
		dust.radial_accel_min = 2.0
		dust.radial_accel_max = 5.0
		dust.damping_min = 2.2
		dust.damping_max = 3.4
		dust.gravity = Vector3(0.0, -0.25, 0.0)
		dust.initial_velocity_min = 1.2
		dust.initial_velocity_max = 3.4
		burst.add_child(dust)
		var chips := CPUParticles3D.new()
		chips.name = "Chips"
		_style_chips(chips, 0.085)
		chips.amount = 22
		chips.lifetime = 1.0
		chips.one_shot = true
		chips.explosiveness = 1.0
		chips.emitting = false
		chips.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		chips.emission_sphere_radius = 0.6
		chips.direction = Vector3.UP
		chips.spread = 62.0
		chips.initial_velocity_min = 2.5
		chips.initial_velocity_max = 6.0
		burst.add_child(chips)
		add_child(burst)
		bursts.append(burst)

func _on_fall_bounce(_index: int, _time: float) -> void:
	impact(host.boulder.global_position - Vector3(0.0, 0.95, 0.0), 0.7)

# Couronne de poussière et éclats au point de choc ; strength de 0,3 à 1,5.
func impact(at: Vector3, strength: float) -> void:
	if bursts.is_empty():
		return
	var burst := bursts[next_burst]
	next_burst = (next_burst + 1) % bursts.size()
	burst.global_position = at + Vector3(0.0, 0.12, 0.0)
	for child in burst.get_children():
		var particles := child as CPUParticles3D
		particles.color = _dust_color() if particles.name == "Dust" else _dust_color().darkened(0.25)
		particles.speed_scale = lerpf(1.15, 0.9, clampf(strength, 0.0, 1.0))
		if particles.name == "Dust":
			particles.scale_amount_min = 0.5 * strength
			particles.scale_amount_max = 1.15 * strength
		particles.restart()

func _dust_color() -> Color:
	return DUST_COLORS[clampi(int(host.zone.current_zone), 0, DUST_COLORS.size() - 1)]

# --- Air --------------------------------------------------------------------

func _build_drift() -> void:
	drift = CPUParticles3D.new()
	drift.name = "WindborneLeaves"
	# Losange plié le long de la nervure.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for half in [-1.0, 1.0]:
		st.set_normal(Vector3(-half * 0.4, 0.0, 1.0).normalized())
		for p in [Vector3(0.0, -1.0, 0.0), Vector3(half * 0.34, 0.0, 0.14), Vector3(0.0, 1.0, 0.0)]:
			st.add_vertex(p * 0.075)
	drift.mesh = st.commit()
	var material := ShaderMaterial.new()
	material.shader = LEAF_SHADER
	drift.material_override = material
	drift.amount = 26
	drift.lifetime = 7.0
	no_unborn(drift)
	drift.local_coords = false
	drift.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	drift.emission_box_extents = Vector3(9.0, 2.6, 11.0)
	drift.direction = Vector3(-1.0, 0.05, 0.35)
	drift.spread = 24.0
	drift.gravity = Vector3(-0.1, -0.22, 0.05)
	drift.initial_velocity_min = 0.7
	drift.initial_velocity_max = 1.9
	drift.scale_amount_min = 0.55
	drift.scale_amount_max = 1.1
	drift.scale_amount_curve = _swell(0.0, 1.0)
	drift.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drift)

# Poussières dorées dans la lumière.
func _build_motes() -> void:
	motes = CPUParticles3D.new()
	motes.name = "SunMotes"
	motes.mesh = PushFeedback.soft_puff_mesh(0.05, Color.WHITE)
	motes.color_ramp = PushFeedback.fade_ramp(Color.WHITE, 0.6)
	motes.amount = 30
	motes.lifetime = 7.5
	no_unborn(motes)
	motes.local_coords = false
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(7.0, 2.6, 9.0)
	motes.direction = Vector3.UP
	motes.spread = 180.0
	motes.gravity = Vector3(0.0, 0.03, 0.0)
	motes.initial_velocity_min = 0.04
	motes.initial_velocity_max = 0.24
	motes.scale_amount_min = 0.4
	motes.scale_amount_max = 1.1
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(motes)

# 1 en plein jour, 0 en pleine nuit.
func set_light(value: float) -> void:
	day = clampf(value, 0.0, 1.0)

func _build_mist() -> void:
	for i in range(MIST_LAYERS.size()):
		var layer: Dictionary = MIST_LAYERS[i]
		var size: Vector2 = layer.size
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for corner in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_normal(Vector3.UP)
			st.set_uv(corner)
			st.add_vertex(Vector3((corner.x - 0.5) * size.x, 0.0, (corner.y - 0.5) * size.y))
		var material := ShaderMaterial.new()
		material.shader = MIST_SHADER
		material.set_shader_parameter("seed", float(i) * 7.3)
		var mist := MeshInstance3D.new()
		mist.name = "ValleyMist_%d" % i
		mist.mesh = st.commit()
		mist.material_override = material
		mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mist)
		mists.append(mist)

func _build_shafts() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for corner in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		st.set_normal(Vector3.BACK)
		st.set_uv(corner)
		st.add_vertex(Vector3(corner.x - 0.5, 0.5 - corner.y, 0.0))
	var mesh := st.commit()
	# Le sommet est déplacé par le shader : boîte élargie dans tous les sens.
	mesh.custom_aabb = AABB(Vector3(-3.0, -1.0, -20.0), Vector3(6.0, 2.0, 40.0))
	for i in range(SHAFT_COUNT):
		var material := ShaderMaterial.new()
		material.shader = SHAFT_SHADER
		var shaft := MeshInstance3D.new()
		shaft.name = "SunShaft_%d" % i
		shaft.mesh = mesh
		shaft.material_override = material
		shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(shaft)
		shafts.append(shaft)

func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var zone_index := clampi(int(host.zone.current_zone), 0, DRIFT_COLORS.size() - 1)
	if zone_index != _zone_index:
		_zone_index = zone_index
		var leaf := drift.material_override as ShaderMaterial
		leaf.set_shader_parameter("color_a", DRIFT_COLORS[zone_index][0])
		leaf.set_shader_parameter("color_b", DRIFT_COLORS[zone_index][1])
		motes.color = MOTE_COLORS[zone_index]
		motes.gravity = Vector3(0.0, 0.35, 0.0) if zone_index == 2 else Vector3(0.0, 0.03, 0.0)
		pebbles.color = _dust_color().darkened(0.25)
	var quality := int(host.quality_preset)
	if quality != _quality:
		_quality = quality
		var budget: Dictionary = LEVELS[clampi(quality, 0, 2)]
		# main.gd vient de changer le nombre de volutes : repartir sans grain en attente.
		if host.dust_particles.emitting:
			host.dust_particles.restart()
		drift.visible = budget.air
		motes.visible = budget.air
		for i in range(mists.size()):
			mists[i].visible = i < int(budget.mists)
		for burst in bursts:
			(burst.get_node("Dust") as CPUParticles3D).amount = budget.burst_dust
			(burst.get_node("Chips") as CPUParticles3D).amount = budget.burst_chips
		# Rayons replacés, donc triés à nouveau, par place_air() juste après.
		_first_shaft = -999999
	var rolling: bool = host.ascent_phase == "climb" and float(host.physical_speed) > 0.05 and not host.game_paused
	if pebbles.emitting != rolling:
		pebbles.emitting = rolling
	place_air(camera.global_position)
	_light_timer -= delta
	if _light_timer <= 0.0:
		_light_timer = 1.0 / LIGHT_HZ
		tint_air()

# Brume, feuilles et rayons suivent la caméra ; les rayons gardent une place fixe
# le long du chemin (ils défilent avec le décor).
func place_air(camera_at: Vector3) -> void:
	var ground := float(host.zone._surface_height(camera_at.z))
	drift.global_position = Vector3(2.0, ground + 2.4, camera_at.z - 11.0)
	motes.global_position = Vector3(0.0, ground + 2.8, camera_at.z - 10.0)
	for i in range(mists.size()):
		var layer: Dictionary = MIST_LAYERS[i]
		mists[i].global_position = Vector3(float(layer.x), ground - float(layer.drop), camera_at.z - 95.0)
	var first := int(floor(-camera_at.z / SHAFT_SPACING)) + 1
	if first != _first_shaft:
		_first_shaft = first
		var step := int(LEVELS[clampi(int(host.quality_preset), 0, 2)].shaft_step)
		for i in range(shafts.size()):
			var slot := first + i
			var shaft := shafts[posmod(slot, shafts.size())]
			shaft.visible = step > 0 and posmod(slot, step) == 0
			var wobble := sin(float(slot) * 12.9898) * 0.5 + 0.5
			var z := -(float(slot) + 0.6 * wobble) * SHAFT_SPACING
			shaft.global_position = Vector3(lerpf(-5.0, 7.0, fposmod(float(slot) * 0.618, 1.0)), float(host.zone._surface_height(z)) + 4.5, z)
			shaft.scale = Vector3(lerpf(2.2, 4.6, wobble), 20.0, 1.0)
			(shaft.material_override as ShaderMaterial).set_shader_parameter("seed", wobble * 9.0)

# Couleurs de l'heure : relues LIGHT_HZ fois par seconde, la lumière change lentement.
func tint_air() -> void:
	var env: Environment = host.world_environment
	var light := (env.fog_light_color as Color).lightened(0.12)
	for i in range(mists.size()):
		var material := mists[i].material_override as ShaderMaterial
		material.set_shader_parameter("mist_color", light)
		material.set_shader_parameter("strength", float(MIST_LAYERS[i].strength) * lerpf(1.25, 1.0, day))
	var sun: DirectionalLight3D = host.sun_light
	var travel := -sun.global_transform.basis.z
	var strength := SHAFT_STRENGTH * _shaft_gain * day * clampf(sun.light_energy / 2.0, 0.0, 1.0)
	for shaft in shafts:
		var material := shaft.material_override as ShaderMaterial
		material.set_shader_parameter("sun_travel", travel)
		material.set_shader_parameter("shaft_color", sun.light_color)
		material.set_shader_parameter("strength", strength)

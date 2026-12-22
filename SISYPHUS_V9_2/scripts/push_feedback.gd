extends Node

# V15.3 — Sensation de poussée.
# Regroupe les retours de la poussée active sans toucher à l'économie :
# - son : roulement continu du rocher, pas, souffle d'effort, impact de départ,
#   glissade d'épuisement et rugissement du Sursaut héroïque (sons synthétisés) ;
# - rocher : roulis visuel proportionnel à la distance, tremblement de résistance
#   au démarrage, à-coups de glissade ;
# - Sisyphe : tête qui plonge dans l'effort, bras qui tremblent quand l'endurance
#   chute, respiration haletante au repos, affaissement à l'épuisement ;
# - caméra : légère poussée vers l'avant, vibration liée à l'élan, à-coups.
# Les sons sont générés procéduralement : à remplacer par de vrais échantillons.

# V15.29 : rocher visuel ×1,35 (rayon 1,28) sur la sphère physique de 0,95 ;
# le pivot visuel est relevé pour que la pierre touche le sol et roule sur son centre.
const Meadow = preload("res://scripts/meadow.gd")
const WorldEffects = preload("res://scripts/world_effects.gd")
const PlantBudget = preload("res://scripts/plant_budget.gd")

const BOULDER_RADIUS := 1.28
const BOULDER_VISUAL_LIFT := 0.33
const SAMPLE_RATE := 22050

var host: Node3D
var boulder: RigidBody3D
var boulder_visual: Node3D
var head_pivot: Node3D
var sweat_particles: CPUParticles3D
var step_dust: CPUParticles3D
var effects: Node3D

var roll_player: AudioStreamPlayer
var body_player: AudioStreamPlayer
var step_player: AudioStreamPlayer
var impact_player: AudioStreamPlayer
var roll_stream: AudioStreamWAV
var step_streams: Array[AudioStreamWAV] = []
var grunt_streams: Array[AudioStreamWAV] = []
var breath_stream: AudioStreamWAV
var start_impact_stream: AudioStreamWAV
var slip_stream: AudioStreamWAV
var burst_stream: AudioStreamWAV

var base_volume_db := -10.0
var was_pushing := false
var push_hold := 0.0
var last_visual_z := 0.0
var roll_volume := 0.0
var strain_timer := 0.0
var slip_timer := 0.0
var burst_flash_timer := 0.0
var heave_timer := 0.0
var heave_power := 0.0
var impact_timer := 0.0
var last_gait_sign := 0.0
var step_index := 0
var breath_timer := 0.0
var exertion := 0.0
var camera_offset := Vector3.ZERO
var fov_offset := 0.0
var rng := RandomNumberGenerator.new()

func setup(main_node: Node3D) -> void:
	host = main_node
	boulder = host.boulder
	rng.seed = 7919
	_build_boulder_pivot()
	_build_head_pivot()
	_build_particles()
	_build_audio()
	# Herbe rase autour de la caméra (scripts/meadow.gd).
	var meadow := Meadow.new()
	meadow.setup(host)
	host.add_child(meadow)
	# Densité et portée de la végétation selon la qualité (scripts/plant_budget.gd).
	var plant_budget := PlantBudget.new()
	plant_budget.setup(host)
	host.add_child(plant_budget)
	# Poussière, éclats, feuilles, brume de vallée et rayons (scripts/world_effects.gd).
	effects = WorldEffects.new()
	host.add_child(effects)
	effects.setup(host)
	if is_instance_valid(boulder):
		last_visual_z = boulder.global_position.z

# Les éléments visuels du rocher passent sous un pivot dédié : le corps rigide
# garde une rotation verrouillée et le roulis est piloté par la distance réelle.
func _build_boulder_pivot() -> void:
	if not is_instance_valid(boulder):
		return
	boulder_visual = Node3D.new()
	boulder_visual.name = "BoulderVisual"
	var visuals: Array[Node] = []
	for child in boulder.get_children():
		if child is MeshInstance3D:
			visuals.append(child)
	boulder.add_child(boulder_visual)
	for child in visuals:
		boulder.remove_child(child)
		boulder_visual.add_child(child)

# Tête, cheveux, barbe, visage et laurier pivotent autour du cou.
func _build_head_pivot() -> void:
	var sisyphus: Node3D = host.sisyphus
	if not is_instance_valid(sisyphus):
		return
	# V15.24 : le modèle articulé fournit son pivot de cou (suit le buste).
	var anchor := sisyphus.find_child("HeadAnchor", true, false) as Node3D
	if anchor:
		head_pivot = anchor
		return
	head_pivot = Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0.0, 1.68, -0.02)
	var head_parts: Array[Node3D] = []
	for child in sisyphus.get_children():
		if child is MeshInstance3D and child.position.y >= 1.68:
			head_parts.append(child)
	sisyphus.add_child(head_pivot)
	for part in head_parts:
		var local_position := part.position - head_pivot.position
		sisyphus.remove_child(part)
		head_pivot.add_child(part)
		part.position = local_position

# V15.26 : poussière et gouttes en billboards doux, sans ombre portée.
# Les sphères éclairées sortaient en perles blanches, et les quads de poussière
# projetaient des ombres (disques et facettes sombres sur le rocher).
static func soft_puff_mesh(size: float, tint: Color, lit: bool = false) -> QuadMesh:
	var puff := GradientTexture2D.new()
	puff.width = 64
	puff.height = 64
	puff.fill = GradientTexture2D.FILL_RADIAL
	puff.fill_from = Vector2(0.5, 0.5)
	puff.fill_to = Vector2(0.5, 0.0)
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
	puff.gradient = gradient
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.albedo_texture = puff
	material.albedo_color = tint
	# V15.58 (DA) : la poussière des pas est éclairée comme le chemin ; non
	# éclairée, elle ressortait en boule blanche au pied de Sisyphe.
	material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL if lit else BaseMaterial3D.SHADING_MODE_UNSHADED
	material.disable_receive_shadows = true
	material.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var mesh := QuadMesh.new()
	mesh.size = Vector2(size, size)
	mesh.material = material
	return mesh

static func fade_ramp(color: Color, alpha: float) -> Gradient:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.2, 1.0])
	ramp.colors = PackedColorArray([Color(color, 0.0), Color(color, alpha), Color(color, 0.0)])
	return ramp

func _build_particles() -> void:
	# Gouttes : petites touches claires et discrètes.
	var drop_mesh := soft_puff_mesh(0.05, Color(0.92, 0.94, 0.96))
	sweat_particles = CPUParticles3D.new()
	sweat_particles.name = "SweatDrops"
	sweat_particles.amount = 6
	sweat_particles.lifetime = 0.55
	sweat_particles.emitting = false
	WorldEffects.no_unborn(sweat_particles)
	sweat_particles.mesh = drop_mesh
	sweat_particles.color_ramp = fade_ramp(Color.WHITE, 0.5)
	sweat_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sweat_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	sweat_particles.emission_sphere_radius = 0.2
	sweat_particles.direction = Vector3(0.0, 0.4, -0.3)
	sweat_particles.spread = 55.0
	sweat_particles.initial_velocity_min = 0.3
	sweat_particles.initial_velocity_max = 0.8
	sweat_particles.gravity = Vector3(0.0, -6.0, 0.0)
	sweat_particles.position = Vector3(0.0, 0.3, 0.0)
	if is_instance_valid(head_pivot):
		head_pivot.add_child(sweat_particles)
	step_dust = CPUParticles3D.new()
	step_dust.name = "FootstepDust"
	step_dust.amount = 7
	step_dust.lifetime = 0.9
	step_dust.one_shot = true
	step_dust.explosiveness = 1.0
	step_dust.emitting = false
	WorldEffects._style_dust(step_dust, 0.45, 0.7, 0.4, 1.5)
	step_dust.color = Color("c8ab84")
	step_dust.direction = Vector3(0.0, 0.6, 1.0)
	step_dust.spread = 70.0
	step_dust.initial_velocity_min = 0.25
	step_dust.initial_velocity_max = 0.7
	step_dust.gravity = Vector3(0.0, -0.3, 0.0)
	step_dust.scale_amount_min = 0.5
	step_dust.scale_amount_max = 1.1
	host.add_child(step_dust)

func _build_audio() -> void:
	roll_player = _make_player()
	body_player = _make_player()
	step_player = _make_player()
	impact_player = _make_player()
	roll_stream = _create_roll_loop(2.0)
	roll_player.stream = roll_stream
	roll_player.volume_db = -80.0
	for i in range(3):
		step_streams.append(_create_thud(0.11, 95.0 + float(i) * 18.0, 0.55))
	for i in range(3):
		grunt_streams.append(_create_grunt(0.34 + float(i) * 0.05, 118.0 - float(i) * 9.0, 0.36))
	breath_stream = _create_breath(0.62, 0.22)
	start_impact_stream = _create_thud(0.26, 62.0, 0.8)
	slip_stream = _create_slip(0.7, 0.5)
	burst_stream = _create_burst(0.9, 0.55)

func _make_player() -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	add_child(player)
	return player

func set_volume_db(volume_db: float) -> void:
	base_volume_db = volume_db
	for player in [body_player, step_player, impact_player]:
		if is_instance_valid(player):
			player.volume_db = volume_db

func silence() -> void:
	if is_instance_valid(roll_player):
		roll_player.stop()
	roll_volume = 0.0
	push_hold = 0.0
	if is_instance_valid(sweat_particles):
		sweat_particles.emitting = false
	was_pushing = false

# Arrête les lectures en cours à la fermeture (évite des flux orphelins).
func _exit_tree() -> void:
	for player in [roll_player, body_player, step_player, impact_player]:
		if is_instance_valid(player):
			player.stop()

func get_camera_offset() -> Vector3:
	return camera_offset

func get_fov_offset() -> float:
	return fov_offset

func on_heroic_burst() -> void:
	burst_flash_timer = 0.6
	_play(impact_player, burst_stream, 1.0)

# V15.27 — un coup d'épaule : à-coup du rocher, petit choc sourd, la caméra suit l'élan.
func on_heave(grade: String, streak: int) -> void:
	heave_timer = 0.3
	heave_power = 0.4 if grade == "early" else (1.0 + float(streak) * 0.06)
	strain_timer = 0.42 * (0.5 if grade == "early" else 1.0)
	var pitch := 0.8 if grade == "early" else 0.92 + float(streak) * 0.02
	_play(impact_player, start_impact_stream, pitch + rng.randf_range(-0.03, 0.03))
	if grade == "perfect" and streak > 0 and streak % 5 == 0 and grunt_streams.size() > 0:
		_play(body_player, grunt_streams[rng.randi_range(0, grunt_streams.size() - 1)], rng.randf_range(0.95, 1.05))

# V15.27 — impact du rocher au pied de la montagne.
func on_fall_impact() -> void:
	impact_timer = 1.1
	slip_timer = 0.75
	_play(impact_player, slip_stream, 0.62)
	if is_instance_valid(effects) and is_instance_valid(boulder):
		effects.impact(boulder.global_position - Vector3(0.0, 0.95, 0.0), 1.4)

func on_boulder_slip() -> void:
	slip_timer = 0.75
	_play(impact_player, slip_stream, rng.randf_range(0.92, 1.05))

func _play(player: AudioStreamPlayer, stream: AudioStreamWAV, pitch: float) -> void:
	if not is_instance_valid(player) or stream == null or base_volume_db <= -79.0:
		return
	player.stream = stream
	player.pitch_scale = pitch
	player.play()

# Appelé chaque image après l'animation de base, dont il ajoute les nuances.
func update(delta: float, raw_pushing: bool, stamina: float, momentum: float, speed: float, burst_active: bool, climb_cycle: float) -> void:
	# À bout de forces, la poussée alterne image par image entre actif et repos :
	# un court maintien évite de rejouer grognement et impact en boucle.
	push_hold = 0.25 if raw_pushing else maxf(0.0, push_hold - delta)
	var pushing := push_hold > 0.0
	var fatigue := 1.0 - clampf(stamina / 100.0, 0.0, 1.0)
	if pushing and not was_pushing:
		strain_timer = 0.42
		_play(impact_player, start_impact_stream, rng.randf_range(0.9, 1.08))
		_play(body_player, grunt_streams[rng.randi_range(0, grunt_streams.size() - 1)], rng.randf_range(0.94, 1.06) - fatigue * 0.08)
	elif was_pushing and not pushing and exertion > 0.35:
		breath_timer = 0.25
	was_pushing = pushing
	strain_timer = maxf(0.0, strain_timer - delta)
	slip_timer = maxf(0.0, slip_timer - delta)
	burst_flash_timer = maxf(0.0, burst_flash_timer - delta)
	heave_timer = maxf(0.0, heave_timer - delta)
	impact_timer = maxf(0.0, impact_timer - delta)
	exertion = move_toward(exertion, 1.0 if pushing else 0.0, delta * (0.5 if pushing else 0.12))
	_update_boulder(delta, pushing, speed)
	_update_body(delta, pushing, fatigue, momentum, burst_active)
	_update_steps(pushing, climb_cycle, speed)
	_update_breath(delta, pushing, fatigue)
	_update_roll_audio(delta, speed, momentum)
	_update_camera(delta, pushing, momentum, burst_active)

func _update_boulder(_delta: float, pushing: bool, _speed: float) -> void:
	if not is_instance_valid(boulder) or not is_instance_valid(boulder_visual):
		return
	var z := boulder.global_position.z
	var moved := last_visual_z - z
	last_visual_z = z
	if absf(moved) < 2.0:
		boulder_visual.rotation.x = wrapf(boulder_visual.rotation.x - moved / BOULDER_RADIUS, -TAU, TAU)
	var t := float(Time.get_ticks_msec()) * 0.001
	var wobble := Vector3.ZERO
	# Résistance au démarrage : le rocher frémit avant de céder.
	if strain_timer > 0.0:
		var k := strain_timer / 0.42
		wobble += Vector3(sin(t * 61.0) * 0.022, absf(sin(t * 47.0)) * 0.012, 0.0) * k
	if slip_timer > 0.0:
		var s := slip_timer / 0.75
		wobble += Vector3(sin(t * 38.0) * 0.035, 0.0, sin(t * 29.0) * 0.02) * s
	if pushing:
		wobble.x += sin(t * 23.0) * 0.004
	if heave_timer > 0.0:
		wobble.z -= sin(heave_timer / 0.3 * PI) * 0.06 * heave_power
	boulder_visual.position = Vector3(0.0, BOULDER_VISUAL_LIFT, 0.0) + wobble

func _update_body(_delta: float, pushing: bool, fatigue: float, momentum: float, burst_active: bool) -> void:
	var sisyphus: Node3D = host.sisyphus
	if not is_instance_valid(sisyphus):
		return
	var t := float(Time.get_ticks_msec()) * 0.001
	var blend: float = host.push_animation_blend
	var exhausted := fatigue > 0.82
	# Tête : plonge vers le rocher pendant l'effort, se relève pour souffler.
	if is_instance_valid(head_pivot):
		var head_pitch := lerpf(4.0, -16.0 - momentum * 0.06, blend)
		var head_roll := 0.0
		if not pushing:
			head_pitch += sin(t * lerpf(2.2, 6.0, exertion)) * lerpf(1.0, 4.5, exertion)
			if exhausted:
				head_pitch += 12.0
		if pushing and exhausted:
			head_roll = sin(t * 9.0) * 3.0
		if burst_active:
			head_pitch -= 6.0
		head_pivot.rotation_degrees = Vector3(head_pitch, 0.0, head_roll)
	# Tremblement des bras quand les forces s'épuisent.
	var tremor := 0.0
	if pushing:
		tremor = clampf((fatigue - 0.45) / 0.55, 0.0, 1.0) * 3.2 + (1.2 if strain_timer > 0.0 else 0.0)
	for arm in [host.sisyphus_left_arm, host.sisyphus_right_arm]:
		if is_instance_valid(arm) and tremor > 0.0:
			arm.rotation_degrees.x += sin(t * 37.0 + arm.position.x * 9.0) * tremor
			arm.rotation_degrees.z += sin(t * 43.0) * tremor * 0.5
	# Respiration : épaules qui se soulèvent, plus vite après un effort.
	if is_instance_valid(host.sisyphus_body):
		var breath_rate := lerpf(1.6, 5.6, maxf(exertion, fatigue * 0.6))
		var breath_depth := lerpf(0.012, 0.045, maxf(exertion, fatigue * 0.6)) * (0.35 if pushing else 1.0)
		var squash := 0.0
		if strain_timer > 0.0:
			squash = -0.05 * (strain_timer / 0.42)
		host.sisyphus_body.scale = Vector3(0.9 * (1.0 - squash * 0.5), 1.0 + sin(t * breath_rate) * breath_depth + squash, 0.82)
	# Épuisement au repos : Sisyphe s'appuie, dos voûté, contre la pierre.
	if exhausted and not pushing:
		sisyphus.rotation.x += deg_to_rad(-7.0)
	if slip_timer > 0.0:
		var s := slip_timer / 0.75
		sisyphus.rotation.x += deg_to_rad(9.0 * s)
		sisyphus.position.z += 0.18 * s
	if is_instance_valid(sweat_particles):
		var should_sweat := pushing and fatigue > 0.55
		if sweat_particles.emitting != should_sweat:
			sweat_particles.emitting = should_sweat

func _update_steps(pushing: bool, climb_cycle: float, speed: float) -> void:
	var gait_sign := signf(sin(climb_cycle))
	if pushing and gait_sign != 0.0 and last_gait_sign != 0.0 and gait_sign != last_gait_sign:
		step_index += 1
		_play(step_player, step_streams[step_index % step_streams.size()], rng.randf_range(0.88, 1.12))
		if is_instance_valid(step_dust) and is_instance_valid(host.sisyphus):
			var side := -0.22 if step_index % 2 == 0 else 0.22
			step_dust.global_position = host.sisyphus.global_position + host.sisyphus.global_transform.basis * Vector3(side, 0.05, 0.0)
			step_dust.amount = 5 + int(clampf(speed, 0.0, 3.0) * 2.0)
			step_dust.restart()
	last_gait_sign = gait_sign

func _update_breath(delta: float, pushing: bool, fatigue: float) -> void:
	if pushing:
		breath_timer = 0.0
		return
	if exertion < 0.25 and fatigue < 0.5:
		return
	breath_timer -= delta
	if breath_timer <= 0.0:
		breath_timer = lerpf(2.4, 0.95, maxf(exertion, fatigue))
		if not body_player.playing:
			_play(body_player, breath_stream, rng.randf_range(0.95, 1.1))

func _update_roll_audio(delta: float, speed: float, momentum: float) -> void:
	if not is_instance_valid(roll_player):
		return
	var target := clampf(speed / 1.6, 0.0, 1.0)
	roll_volume = move_toward(roll_volume, target, delta * 2.5)
	if base_volume_db <= -79.0 or roll_volume < 0.02:
		if roll_player.playing:
			roll_player.stop()
		return
	if not roll_player.playing:
		roll_player.play()
	roll_player.volume_db = base_volume_db - 4.0 + linear_to_db(roll_volume)
	roll_player.pitch_scale = lerpf(0.75, 1.25, roll_volume) + momentum * 0.0015

func _update_camera(delta: float, pushing: bool, momentum: float, burst_active: bool) -> void:
	var t := float(Time.get_ticks_msec()) * 0.001
	var target := Vector3.ZERO
	if pushing:
		var m := momentum / 100.0
		var amp := 0.012 + m * 0.03 + (0.04 if burst_active else 0.0)
		target = Vector3(sin(t * 17.0) * amp, sin(t * 23.0) * amp * 0.7, -0.25 * m)
	if slip_timer > 0.0:
		var s := slip_timer / 0.75
		target += Vector3(sin(t * 41.0) * 0.12 * s, cos(t * 33.0) * 0.08 * s, 0.35 * s)
	if burst_flash_timer > 0.0:
		target.y += sin(t * 55.0) * 0.1 * (burst_flash_timer / 0.6)
	if heave_timer > 0.0:
		# À-coup vers l'avant puis retour : chaque coup d'épaule se sent.
		var h := heave_timer / 0.3
		target += Vector3(0.0, -0.03 * h, -0.16 * h * heave_power)
	if impact_timer > 0.0:
		var k := impact_timer / 1.1
		target += Vector3(sin(t * 47.0) * 0.35 * k, cos(t * 39.0) * 0.28 * k, 0.0)
	camera_offset = camera_offset.lerp(target, clampf(delta * 12.0, 0.0, 1.0))
	var fov_target := 0.0
	if burst_active:
		fov_target = 4.0
	elif pushing:
		fov_target = momentum * 0.015
	fov_offset = lerpf(fov_offset, fov_target, clampf(delta * 3.0, 0.0, 1.0))

# --- Synthèse sonore -------------------------------------------------------

func _to_stream(values: PackedFloat32Array, looped: bool) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(values.size() * 2)
	for i in range(values.size()):
		bytes.encode_s16(i * 2, int(clampf(values[i], -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = SAMPLE_RATE
	stream.stereo = false
	stream.data = bytes
	if looped:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = values.size()
	return stream

# Grondement de pierre : bruit brun grave, craquements de graviers, bouclage fondu.
func _create_roll_loop(duration: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var fade := int(SAMPLE_RATE * 0.25)
	var raw := PackedFloat32Array()
	raw.resize(count + fade)
	var brown := 0.0
	var low := 0.0
	for i in range(count + fade):
		brown = clampf(brown + rng.randf_range(-1.0, 1.0) * 0.06, -1.0, 1.0) * 0.996
		low += (brown - low) * 0.08
		var crackle := 0.0
		if rng.randf() < 0.0018:
			crackle = rng.randf_range(-0.5, 0.5)
		var rumble := sin(TAU * 38.0 * float(i) / SAMPLE_RATE) * 0.12
		raw[i] = low * 1.6 + crackle + rumble * (0.6 + 0.4 * sin(TAU * 0.9 * float(i) / SAMPLE_RATE))
	var values := PackedFloat32Array()
	values.resize(count)
	for i in range(count):
		values[i] = raw[i]
		if i < fade:
			var w := float(i) / float(fade)
			values[i] = raw[i] * w + raw[count + i] * (1.0 - w)
		values[i] *= 0.55
	return _to_stream(values, true)

# Pas ou impact sourd : sinus grave qui descend, mêlé à un bruit étouffé.
func _create_thud(duration: float, frequency: float, amplitude: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var values := PackedFloat32Array()
	values.resize(count)
	var noise := 0.0
	var phase := 0.0
	for i in range(count):
		var p := float(i) / float(count)
		var env := pow(1.0 - p, 3.0)
		phase += TAU * frequency * (1.0 - p * 0.45) / SAMPLE_RATE
		noise += (rng.randf_range(-1.0, 1.0) - noise) * 0.18
		values[i] = (sin(phase) * 0.8 + noise * 0.7) * env * amplitude
	return _to_stream(values, false)

# Grognement d'effort : voix grave en dents de scie filtrée, souffle par-dessus.
func _create_grunt(duration: float, frequency: float, amplitude: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var values := PackedFloat32Array()
	values.resize(count)
	var phase := 0.0
	var filtered := 0.0
	var breath := 0.0
	for i in range(count):
		var p := float(i) / float(count)
		var env := minf(1.0, p * 14.0) * pow(1.0 - p, 1.6)
		phase = fposmod(phase + frequency * (1.0 - p * 0.18) / SAMPLE_RATE, 1.0)
		var saw := phase * 2.0 - 1.0
		filtered += (saw - filtered) * 0.11
		breath += (rng.randf_range(-1.0, 1.0) - breath) * 0.35
		values[i] = (filtered * 1.3 + breath * 0.25) * env * amplitude
	return _to_stream(values, false)

# Souffle : bruit filtré en cloche (inspiration puis expiration).
func _create_breath(duration: float, amplitude: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var values := PackedFloat32Array()
	values.resize(count)
	var a := 0.0
	var b := 0.0
	for i in range(count):
		var p := float(i) / float(count)
		var env := sin(PI * p) * (0.55 if p < 0.4 else 1.0)
		a += (rng.randf_range(-1.0, 1.0) - a) * 0.45
		b += (a - b) * 0.3
		values[i] = (a - b) * 1.8 * env * amplitude
	return _to_stream(values, false)

# Glissade : raclement de graviers qui s'éteint, avec un choc initial.
func _create_slip(duration: float, amplitude: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var values := PackedFloat32Array()
	values.resize(count)
	var low := 0.0
	var phase := 0.0
	for i in range(count):
		var p := float(i) / float(count)
		low += (rng.randf_range(-1.0, 1.0) - low) * 0.25
		phase += TAU * 55.0 / SAMPLE_RATE
		var grit := rng.randf_range(-0.6, 0.6) if rng.randf() < 0.01 else 0.0
		var hit := sin(phase) * pow(maxf(0.0, 1.0 - p * 6.0), 2.0)
		values[i] = (low * 0.9 + grit + hit) * pow(1.0 - p, 1.4) * amplitude
	return _to_stream(values, false)

# Sursaut héroïque : choc grave et accord qui monte.
func _create_burst(duration: float, amplitude: float) -> AudioStreamWAV:
	var count := int(SAMPLE_RATE * duration)
	var values := PackedFloat32Array()
	values.resize(count)
	var phases := [0.0, 0.0, 0.0]
	var freqs := [110.0, 165.0, 220.0]
	for i in range(count):
		var p := float(i) / float(count)
		var env := minf(1.0, p * 20.0) * pow(1.0 - p, 1.8)
		var v := 0.0
		for k in range(3):
			phases[k] += TAU * freqs[k] * (1.0 + p * 0.25) / SAMPLE_RATE
			v += sin(phases[k]) / float(k + 1)
		var boom := sin(TAU * 48.0 * float(i) / SAMPLE_RATE) * pow(maxf(0.0, 1.0 - p * 4.0), 2.0)
		values[i] = (v * 0.5 + boom) * env * amplitude
	return _to_stream(values, false)

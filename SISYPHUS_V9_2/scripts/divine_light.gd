extends Node

# Langage des dieux et cycle jour/nuit (DA « Une journée d'Hellade », lot 9).
# Les dieux parlent par la lumière, jamais par du texte :
# - V16.07 : l'heure vient de l'horloge du monde (day_cycle.gd), qui coule en
#   continu ; ici, la chute l'emporte jusqu'à minuit, la redescente la mène à
#   l'aube, et la nuit le rocher reçoit en plus un rai de lune ;
# - éclair froid (#C9D4FF) : une Fatalité frappe. Au sommet, quand les dieux font
#   choir le rocher, et dans le ciel quand le joueur brise une Fatalité ;
# - rayon d'or (#F2C14E) : une faveur, quand une offrande est prise ;
# - nuage sur le soleil : un dieu regarde (événement, gardien qui barre la route) ;
# - le ciel se calme à mesure que les Fatalités tombent. Quand les dieux se sont
#   lassés, plus d'éclair au sommet : la nuit vient seule.
#
# Lecture seule de l'état de main.gd ; rien n'entre dans la sauvegarde.
# Le signal divine_sign(kind) sert au son : "lightning", "sky_lightning", "ray".

signal divine_sign(kind: String)

const TimeOfDay = preload("res://scripts/time_of_day.gd")
const AscentCycle = preload("res://scripts/ascent_cycle.gd")
const NightLamps = preload("res://scripts/night_lamps.gd")
const SiteNight = preload("res://scripts/site_night.gd")
const DayCycle = preload("res://scripts/day_cycle.gd")
const Fates = preload("res://scripts/fates.gd")

const COLD := Color("c9d4ff")
const GOLD := Color("f2c14e")
const RAY_SHADER := preload("res://shaders/divine_ray.gdshader")

const BOLT_LIFE := 0.5
const BOUNCE_ENERGY := 1.6
const RAY_LIFE := 1.9

var game: Node
var clock := DayCycle.new()
var night_lamps := NightLamps.new()
var site_night := SiteNight.new()
# Parts de nuit et d'aube, tirées de l'heure.
var night_w := 0.0
var dawn_w := 0.0
var cloud_w := 0.0
var flash := 0.0
var ray_glow := 0.0
# V15.60 : la chute que Sisyphe pousse lui-même (après le départ des dieux) se joue
# de jour, dans l'or de 18 h ; même lumière quand le rocher attend au sommet.
var day_w := 0.0
var _own_cycle := false
# Pour les captures et les tests : fige l'heure et les poids.
var hold_weights := false

var _calm := 0.0
var _was_active := false
var _applied_hour := -1.0
var _cloud_drift := 0.0
var _bolts: Array = []
var _rays: Array = []
var _moon_spot: SpotLight3D
var _path_moon: SpotLight3D
var _flash_light: OmniLight3D
var _ray_light: OmniLight3D
var _bounce: OmniLight3D
var _flash_rect: ColorRect
var _bolt_material: StandardMaterial3D
var _halo_material: StandardMaterial3D

func setup(main_node: Node, ui_root: Control) -> void:
	game = main_node
	if game.has_signal("summit_reached"):
		game.summit_reached.connect(_on_summit)
	if game.has_signal("offering_taken"):
		game.offering_taken.connect(_on_offering)
	if game.has_signal("fate_broken"):
		game.fate_broken.connect(_on_fate_broken)
	_calm = _ennui()
	game.add_child(night_lamps)
	game.add_child(site_night)

	_moon_spot = SpotLight3D.new()
	_moon_spot.name = "MoonOnRock"
	_moon_spot.light_color = COLD.lerp(Color.WHITE, 0.45)
	_moon_spot.light_energy = 0.0
	_moon_spot.spot_range = 26.0
	_moon_spot.spot_angle = 17.0
	_moon_spot.spot_attenuation = 0.6
	_moon_spot.shadow_enabled = false
	_moon_spot.visible = false
	game.add_child(_moon_spot)

	# V16.21 : on pousse aussi la nuit. Un second rai, large et doux, glisse sur le
	# chemin devant le rocher : éboulis, offrandes et rigoles se lisent à temps.
	_path_moon = SpotLight3D.new()
	_path_moon.name = "MoonOnPath"
	_path_moon.light_color = COLD
	_path_moon.light_specular = 0.2
	_path_moon.spot_range = 34.0
	_path_moon.spot_angle = 30.0
	_path_moon.spot_angle_attenuation = 1.6
	_path_moon.spot_attenuation = 0.5
	_path_moon.shadow_enabled = false
	_path_moon.visible = false
	game.add_child(_path_moon)

	_flash_light = OmniLight3D.new()
	_flash_light.name = "FateFlash"
	_flash_light.light_color = COLD
	_flash_light.omni_range = 38.0
	_flash_light.light_energy = 0.0
	_flash_light.visible = false
	game.add_child(_flash_light)

	_ray_light = OmniLight3D.new()
	_ray_light.name = "FavorGlow"
	_ray_light.light_color = GOLD
	_ray_light.omni_range = 9.0
	_ray_light.light_energy = 0.0
	_ray_light.visible = false
	game.add_child(_ray_light)

	# Lumière renvoyée par le chemin ensoleillé sur la face du rocher tournée vers
	# la caméra (le moteur ne calcule pas ce rebond). Sans elle, la face à l'ombre
	# sort presque noire, loin du calcaire clair de l'image de référence.
	_bounce = OmniLight3D.new()
	_bounce.name = "RockBounce"
	_bounce.light_color = Color("e2bb8e")
	_bounce.omni_range = 5.6
	_bounce.omni_attenuation = 1.1
	_bounce.light_specular = 0.0
	_bounce.shadow_enabled = false
	_bounce.light_energy = 0.0
	game.add_child(_bounce)

	if is_instance_valid(ui_root):
		_flash_rect = ColorRect.new()
		_flash_rect.name = "FateFlashVeil"
		_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_flash_rect.color = Color(COLD, 0.0)
		var additive := CanvasItemMaterial.new()
		additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_flash_rect.material = additive
		ui_root.add_child(_flash_rect)
		ui_root.move_child(_flash_rect, 0)

	_bolt_material = StandardMaterial3D.new()
	_bolt_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bolt_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_bolt_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_bolt_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_bolt_material.vertex_color_use_as_albedo = true
	_bolt_material.albedo_color = Color(1, 1, 1, 1)
	_halo_material = _bolt_material.duplicate()

# --- L'heure du monde -----------------------------------------------------------

# Écart d'heure (en heures) au-delà duquel ciel et lumière sont recalculés, par
# préréglage : dix fois par seconde à l'allure normale, assez fin pour que les ombres
# glissent ; en Faible, sans ombres, deux à trois fois suffisent.
const HOUR_STEPS := [0.03, 0.0075, 0.0075]
# Finesse du bruit des nuages (octaves) par préréglage.
const CLOUD_OCTAVES := [3, 4, 5]
# L'or du soir où le rocher attend au sommet (V15.60).
const GOLDEN_HOUR := 18.0
# Après une chute poussée par Sisyphe, la reprise se fait au matin ; le cycle repart ensuite.
const OWN_MORNING := 8.0

func _update_clock(delta: float) -> void:
	# La cinématique de fin tient l'heure (ending_scene.gd).
	var ending = game.get("ending")
	if is_instance_valid(ending) and ending.active:
		if not clock.held:
			clock.set_hour(ending.hour)
		return
	var phase := str(game.get("ascent_phase"))
	# V15.60 : plus de dieux, plus de nuit. La chute poussée par Sisyphe et sa
	# redescente restent dans l'or de 18 h.
	if phase == "fall" or phase == "descent":
		_own_cycle = bool(game.get("player_fall"))
	else:
		_own_cycle = false
	if phase == "summit_wait" or _own_cycle:
		# L'or couvre tout l'écran : l'horloge s'y recale sans que rien ne saute.
		if day_w > 0.999 and not clock.held:
			clock.set_hour(OWN_MORNING if _own_cycle else GOLDEN_HOUR)
		return
	match phase:
		"fall":
			var roll := float(game.get("fall_roll_time"))
			clock.travel("fall", DayCycle.MIDNIGHT, smoothstep(AscentCycle.FALL_TEETER * 0.4, AscentCycle.FALL_TEETER + roll * 0.6, float(game.get("phase_timer"))))
		"descent":
			var from_z := float(game.get("descent_from_z"))
			var span := float(game.get("descent_to_z")) - from_z
			clock.travel("descent", DayCycle.DAWN_HOUR, (float(game.get("descent_z")) - from_z) / maxf(span, 0.001))
		_:
			var fraction := 0.0
			if game.has_method("climb_position_m") and game.has_method("current_summit_m"):
				fraction = clampf(float(game.climb_position_m()) / maxf(float(game.current_summit_m()), 1.0), 0.0, 1.0)
			clock.climb(delta, fraction)

func _ennui() -> float:
	if game == null:
		return 0.0
	if bool(game.get("gods_bored")):
		return 1.0
	var ranks: Dictionary = game.get("fate_ranks") if game.get("fate_ranks") is Dictionary else {}
	var total := 0
	for god in Fates.GODS.keys():
		total += Fates.rank_of(ranks, god)
	return clampf(float(total) / float(maxi(1, Fates.GODS.size() * Fates.MAX_RANK)), 0.0, 1.0)

func _process(delta: float) -> void:
	if game == null or bool(game.get("game_paused")):
		return
	if not hold_weights:
		_update_clock(delta)
		night_w = TimeOfDay.night_weight(clock.hour) * (1.0 - day_w)
		dawn_w = TimeOfDay.dawn_weight(clock.hour) * (1.0 - day_w)
		var watched := game.get("encounter") != null
		var event_panel = game.get("event_panel")
		if is_instance_valid(event_panel) and event_panel.visible:
			watched = true
		cloud_w = move_toward(cloud_w, 1.0 if watched else 0.0, delta * 0.7)
		day_w = move_toward(day_w, _day_target(), delta * 0.5)
	_cloud_drift += delta * 0.004
	_calm = move_toward(_calm, _ennui(), delta * 0.2)
	flash = maxf(0.0, flash - delta * 4.5)
	ray_glow = maxf(0.0, ray_glow - delta * 0.9)
	_update_bolts(delta)
	_update_rays(delta)
	_update_lights()
	_update_rock_glow()
	_update_night_marks()
	# L'aube pâlit les flammes peu à peu ; de jour, plus aucune de ces lumières.
	night_lamps.update(delta, night_w, game.get("follow_camera"), _quality())
	site_night.update(game.get("pass_site"), night_w)
	# Rayons de soleil et brume de vallée (world_effects.gd) suivent la même heure.
	var feedback = game.get("push_feedback")
	if is_instance_valid(feedback) and is_instance_valid(feedback.effects):
		feedback.effects.set_light(1.0 - night_w)
	var active := cloud_w > 0.001 or flash > 0.001 or ray_glow > 0.001 or day_w > 0.001
	var moved := absf(clock.hour - _applied_hour) > float(HOUR_STEPS[_quality()])
	if active or _was_active or moved or absf(_calm - _ennui()) > 0.0005:
		_reapply()
	_was_active = active

# Or de 18 h : quand le rocher attend au sommet, et pendant la chute que
# Sisyphe pousse lui-même et sa redescente.
func _day_target() -> float:
	var ending = game.get("ending")
	if is_instance_valid(ending) and ending.active:
		return 0.0
	var phase := str(game.get("ascent_phase"))
	if phase == "summit_wait":
		return 1.0
	if bool(game.get("player_fall")) and (phase == "fall" or phase == "descent"):
		return 1.0
	return 0.0

func _quality() -> int:
	return clampi(int(game.get("quality_preset")), 0, 2)

func _reapply() -> void:
	if game.has_method("_apply_time_of_day"):
		game._apply_time_of_day()
	_applied_hour = clock.hour

# Appelé par main._apply_time_of_day : l'heure du monde, retouchée par les dieux.
func shape(state: Dictionary) -> Dictionary:
	var s := state
	s.star_turn = (float(clock.day) + clock.hour / 24.0) * TAU
	s.cloud_drift = _cloud_drift
	s.cloud_octaves = CLOUD_OCTAVES[_quality()]
	if day_w > 0.001:
		s = TimeOfDay.blend(s, TimeOfDay.sample(1.0), day_w)
	# Le ciel se calme : moins de voiles, un halo plus doux.
	s.cloud_amount = float(s.cloud_amount) * (1.0 - 0.6 * _calm)
	s.glow_strength = float(s.glow_strength) * (1.0 - 0.2 * _calm)
	# Nuage sur le soleil : un dieu regarde.
	if cloud_w > 0.001:
		s.sun_energy = float(s.sun_energy) * (1.0 - 0.55 * cloud_w)
		s.cloud_amount = minf(0.85, float(s.cloud_amount) + 0.38 * cloud_w)
		s.glow_strength = float(s.glow_strength) * (1.0 - 0.6 * cloud_w)
		s.ambient_color = (s.ambient_color as Color).lerp(Color("a0a2ac"), 0.35 * cloud_w)
	# Éclair froid : tout le ciel blanchit un instant.
	if flash > 0.001:
		var f := minf(1.0, flash)
		s.ambient_color = (s.ambient_color as Color).lerp(COLD, f)
		s.ambient_energy = float(s.ambient_energy) + 1.1 * f
		s.zenith = (s.zenith as Color).lerp(COLD.darkened(0.35), 0.6 * f)
		s.horizon = (s.horizon as Color).lerp(COLD, 0.5 * f)
		s.cloud = (s.cloud as Color).lerp(Color.WHITE, f)
	# Rayon d'or : le soleil appuie un instant sur le rocher.
	if ray_glow > 0.001:
		s.sun_energy = float(s.sun_energy) + 0.5 * ray_glow * (1.0 - night_w)
		s.glow_strength = float(s.glow_strength) + 0.4 * ray_glow
	return s

func _update_lights() -> void:
	var boulder = game.get("boulder")
	if not is_instance_valid(boulder):
		return
	var rock: Vector3 = boulder.global_position
	var day := (1.0 - night_w) * (1.0 - 0.45 * cloud_w)
	_bounce.visible = day > 0.01
	if _bounce.visible:
		_bounce.global_position = rock + Vector3(0.9, 0.2, 2.8)
		_bounce.light_energy = BOUNCE_ENERGY * day
	var moon := night_w * (1.0 - 0.5 * dawn_w)
	_moon_spot.visible = moon > 0.01
	if _moon_spot.visible:
		_moon_spot.light_energy = 7.0 * moon
		# Rai de lune venu d'au-dessus de la caméra : il éclaire la face du rocher qu'on voit.
		var top := rock + Vector3(1.2, 9.0, 6.5)
		_moon_spot.look_at_from_position(top, rock, Vector3.FORWARD)
	_path_moon.visible = moon > 0.01 and str(game.get("ascent_phase")) == "climb"
	if _path_moon.visible:
		_path_moon.light_energy = 3.2 * moon
		var ahead := rock + Vector3(-0.2, 1.2, -13.0)
		_path_moon.look_at_from_position(ahead + Vector3(1.0, 13.0, 7.0), ahead, Vector3.FORWARD)
	_flash_light.visible = flash > 0.01
	if _flash_light.visible:
		_flash_light.light_energy = 9.0 * minf(1.0, flash)
	_ray_light.visible = ray_glow > 0.01
	if _ray_light.visible:
		_ray_light.global_position = rock + Vector3(0.0, 2.4, 0.6)
		_ray_light.light_energy = 3.5 * ray_glow
	if is_instance_valid(_flash_rect):
		_flash_rect.color = Color(COLD, 0.32 * minf(1.0, flash))

# La lumière propre du rocher (rebond du chemin) baisse la nuit : seul le rai de
# lune l'éclaire alors.
var _rock_material: StandardMaterial3D
var _rock_glow_day := -1.0

func _update_rock_glow() -> void:
	if _rock_material == null:
		var boulder = game.get("boulder")
		if not is_instance_valid(boulder):
			return
		for child in boulder.get_children():
			if child is MeshInstance3D and child.material_override is StandardMaterial3D and child.material_override.emission_enabled:
				_rock_material = child.material_override
				_rock_glow_day = _rock_material.emission_energy_multiplier
				break
		if _rock_material == null:
			return
	_rock_material.emission_energy_multiplier = _rock_glow_day * (1.0 - 0.75 * night_w)

# --- Repères de jeu lisibles la nuit ------------------------------------------------
# Sous la lune et dans la brume de l'aube, ce qui se joue doit rester visible d'un
# coup d'œil : les éclats de la redescente gardent un halo doré (plus fort pour
# les éclats du Cri), les Stèles des vœux reçoivent une lampe votive. L'anneau du
# Cri est déjà additif et sans ombrage : il ressort seul sur le sol sombre.
const HALO_SHADER := preload("res://shaders/night_halo.gdshader")
var _night_mesh: ArrayMesh
var _night_material: ShaderMaterial
var _cry_night_material: ShaderMaterial

func _halo_card(size: float, cry: bool) -> MeshInstance3D:
	if _night_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var corners := [[Vector3(-0.5, -0.5, 0.0), Vector2(0, 1)], [Vector3(0.5, -0.5, 0.0), Vector2(1, 1)], [Vector3(0.5, 0.5, 0.0), Vector2(1, 0)], [Vector3(-0.5, 0.5, 0.0), Vector2(0, 0)]]
		for index in [0, 2, 1, 0, 3, 2]:
			st.set_normal(Vector3.BACK)
			st.set_uv(corners[index][1])
			st.add_vertex(corners[index][0])
		_night_mesh = st.commit()
		_night_mesh.custom_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))
		_night_material = ShaderMaterial.new()
		_night_material.shader = HALO_SHADER
		_night_material.set_shader_parameter("halo_color", Color("f1b95a"))
		_cry_night_material = _night_material.duplicate()
		_cry_night_material.set_shader_parameter("halo_color", Color("ffd36e"))
	var card := MeshInstance3D.new()
	card.name = "NightHalo"
	card.mesh = _night_mesh
	card.material_override = _cry_night_material if cry else _night_material
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card.scale = Vector3.ONE * size
	return card

func _update_night_marks() -> void:
	var dark := clampf(maxf(night_w, dawn_w * 0.6), 0.0, 1.0)
	if _night_material != null:
		_night_material.set_shader_parameter("strength", 0.55 * dark)
		_cry_night_material.set_shader_parameter("strength", 0.95 * dark)
	if dark < 0.01 or str(game.get("ascent_phase")) != "descent":
		return
	var shards = game.get("descent_shards")
	if shards is Array:
		for shard in shards:
			if is_instance_valid(shard) and shard is Node3D and not shard.has_node("NightHalo"):
				var cry: bool = shard.has_meta("cry")
				shard.add_child(_halo_card(1.3 if cry else 0.95, cry))
	var steles_node = game.get("steles")
	if steles_node != null and steles_node.get("steles") is Array:
		for stele in steles_node.steles:
			var root = stele.get("node")
			if is_instance_valid(root) and not root.has_node("VotiveLamp"):
				var lamp := OmniLight3D.new()
				lamp.name = "VotiveLamp"
				lamp.light_color = Color("ffc978")
				lamp.omni_range = 4.2
				lamp.light_energy = 1.6
				lamp.shadow_enabled = false
				lamp.position = Vector3(0.0, 0.2, 0.9)
				root.add_child(lamp)

# --- Éclair froid : une Fatalité --------------------------------------------------

func _on_summit(_index: int, _height: float) -> void:
	if bool(game.get("gods_bored")):
		return # Les dieux ne regardent plus : la nuit vient seule.
	var boulder = game.get("boulder")
	if not is_instance_valid(boulder):
		return
	strike(boulder.global_position + Vector3(0.0, 1.2, 0.0), 1.0 - 0.45 * _calm)
	divine_sign.emit("lightning")

func _on_fate_broken(_god: String, _rank: int) -> void:
	var boulder = game.get("boulder")
	if not is_instance_valid(boulder):
		return
	# La colère tombe dans la vallée, loin du rocher : le dieu frappe à côté.
	var rock: Vector3 = boulder.global_position
	strike(rock + Vector3(-34.0 + randf_range(-8.0, 8.0), -6.0, -46.0 + randf_range(-12.0, 12.0)), 0.7 * (1.0 - 0.5 * _calm), 70.0)
	divine_sign.emit("sky_lightning")

func strike(target: Vector3, intensity: float = 1.0, height: float = 34.0) -> void:
	if intensity <= 0.0:
		return
	var top := target + Vector3(randf_range(-7.0, 7.0), height, randf_range(-9.0, -3.0))
	var bolt := _build_bolt(top, target, intensity)
	game.add_child(bolt)
	_bolts.append({"node": bolt, "age": 0.0})
	flash = maxf(flash, 1.15 * intensity)
	_flash_light.global_position = target + Vector3(0.0, 4.0, 0.0)

func _build_bolt(top: Vector3, bottom: Vector3, intensity: float) -> Node3D:
	var root := Node3D.new()
	root.name = "FateBolt"
	var camera = game.get("follow_camera")
	var eye: Vector3 = camera.global_position if is_instance_valid(camera) else bottom + Vector3(0, 4, 10)
	var main_path := _jagged(top, bottom, 6, (top - bottom).length() * 0.16)
	var paths: Array = [main_path]
	# Deux branches qui s'éteignent dans le vide.
	for i in range(2):
		var start: Vector3 = main_path[14 + i * 16]
		var away := Vector3(randf_range(-1.0, 1.0), -0.8, randf_range(-0.6, 0.4)).normalized()
		var reach := (top - bottom).length() * 0.2
		paths.append(_jagged(start, start + away * reach, 4, reach * 0.18))
	var core := SurfaceTool.new()
	core.begin(Mesh.PRIMITIVE_TRIANGLES)
	var halo := SurfaceTool.new()
	halo.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(paths.size()):
		var width := 0.09 if k == 0 else 0.05
		_ribbon(core, paths[k], eye, width, Color(0.94, 0.96, 1.0, 1.0 * intensity))
		_ribbon(halo, paths[k], eye, width * 6.0, Color(0.55, 0.65, 1.0, 0.3 * intensity))
	var core_mesh := MeshInstance3D.new()
	core_mesh.mesh = core.commit()
	core_mesh.material_override = _bolt_material
	core_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(core_mesh)
	var halo_mesh := MeshInstance3D.new()
	halo_mesh.mesh = halo.commit()
	halo_mesh.material_override = _halo_material
	halo_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(halo_mesh)
	return root

# Tracé d'éclair par déplacement du point milieu : de grandes cassures, puis des
# petites, comme une vraie décharge. `depth` subdivisions, soit 2^depth segments.
func _jagged(from: Vector3, to: Vector3, depth: int, amplitude: float) -> Array:
	var axis := (to - from).normalized()
	var side_a := axis.cross(Vector3.FORWARD if absf(axis.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	var side_b := axis.cross(side_a).normalized()
	var points: Array = [from, to]
	var offset := amplitude
	for level in range(depth):
		var refined: Array = []
		for i in range(points.size() - 1):
			var a: Vector3 = points[i]
			var b: Vector3 = points[i + 1]
			refined.append(a)
			var mid := (a + b) * 0.5 + side_a * randf_range(-1.0, 1.0) * offset + side_b * randf_range(-0.5, 0.5) * offset
			refined.append(mid)
		refined.append(points[points.size() - 1])
		points = refined
		offset *= 0.52
	return points

func _ribbon(st: SurfaceTool, points: Array, eye: Vector3, width: float, color: Color) -> void:
	for i in range(points.size() - 1):
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var along := (b - a).normalized()
		var to_eye := (eye - (a + b) * 0.5).normalized()
		var side := along.cross(to_eye).normalized() * width * 0.5
		var taper := 1.0 - 0.5 * float(i) / float(points.size())
		var c := Color(color.r, color.g, color.b, color.a * taper)
		st.set_color(c)
		st.add_vertex(a - side)
		st.set_color(c)
		st.add_vertex(a + side)
		st.set_color(c)
		st.add_vertex(b + side)
		st.set_color(c)
		st.add_vertex(a - side)
		st.set_color(c)
		st.add_vertex(b + side)
		st.set_color(c)
		st.add_vertex(b - side)

func _update_bolts(delta: float) -> void:
	for i in range(_bolts.size() - 1, -1, -1):
		var entry: Dictionary = _bolts[i]
		var node: Node3D = entry.node
		entry.age = float(entry.age) + delta
		if not is_instance_valid(node) or float(entry.age) >= BOLT_LIFE:
			if is_instance_valid(node):
				node.queue_free()
			_bolts.remove_at(i)
			continue
		# Deux battements puis extinction, comme un vrai éclair.
		var age := float(entry.age)
		node.visible = age < 0.08 or (age > 0.13 and age < 0.3) or (age > 0.36 and age < 0.42)

# --- Rayon d'or : une faveur -------------------------------------------------------

func _on_offering(_god: String) -> void:
	var boulder = game.get("boulder")
	if not is_instance_valid(boulder):
		return
	golden_ray(boulder.global_position)
	divine_sign.emit("ray")

func golden_ray(ground: Vector3) -> void:
	var ray := MeshInstance3D.new()
	ray.name = "FavorRay"
	ray.mesh = _ray_mesh(1.5, 4.8, 38.0)
	var material := ShaderMaterial.new()
	material.shader = RAY_SHADER
	material.set_shader_parameter("ray_color", GOLD)
	material.set_shader_parameter("strength", 0.0)
	ray.material_override = material
	ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.add_child(ray)
	ray.global_position = ground + Vector3(0.0, -0.6, 0.0)
	# Le rayon tombe du côté du soleil, légèrement incliné.
	ray.rotation = Vector3(deg_to_rad(-7.0), 0.0, deg_to_rad(9.0))
	_rays.append({"node": ray, "age": 0.0, "material": material})
	ray_glow = 1.0

func _ray_mesh(bottom_radius: float, top_radius: float, height: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 20
	for i in range(sides):
		var a0 := TAU * float(i) / float(sides)
		var a1 := TAU * float(i + 1) / float(sides)
		var n0 := Vector3(cos(a0), 0.0, sin(a0))
		var n1 := Vector3(cos(a1), 0.0, sin(a1))
		var b0 := n0 * bottom_radius
		var b1 := n1 * bottom_radius
		var t0 := n0 * top_radius + Vector3(0.0, height, 0.0)
		var t1 := n1 * top_radius + Vector3(0.0, height, 0.0)
		for v in [[b0, n0, 0.0], [t0, n0, 1.0], [t1, n1, 1.0], [b0, n0, 0.0], [t1, n1, 1.0], [b1, n1, 0.0]]:
			st.set_normal(v[1])
			st.set_uv(Vector2(0.0, float(v[2])))
			st.add_vertex(v[0])
	return st.commit()

func _update_rays(delta: float) -> void:
	for i in range(_rays.size() - 1, -1, -1):
		var entry: Dictionary = _rays[i]
		var node: Node3D = entry.node
		entry.age = float(entry.age) + delta
		if not is_instance_valid(node) or float(entry.age) >= RAY_LIFE:
			if is_instance_valid(node):
				node.queue_free()
			_rays.remove_at(i)
			continue
		var age := float(entry.age)
		var strength := smoothstep(0.0, 0.25, age) * (1.0 - smoothstep(1.0, RAY_LIFE, age))
		(entry.material as ShaderMaterial).set_shader_parameter("strength", strength)

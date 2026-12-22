extends SceneTree

# Effets vivants (scripts/world_effects.gd) : poussière fondue au sol, éclats et
# couronne d'impact à la chute, brume seulement dans la vallée, rayons éteints la
# nuit, tout coupé ou réduit en qualité Faible.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/world_effects_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]

var failures: Array[String] = []
var game
var effects
var frames := 0
var stashed := {}

func _process(_delta: float) -> bool:
	frames += 1
	if frames == 1:
		_stash_player_saves()
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
	if frames == 30:
		effects = game.push_feedback.effects
		_expect(is_instance_valid(effects), "les effets sont dans la scène")
		if is_instance_valid(effects):
			_check_dust()
			_check_unborn()
			_check_impacts()
			_check_air()
			_check_quality()
		_restore_player_saves()
		for failure in failures:
			printerr("WORLD_EFFECTS_TEST_FAIL: " + failure)
		if failures.is_empty():
			print("WORLD_EFFECTS_TEST_OK")
		quit(0 if failures.is_empty() else 1)
	return false

func _check_dust() -> void:
	for dust in [game.dust_particles, game.push_feedback.step_dust]:
		var material := (dust.mesh as QuadMesh).material as StandardMaterial3D
		_expect(material.proximity_fade_enabled, "%s : fondue au contact du sol" % dust.name)
		_expect(material.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL, "%s : éclairée par le soleil" % dust.name)
		_expect(dust.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s : sans ombre portée" % dust.name)
	_expect(game.find_child("BiomeAtmosphere", true, false) == null and effects.motes.visible, "un seul nuage de grains dans l'air")

# Une particule pas encore née est dessinée en noir à l'origine de son émetteur.
func _check_unborn() -> void:
	var seen := 0
	for particles: CPUParticles3D in game.find_children("*", "CPUParticles3D", true, false):
		seen += 1
		if particles.one_shot:
			_expect(is_equal_approx(particles.explosiveness, 1.0), "%s : tout naît à la même image" % particles.name)
		else:
			_expect(particles.preprocess >= particles.lifetime, "%s : démarre avec une vie d'avance" % particles.name)
	_expect(seen >= 8, "émetteurs trouvés (%d)" % seen)
	# L'élan ne touche plus au nombre de volutes.
	var amount: int = game.dust_particles.amount
	game.active_push = true
	for momentum in [0.0, 50.0, 100.0]:
		game.push_momentum = momentum
		game._physics_process(0.11)
		_expect(game.dust_particles.amount == amount, "le nuage du rocher garde son nombre de volutes")
	game.active_push = false
	game.push_momentum = 0.0

func _check_impacts() -> void:
	var before: int = effects.next_burst
	game.fall_bounce.emit(0, 0.0)
	var burst: Node3D = effects.bursts[before]
	_expect(burst.get_node("Dust").emitting and burst.get_node("Chips").emitting, "un rebond lève poussière et éclats")
	_expect(burst.global_position.distance_to(game.boulder.global_position) < 1.5, "au point de choc")
	game.push_feedback.on_fall_impact()
	_expect(effects.next_burst != before, "l'arrivée au pied a son impact")
	for i in range(20):
		effects.impact(Vector3.ZERO, 1.0)
	_expect(effects.bursts.size() == effects.BURST_POOL, "réserve d'impacts fixe")

func _check_air() -> void:
	for camera_z in [0.0, -900.0, -9000.0]:
		effects.place_air(Vector3(0.0, 10.0, camera_z))
		var path: float = game.zone._surface_height(camera_z)
		for mist in effects.mists:
			var half: float = mist.mesh.get_aabb().size.x * 0.5
			_expect(mist.global_position.x + half < -25.0, "la brume reste dans la vallée")
			_expect(mist.global_position.y < path - 15.0, "la brume reste sous le chemin")
		for shaft in effects.shafts:
			_expect(shaft.global_position.z < camera_z and shaft.global_position.z > camera_z - 120.0, "les rayons sont devant la caméra")
	effects.tint_air()
	var sun_energy: float = game.sun_light.light_energy
	_expect(_shaft_strength() > 0.1, "rayons visibles de jour")
	game.sun_light.light_energy = 0.0
	effects.tint_air()
	_expect(is_zero_approx(_shaft_strength()), "pas de rayon sans soleil")
	game.sun_light.light_energy = sun_energy
	effects.set_light(0.0)
	effects.tint_air()
	_expect(is_zero_approx(_shaft_strength()), "set_light(0) éteint les rayons")
	effects.set_light(1.0)

func _shaft_strength() -> float:
	return float((effects.shafts[0].material_override as ShaderMaterial).get_shader_parameter("strength"))

func _check_quality() -> void:
	var quality: int = game.quality_preset
	game.quality_preset = 0
	effects._process(0.016)
	_expect(not effects.shafts[0].visible and not effects.drift.visible and not effects.motes.visible, "qualité Faible : ni rayons, ni feuilles, ni grains")
	_expect(effects.mists.filter(func(m): return m.visible).size() == 1, "qualité Faible : une seule nappe de brume")
	# Chaque préréglage dessine moins de grandes transparences que le suivant.
	var shafts_seen: Array[int] = []
	var mists_seen: Array[int] = []
	for preset in range(3):
		game.quality_preset = preset
		effects._process(0.016)
		shafts_seen.append(effects.shafts.filter(func(s): return s.visible).size())
		mists_seen.append(effects.mists.filter(func(m): return m.visible).size())
	_expect(shafts_seen[0] == 0 and shafts_seen[1] in [3, 4] and shafts_seen[2] == effects.SHAFT_COUNT, "rayons par qualité : %s" % [shafts_seen])
	_expect(mists_seen == ([1, 1, 2] as Array[int]), "nappes de brume par qualité : %s" % [mists_seen])
	game.quality_preset = quality
	effects._process(0.016)
	_expect(quality == 0 or effects.shafts.any(func(s): return s.visible), "les effets reviennent avec la qualité")

func _expect(condition: bool, message: String) -> void:
	if not condition and not failures.has(message):
		failures.append(message)

func _stash_player_saves() -> void:
	for path in SAVE_FILES:
		if FileAccess.file_exists(path):
			stashed[path] = FileAccess.get_file_as_bytes(path)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _restore_player_saves() -> void:
	for path in SAVE_FILES:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for path in stashed.keys():
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file:
			file.store_buffer(stashed[path])

extends SceneTree

# Test headless du nouveau Sisyphe (V15.62, sisyphus_rig.gd) : mannequin CC0
# animé et habillé, sans primitive ; poussée animée en montée, marche puis course
# à la redescente ; anciens pivots (bras, jambes, bassin) recalés sur les os, pour
# que les pièces de la Forge suivent le corps ; pieds au sol.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/sisyphus_rig_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]

var failures: Array[String] = []
var game
var rig
var step := 0
var timer := 0.0
var stashed := {}
var seen := {}
var walk_z := 0.0

func _process(delta: float) -> bool:
	match step:
		0:
			_stash_player_saves()
			game = load("res://scenes/main.tscn").instantiate()
			root.add_child(game)
			game.tutorial_panel.visible = false
			game.cadence_autoplay = true
			rig = game.sisyphus
			_expect(rig != null and rig.get("skeleton") is Skeleton3D, "Sisyphe doit être porté par un squelette animé")
			_place(595.0)
			game.stamina = 100000.0
			game.push_momentum = 100.0
			game.active_push = true
			step = 1
		1:
			timer += delta
			if game.event_panel.visible:
				game.event_panel.visible = false
			game.active_push = true
			if timer > 1.5:
				_check_body()
				seen[String(rig.current)] = true
				_expect(String(rig.current) == "Push", "en montée, Sisyphe joue la poussée (vu : %s)" % rig.current)
				_check_pivots()
				_check_feet()
				game.summit_count = maxi(1, game.summit_count)
				game._begin_fall()
				timer = 0.0
				step = 2
		2:
			timer += delta
			if timer > 0.1:
				game._begin_descent()
				walk_z = game.descent_from_z
				timer = 0.0
				step = 3
		3:
			# Redescente lente puis rapide : marche, puis course.
			timer += delta
			if game.ascent_phase == "descent":
				# Position imposée à chaque image (main.gd avance aussi de son côté).
				var pace := 1.2 if timer < 1.2 else 6.0
				walk_z = minf(game.descent_to_z - 0.5, walk_z + pace * delta)
				game.descent_z = walk_z
				if timer > 0.9 and timer < 1.2:
					seen["walk_" + String(rig.current)] = true
				if timer > 2.1:
					seen["run_" + String(rig.current)] = true
			if timer > 2.3:
				_expect(seen.has("walk_Walk"), "à 1,2 m/s, Sisyphe marche (vu : %s)" % str(seen.keys()))
				_expect(seen.has("run_Sprint") or seen.has("run_Jog_Fwd"), "à 6 m/s, Sisyphe court (vu : %s)" % str(seen.keys()))
				_check_pivots()
				_restore_player_saves()
				if failures.is_empty():
					print("SISYPHUS_RIG_TEST_OK")
					quit(0)
				else:
					for failure in failures:
						printerr("SISYPHUS_RIG_TEST_FAIL: " + failure)
					quit(1)
	return false

func _check_body() -> void:
	var skeleton: Skeleton3D = rig.skeleton
	for part in ["Mannequin", "Exomis", "Skirt"]:
		var node := skeleton.find_child(part, true, false) as MeshInstance3D
		_expect(node != null and node.mesh != null and node.mesh.get_surface_count() > 0, "le corps a sa pièce %s" % part)
		if node:
			_expect(node.skin != null, "%s est déformé par le squelette" % part)
	for part in ["Hair", "Beard", "Nose"]:
		_expect(skeleton.find_child(part, true, false) != null, "la tête a %s" % part)
	for node in rig.find_children("*", "MeshInstance3D", true, false):
		_expect(not (node.mesh is PrimitiveMesh), "pas de primitive sur Sisyphe (%s)" % node.name)

func _check_pivots() -> void:
	var skeleton: Skeleton3D = rig.skeleton
	var pairs := [[game.sisyphus_left_arm, "DEF-upper_arm.L"], [game.sisyphus_right_arm, "DEF-upper_arm.R"],
			[game.sisyphus_left_leg, "DEF-thigh.L"], [game.sisyphus_right_leg, "DEF-thigh.R"]]
	for pair in pairs:
		var pivot: Node3D = pair[0]
		var bone := skeleton.find_bone(pair[1])
		var bone_pos := skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
		_expect(pivot.global_position.distance_to(bone_pos) < 0.05, "le pivot %s suit l'os %s" % [pivot.name, pair[1]])
	# Le gantelet de la Forge part de l'épaule vers -Z du pivot : il doit longer le bras.
	var arm: Node3D = game.sisyphus_left_arm
	var forearm := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("DEF-forearm.L")).origin
	var along := (arm.global_transform * Vector3(0.0, 0.0, -0.2)).distance_to(arm.global_position.lerp(forearm, 0.2 / maxf(0.01, arm.global_position.distance_to(forearm))))
	_expect(along < 0.05, "le gantelet longe le bras (écart %.3f)" % along)

func _check_feet() -> void:
	var skeleton: Skeleton3D = rig.skeleton
	var lowest := INF
	for bone_name in ["DEF-toe.L", "DEF-toe.R", "DEF-foot.L", "DEF-foot.R"]:
		var p := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone_name)).origin
		lowest = minf(lowest, p.y)
	var ground: float = rig.global_position.y
	_expect(absf(lowest - ground) < 0.3, "les pieds restent près du sol (écart %.2f)" % (lowest - ground))

func _place(distance: float) -> void:
	game.distance_m = distance
	var z: float = game.BOULDER_START_Z - distance * game.WORLD_Z_PER_METER
	var surface: float = 0.6 + (1.0 - z) * game.CLIMB_SLOPE
	game.boulder.global_position = Vector3(0.15, surface + 0.95, z)
	game.boulder.linear_velocity = Vector3.ZERO
	game.last_boulder_z = z
	game.boulder_peak_z = z
	game.cycle_peak_z = z

func _expect(condition: bool, message: String) -> void:
	if not condition:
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

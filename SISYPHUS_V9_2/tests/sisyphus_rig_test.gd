extends SceneTree

# Test headless du nouveau Sisyphe (V15.62, sisyphus_rig.gd ; corps continu V15.74) : corps CC0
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
var head_low := INF
var head_high := -INF
var fresh_head := 0.0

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
			# Assez loin sous le premier sommet (600 m) pour pousser 3 s sans l'atteindre.
			_place(330.0)
			game.stamina = 100000.0
			game.push_momentum = 100.0
			game.active_push = true
			step = 1
		1:
			timer += delta
			if game.event_panel.visible:
				game.event_panel.visible = false
			game.active_push = true
			if timer > 0.5:
				# Les retouches de pose ne s'accumulent pas d'une image à l'autre.
				var sk: Skeleton3D = rig.skeleton
				var head_y := sk.get_bone_global_pose(sk.find_bone("Head")).origin.y
				head_low = minf(head_low, head_y)
				head_high = maxf(head_high, head_y)
			if timer > 1.5:
				_expect(head_high - head_low < 0.25, "la tête reste stable pendant la poussée (écart %.2f m)" % (head_high - head_low))
				_check_body()
				seen[String(rig.current)] = true
				_expect(String(rig.current) == "Push", "en montée, Sisyphe joue la poussée (vu : %s)" % rig.current)
				_check_pivots()
				_check_feet()
				_check_palms()
				_check_skirt()
				fresh_head = _head_height()
				timer = 0.0
				step = 10
		10:
			# « Le corps parle » : à bout de souffle, il se penche et plie les genoux.
			timer += delta
			if game.event_panel.visible:
				game.event_panel.visible = false
			game.active_push = true
			game.stamina = game._max_stamina() * 0.2
			if timer > 1.6:
				var tired_head := _head_height()
				_expect(tired_head < fresh_head - 0.03, "fatigué, Sisyphe se penche davantage (tête %.2f, frais %.2f)" % [tired_head, fresh_head])
				_check_feet()
				game.stamina = 100000.0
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
				_check_skirt()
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
	for part in ["BodyMesh", "Exomis", "Sash", "Leather", "Hair", "Beard", "Eyes", "Eyebrows"]:
		var node := skeleton.find_child(part, true, false) as MeshInstance3D
		_expect(node != null and node.mesh != null and node.mesh.get_surface_count() > 0, "le corps a sa pièce %s" % part)
		if node:
			_expect(node.skin != null, "%s est déformé par le squelette" % part)
	# V15.74 : un seul corps continu (plus de rotules du mannequin articulé).
	var body_mesh := skeleton.find_child("BodyMesh", true, false) as MeshInstance3D
	if body_mesh:
		_expect(body_mesh.mesh.get_surface_count() == 1, "le corps est d'un seul tenant (%d surfaces)" % body_mesh.mesh.get_surface_count())
		var material := body_mesh.mesh.surface_get_material(0) as StandardMaterial3D
		_expect(material != null and material.albedo_texture != null and material.normal_texture != null, "la peau a sa texture et son relief")
	# Animations recalées : le bassin garde la hauteur du corps.
	var pelvis := skeleton.find_bone("pelvis")
	var pelvis_y := (skeleton.get_bone_global_pose(pelvis).origin.y) if pelvis >= 0 else 0.0
	_expect(pelvis_y > 0.6 and pelvis_y < 1.05, "le bassin reste à hauteur de hanche en poussée (%.2f)" % pelvis_y)
	# La tête et la barbe suivent le cou : la barbe reste sous les yeux.
	var head := skeleton.find_bone("Head")
	var head_y := skeleton.get_bone_global_pose(head).origin.y
	var rest_head_y := skeleton.get_bone_global_rest(head).origin.y
	_expect(head_y < rest_head_y - 0.05, "Sisyphe se penche sur le rocher (tête %.2f, au repos %.2f)" % [head_y, rest_head_y])
	for node in rig.find_children("*", "MeshInstance3D", true, false):
		_expect(not (node.mesh is PrimitiveMesh), "pas de primitive sur Sisyphe (%s)" % node.name)

func _check_pivots() -> void:
	var skeleton: Skeleton3D = rig.skeleton
	var pairs := [[game.sisyphus_left_arm, "upperarm_l"], [game.sisyphus_right_arm, "upperarm_r"],
			[game.sisyphus_left_leg, "thigh_l"], [game.sisyphus_right_leg, "thigh_r"]]
	for pair in pairs:
		var pivot: Node3D = pair[0]
		var bone := skeleton.find_bone(pair[1])
		var bone_pos := skeleton.global_transform * skeleton.get_bone_global_pose(bone).origin
		_expect(pivot.global_position.distance_to(bone_pos) < 0.05, "le pivot %s suit l'os %s" % [pivot.name, pair[1]])
	# Le gantelet de la Forge part de l'épaule vers -Z du pivot : il doit longer le bras.
	var arm: Node3D = game.sisyphus_left_arm
	var forearm := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("lowerarm_l")).origin
	var along := (arm.global_transform * Vector3(0.0, 0.0, -0.2)).distance_to(arm.global_position.lerp(forearm, 0.2 / maxf(0.01, arm.global_position.distance_to(forearm))))
	_expect(along < 0.05, "le gantelet longe le bras (écart %.3f)" % along)

func _head_height() -> float:
	var skeleton: Skeleton3D = rig.skeleton
	var p := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("Head")).origin
	return p.y - rig.global_position.y

## V16.04 : le pied d'appui touche le chemin visible (avant, tout le corps flottait à
## 40 cm du sol en poussée ; la mesure se faisait depuis la racine, pas depuis le sol).
func _check_feet() -> void:
	var skeleton: Skeleton3D = rig.skeleton
	var gap := INF
	for bone_name in ["ball_l", "ball_r"]:
		var p := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(bone_name)).origin
		gap = minf(gap, p.y - float(game._surface_y(p.z)))
	_expect(gap > -0.05 and gap < 0.08, "le pied d'appui est posé sur le chemin (écart %.2f m)" % gap)

## Les paumes touchent la roche visible, sans que la tête y entre.
func _check_palms() -> void:
	var skeleton: Skeleton3D = rig.skeleton
	var rock: MeshInstance3D = rig._rock()
	_expect(rock != null, "le rocher visible est trouvé")
	if rock == null:
		return
	var ahead: Vector3 = -rig.global_basis.z.normalized()
	for side in ["l", "r"]:
		_expect(float(rig._palms[side].weight) > 0.9, "la main %s est posée sur le rocher" % side)
		var hand := skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("hand_" + side)).origin
		var contact: Vector3 = rig.to_global(rig._palms[side].point)
		_expect(hand.distance_to(contact) < 0.2, "le poignet %s est contre le point d'appui (%.2f m)" % [side, hand.distance_to(contact)])
	var head := skeleton.global_transform * (skeleton.get_bone_global_pose(skeleton.find_bone("Head")) * Vector3(0.0, 0.1, 0.0))
	var hit: Dictionary = rig._touch(rock, head - ahead * 0.6, ahead)
	if not hit.is_empty():
		var room := (hit.position as Vector3).distance_to(head - ahead * 0.6) - 0.6
		_expect(room > 0.05, "la tête reste hors de la roche (%.2f m)" % room)

## La jupe suit les jambes : aucun genou ne traverse les os de l'étoffe, rien ne s'envole.
func _check_skirt() -> void:
	var skeleton: Skeleton3D = rig.skeleton
	var pelvis := skeleton.get_bone_global_pose(skeleton.find_bone("pelvis")).origin
	for c in rig.skirt.columns:
		var bone := skeleton.find_bone("skirt_%d_1" % c)
		_expect(bone >= 0, "os de jupe %d" % c)
		var p := skeleton.get_bone_global_pose(bone).origin
		_expect(p.is_finite() and p.distance_to(pelvis) < 0.7, "la jupe reste autour du bassin (colonne %d, %.2f m)" % [c, p.distance_to(pelvis)])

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

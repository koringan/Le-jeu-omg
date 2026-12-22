extends SceneTree

# Test headless (V15.95) : les outils de la Forge se voient sur le corps du kit
# (scripts/forge.gd, apply_visuals). Avant : cylindres sur les pivots des bras et des
# jambes, boîtes pour le harnais. Maintenant : gantelets, jambières et harnais moulés sur
# le corps (coques skinnées qui suivent la poussée), levier tourné porté par le haut du dos.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/forge_visuals_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]
const PIECES := ["ForgeGauntlet", "ForgeGreave", "ForgeHarness"]

var failures: Array[String] = []
var game
var f := 0
var stashed := {}
var low_counts := {}

func _process(_delta: float) -> bool:
	f += 1
	if f == 1:
		_stash_player_saves()
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
	if f == 20:
		_forge(1)
		var skeleton := _skeleton()
		_expect(skeleton != null, "corps du kit chargé")
		if skeleton != null:
			for piece in PIECES:
				var node := skeleton.get_node_or_null(piece) as MeshInstance3D
				low_counts[piece] = _vertices(node)
	if f == 22:
		_forge(3)
		_forge(3)
	if f == 24:
		var skeleton := _skeleton()
		if skeleton != null:
			var marks := {}
			for bone in ["pelvis", "neck_01", "lowerarm_l", "hand_l", "calf_l", "foot_l"]:
				marks[bone] = skeleton.get_bone_global_rest(skeleton.find_bone(bone)).origin
			for piece in PIECES:
				var nodes := skeleton.find_children(piece, "MeshInstance3D", false, false)
				_expect(nodes.size() == 1, "%s : une seule pièce après deux forges (%d)" % [piece, nodes.size()])
				var node := skeleton.get_node_or_null(piece) as MeshInstance3D
				if node == null:
					failures.append("%s absent du squelette" % piece)
					continue
				_expect(not (node.mesh is PrimitiveMesh), "%s : pas une primitive" % piece)
				_expect(node.skin != null and node.skeleton == NodePath(".."), "%s : moulé et skinné sur le corps" % piece)
				_expect(_vertices(node) > low_counts.get(piece, 0), "%s grandit avec le palier (%d > %d)" % [piece, _vertices(node), low_counts.get(piece, 0)])
				var box := node.mesh.get_aabb()
				match piece:
					"ForgeGauntlet":
						# Sur les avant-bras, entre coude et poignet.
						var elbow: float = absf(marks.lowerarm_l.x)
						var wrist: float = absf(marks.hand_l.x)
						_expect(box.end.x > elbow and box.end.x < wrist + 0.02, "gantelet sur l'avant-bras (x %.2f)" % box.end.x)
						_expect(box.position.x < -elbow, "gantelet sur les deux bras")
					"ForgeGreave":
						_expect(box.position.y > marks.foot_l.y and box.end.y < marks.calf_l.y + 0.01, "jambière sur le tibia (%.2f → %.2f)" % [box.position.y, box.end.y])
					"ForgeHarness":
						_expect(box.position.y > marks.pelvis.y and box.end.y < marks.neck_01.y + 0.12, "harnais sur le buste, sangles par-dessus les épaules")
			var mount := skeleton.get_node_or_null("ForgeLeverMount") as BoneAttachment3D
			_expect(mount != null and mount.bone_name == "spine_03", "levier porté par le haut du dos")
			var lever := mount.get_node_or_null("ForgeLever") as MeshInstance3D if mount != null else null
			_expect(lever != null and not (lever.mesh is PrimitiveMesh), "levier tourné, pas un cylindre")
			if lever != null:
				var spine: Vector3 = (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone("spine_03"))).origin
				_expect(lever.global_position.distance_to(spine) < 0.4, "levier contre le dos (%.2f m)" % lever.global_position.distance_to(spine))
		for arm in [game.sisyphus_left_arm, game.sisyphus_right_arm]:
			if is_instance_valid(arm):
				_expect(arm.get_node_or_null("ForgeGauntlet") == null, "plus de cylindre sur le pivot du bras")
		_expect(_primitives(game.sisyphus) == 0, "aucune primitive nue sur Sisyphe (%d)" % _primitives(game.sisyphus))
		_forge(0)
	if f == 26:
		var skeleton := _skeleton()
		if skeleton != null:
			for piece in PIECES + ["ForgeLeverMount"]:
				_expect(skeleton.get_node_or_null(piece) == null, "%s retiré sans outil" % piece)
		_restore_player_saves()
		if failures.is_empty():
			print("FORGE_VISUALS_TEST_OK")
			quit(0)
		else:
			for failure in failures:
				printerr("FORGE_VISUALS_TEST_FAIL: " + failure)
			quit(1)
	return false

func _forge(tier: int) -> void:
	for slot in ["mains", "pieds", "levier", "harnais"]:
		game.tools[slot] = tier
	game._apply_tool_visuals()

func _skeleton() -> Skeleton3D:
	var found: Array = game.sisyphus.find_children("*", "Skeleton3D", true, false)
	return found[0] if not found.is_empty() else null

func _vertices(node: MeshInstance3D) -> int:
	if node == null or node.mesh == null or node.mesh.get_surface_count() == 0:
		return 0
	return (node.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()

func _primitives(node: Node) -> int:
	var count := 0
	for child in node.find_children("*", "MeshInstance3D", true, false):
		if (child as MeshInstance3D).mesh is PrimitiveMesh and not child.has_meta("primitive_ok"):
			count += 1
	return count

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
		file.store_buffer(stashed[path])

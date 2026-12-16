extends SceneTree

# V15.30 — DA « Une journée d'Hellade », lot 3 : aucune primitive Godot nue
# (BoxMesh, CylinderMesh, SphereMesh, CapsuleMesh, PrismMesh, TorusMesh) ne doit
# être visible à moins de 50 m du rocher. Les particules, les éléments masqués
# et les nœuds marqués « primitive_ok » (méta) sont ignorés.

const SAVE_PATH := "user://sisyphus_save.json"
const RADIUS := 50.0
var game: Node
var frames := 0
var failures: Array[String] = []

func _initialize() -> void:
	for path in [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)

func _is_primitive(mesh: Mesh) -> bool:
	return mesh is BoxMesh or mesh is CylinderMesh or mesh is SphereMesh or mesh is CapsuleMesh or mesh is PrismMesh or mesh is TorusMesh

func _visible_in_tree(node: Node) -> bool:
	var n := node
	while n != null:
		if n is Node3D and not (n as Node3D).visible:
			return false
		if n.has_meta("primitive_ok"):
			return false
		n = n.get_parent()
	return true

func _audit(node: Node, center: Vector3) -> void:
	for child in node.get_children():
		_audit(child, center)
	if node is MeshInstance3D and node.mesh and _is_primitive(node.mesh) and _visible_in_tree(node):
		if (node as Node3D).global_position.distance_to(center) < RADIUS:
			failures.append("%s (%s)" % [str(node.get_path()).replace("/root/", ""), node.mesh.get_class()])
	elif node is MultiMeshInstance3D and node.multimesh and node.multimesh.mesh and _is_primitive(node.multimesh.mesh) and _visible_in_tree(node):
		# En mode headless, les positions des instances ne sont pas conservées :
		# un MultiMesh de primitives le long du chemin compte comme visible.
		var mm: MultiMesh = node.multimesh
		failures.append("%s (%s ×%d)" % [str(node.get_path()).replace("/root/", ""), mm.mesh.get_class(), mm.instance_count])

func _process(_delta: float) -> bool:
	frames += 1
	if frames == 30:
		_audit(game, game.boulder.global_position)
		var unique := {}
		for f in failures:
			unique[f] = true
		for f in unique.keys():
			print("PRIMITIVE : ", f)
		if failures.is_empty():
			print("PRIMITIVE_AUDIT_TEST_OK")
		else:
			print("ÉCHEC : %d primitives nues visibles près du rocher" % unique.size())
		return true
	return false

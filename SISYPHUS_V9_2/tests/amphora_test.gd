extends SceneTree

# Test headless (V15.84) : l'amphore d'offrande est une céramique tournée et peinte
# (scripts/amphora.gd + shaders/pottery.gdshader), plus la terre cuite orange unie
# et lumineuse que le PC voyait « en plastique ». Le décor dépend du u de chaque
# colonne : on vérifie que le tour a bien un u par colonne et des normales sortantes,
# puis qu'une offrande posée sur le chemin utilise cette amphore.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/amphora_test.gd

const Amphora = preload("res://scripts/amphora.gd")
const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]

var failures: Array[String] = []
var game
var f := 0
var stashed := {}

func _process(_delta: float) -> bool:
	f += 1
	if f == 1:
		_check_mesh()
		_stash_player_saves()
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
		game.tutorial_panel.visible = false
	if f == 20:
		var before: int = game.hazards.items.size()
		game.hazards._spawn("offering", 0.0, float(game.BOULDER_START_Z) - 30.0)
		_expect(game.hazards.items.size() == before + 1, "l'offrande est posée sur le chemin")
		if game.hazards.items.size() == before + 1:
			var node: Node3D = game.hazards.items[-1]["node"]
			var amphora := node.get_node_or_null("Amphora") as MeshInstance3D
			_expect(amphora != null, "l'offrande porte une amphore nommée Amphora")
			if amphora != null:
				_expect(amphora.mesh == Amphora.mesh(), "l'offrande réutilise le maillage partagé de l'amphore")
				_expect(amphora.material_override == null, "pas de matériau unique par-dessus le décor peint")
	if f == 24:
		_restore_player_saves()
		if failures.is_empty():
			print("AMPHORA_TEST_OK")
			quit(0)
		else:
			for failure in failures:
				printerr("AMPHORA_TEST_FAIL: " + failure)
			quit(1)
	return false

func _check_mesh() -> void:
	var mesh: ArrayMesh = Amphora.mesh()
	_expect(mesh.get_surface_count() == 2, "deux surfaces : panse peinte et anses au vernis")
	var body := mesh.surface_get_material(0) as ShaderMaterial
	_expect(body != null and body.shader != null and body.shader.resource_path == "res://shaders/pottery.gdshader",
		"la panse est peinte par shaders/pottery.gdshader")
	var aabb := mesh.get_aabb()
	_expect(absf(aabb.size.y - Amphora.HEIGHT) < 0.02, "hauteur %.2f m (attendu %.2f)" % [aabb.size.y, Amphora.HEIGHT])
	var handle_verts: PackedVector3Array = mesh.surface_get_arrays(1)[Mesh.ARRAY_VERTEX]
	var left := 0.0
	var right := 0.0
	for v in handle_verts:
		left = minf(left, v.x)
		right = maxf(right, v.x)
	_expect(left < -0.25 and right > 0.25, "anses de part et d'autre du col (%.2f à %.2f m)" % [left, right])
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var columns := {}
	var inward := 0
	for i in verts.size():
		columns[snappedf(uvs[i].x, 0.0001)] = true
		var radial := Vector3(verts[i].x, 0.0, verts[i].z)
		if absf(verts[i].y - 0.55) < 0.001 and radial.length() > 0.2 and normals[i].dot(radial) <= 0.0:
			inward += 1
	_expect(columns.size() >= 40, "un u par colonne autour de la panse (%d valeurs)" % columns.size())
	_expect(inward == 0, "normales sortantes sur la panse (%d rentrantes)" % inward)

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

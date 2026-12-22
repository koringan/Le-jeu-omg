extends SceneTree

# Test headless (prototype chantier libre, fil terrain) : le décor du col éboulé
# (scripts/pass_scenery.gd). Blocs posés au sol en travers du chemin, marche hors du
# chemin jusqu'aux talus, blocs contournés, muret de soutènement qui monte par
# assises, dépôt avec ses deux poteaux pour les torches, aucune primitive.
# Le rendu se juge à l'image.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/pass_scenery_test.gd

const PassScenery := preload("res://scripts/pass_scenery.gd")
const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]

var failures: Array[String] = []
var game
var scenery
var col_z := 0.0
var f := 0
var stashed := {}

func _process(_delta: float) -> bool:
	f += 1
	if f == 1:
		_stash_player_saves()
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
	if f == 20:
		col_z = float(game.BOULDER_START_Z) - 600.0 * float(game.WORLD_Z_PER_METER)
		scenery = PassScenery.new()
		game.add_child(scenery)
		scenery.build(game.zone, col_z, 4243, 5)
		_check_blocks()
		_check_walk()
		_check_wall()
		_check_assets()
		scenery.break_block(0)
		_expect(scenery.is_broken(0) and not scenery.block_node(0).visible, "un bloc cassé disparaît")
		var freed: Vector3 = scenery.clamp_walk(scenery.block_position(0))
		_expect(freed.distance_to(scenery.block_position(0)) < 0.6, "un bloc cassé ne gêne plus la marche")
		scenery.clear()
	if f == 22:
		_expect(scenery.get_child_count() == 0, "clear() vide le col (%d)" % scenery.get_child_count())
		# Col 6 : 14 blocs en 3 rangées, dépôt 14 m en aval ; le muret se bâtit juste avant lui.
		scenery.build(game.zone, col_z, 4831, 14, 14.0)
		_expect(scenery.block_count() == 14, "col 6 : 14 blocs (%d)" % scenery.block_count())
		var deepest := col_z
		for i in range(scenery.block_count()):
			deepest = minf(deepest, scenery.block_position(i).z)
		_expect(deepest < col_z - 4.0 and deepest > col_z - 7.5, "col 6 : rangées en profondeur (%.1f)" % (deepest - col_z))
		_expect(scenery.clamp_walk(Vector3(0.0, 0.0, deepest - 0.6)).z < deepest, "col 6 : on passe derrière la dernière rangée")
		var depot: Vector3 = scenery.depot_position()
		_expect(absf(depot.z - (col_z + 14.0)) < 0.01, "col 6 : dépôt à 14 m")
		_expect(scenery.clamp_walk(depot + Vector3(0.0, 0.0, 1.5)).z > depot.z + 1.0, "col 6 : on contourne le dépôt")
		_expect(absf(scenery.wall_slot(7).z - depot.z) < 4.0, "col 6 : muret près du dépôt")
		scenery.clear()
	if f == 24:
		_restore_player_saves()
		if failures.is_empty():
			print("PASS_SCENERY_TEST_OK")
			quit(0)
		else:
			for failure in failures:
				printerr("PASS_SCENERY_TEST_FAIL: " + failure)
			quit(1)
	return false

func _check_blocks() -> void:
	_expect(scenery.block_count() == 5, "cinq blocs (%d)" % scenery.block_count())
	for i in range(scenery.block_count()):
		var node: MeshInstance3D = scenery.block_node(i)
		var p: Vector3 = scenery.block_position(i)
		_expect(is_instance_valid(node) and node.is_inside_tree(), "bloc %d : un nœud dans l'arbre" % i)
		_expect(absf(p.x) <= 3.6 and p.z < col_z and p.z > col_z - 4.0, "bloc %d en travers du chemin, au-delà du col (%s)" % [i, p])
		var box: AABB = node.global_transform * node.get_aabb()
		var ground: float = scenery.ground_y(p.x, p.z)
		_expect(box.position.y < ground and box.position.y > ground - 0.4, "bloc %d posé au sol, un peu enfoncé (%.2f / %.2f)" % [i, box.position.y, ground])
		_expect(box.size.y > 0.6 and box.size.y < 1.8, "bloc %d à taille d'homme (%.2f m)" % [i, box.size.y])

func _check_walk() -> void:
	var z := col_z + 3.0
	_expect(absf(scenery.ground_y(3.89, z) - scenery.ground_y(3.91, z)) < 0.15, "pas de marche au bord du chemin")
	var left: Vector3 = scenery.clamp_walk(Vector3(-20.0, 0.0, z))
	var right: Vector3 = scenery.clamp_walk(Vector3(20.0, 0.0, z))
	_expect(left.x < -6.0 and left.x > -9.0, "on marche sur le talus côté vallée jusqu'à la lèvre (%.1f)" % left.x)
	_expect(right.x > 6.0 and right.x < 9.0, "on marche au bas du talus côté montagne (%.1f)" % right.x)
	_expect(absf(left.y - scenery.ground_y(left.x, left.z)) < 0.001, "la marche suit le sol")
	var back: Vector3 = scenery.clamp_walk(Vector3(0.0, 0.0, col_z + 50.0))
	var ahead: Vector3 = scenery.clamp_walk(Vector3(0.0, 0.0, col_z - 50.0))
	_expect(back.z <= col_z + 10.01 and ahead.z >= col_z - 5.01, "le chantier reste autour du col")
	for i in range(scenery.block_count()):
		var c: Vector3 = scenery.block_position(i)
		var q: Vector3 = scenery.clamp_walk(c + Vector3(0.05, 0.0, 0.05))
		var d := Vector2(q.x - c.x, q.z - c.z).length()
		_expect(d >= scenery.block_radius(i) * 0.8 + 0.3, "bloc %d contourné (%.2f m)" % [i, d])
		_expect(d <= 1.5, "bloc %d à portée de coup une fois contourné (%.2f m)" % [i, d])

func _check_wall() -> void:
	var a: Vector3 = scenery.wall_slot(0)
	var b: Vector3 = scenery.wall_slot(1)
	var up: Vector3 = scenery.wall_slot(scenery.WALL_PER_COURSE)
	_expect(b.z > a.z and absf(b.y - a.y) < 0.2, "le muret s'allonge le long du chemin")
	_expect(up.y > a.y + 0.15, "l'assise suivante monte (%.2f → %.2f)" % [a.y, up.y])
	_expect(a.x < -3.0 and a.x > -4.5, "muret au bord du chemin, côté vallée (%.2f)" % a.x)
	for n in range(10):
		scenery.lay_stone(n)
	_expect(scenery.laid_count() == 10, "dix pierres posées (%d)" % scenery.laid_count())
	var depot: Node3D = scenery.depot_node()
	_expect(is_instance_valid(depot), "un dépôt")
	var posts := 0
	for child in depot.get_children():
		var p: Vector3 = (child as Node3D).position
		if absf(absf(p.x) - 0.9) < 0.01 and absf(p.z + 0.7) < 0.01:
			posts += 1
	_expect(posts == 2, "deux poteaux pour les torches de nuit (%d)" % posts)
	var dp: Vector3 = scenery.depot_position()
	_expect(dp.distance_to(a) < 4.0, "le dépôt est près du muret")

func _check_assets() -> void:
	var count := 0
	for node in scenery.find_children("*", "GeometryInstance3D", true, false):
		count += 1
		if node is MeshInstance3D:
			var mesh: Mesh = (node as MeshInstance3D).mesh
			_expect(not (mesh is PrimitiveMesh), "pas de primitive (%s)" % node.name)
	_expect(count < 80, "décor du col raisonnable (%d nœuds dessinés)" % count)
	var gravel := 0
	for node in scenery.find_children("ScreeGravel*", "MultiMeshInstance3D", true, false):
		gravel += (node as MultiMeshInstance3D).multimesh.instance_count
	_expect(gravel >= 100, "éboulis de gravier en instances (%d)" % gravel)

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

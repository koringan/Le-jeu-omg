extends SceneTree

# Test headless (V15.80) : en pleine montée, le changement de zone reconstruit le
# décor sur plusieurs images (le PC mesurait 13 FPS pendant 1 s à l'entrée de la
# zone 3), et le décor final est le même qu'avec la reconstruction immédiate.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/zone_spread_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]

var failures: Array[String] = []
var game
var f := 0
var stashed := {}
var immediate := {}
var slowest := 0.0
var last_tick := 0

func _process(_delta: float) -> bool:
	f += 1
	if f == 1:
		_stash_player_saves()
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
		game.tutorial_panel.visible = false
	if f == 20:
		# Référence : reconstruction immédiate de la zone 3, puis retour en zone 2.
		game.zone.set_zone(3)
		immediate = _snapshot()
		game.zone.set_zone(2)
	if f == 30:
		var terrain_before = game.zone.cliff_root.get_child(0) if game.zone.cliff_root.get_child_count() > 0 else null
		var t := Time.get_ticks_usec()
		game.zone.set_zone(3, true)
		var first_ms := (Time.get_ticks_usec() - t) / 1000.0
		var terrain_after = game.zone.cliff_root.get_child(0) if game.zone.cliff_root.get_child_count() > 0 else null
		_expect(terrain_before == terrain_after, "le terrain n'est pas reconstruit dans la même image que le changement de zone")
		print("ZONE_SPREAD first frame %.0f ms" % first_ms)
	if f > 30 and f < 3000 and last_tick > 0:
		slowest = maxf(slowest, (Time.get_ticks_usec() - last_tick) / 1000.0)
	last_tick = Time.get_ticks_usec()
	# V15.91 : le terrain se calcule sur un fil et l'habillage par tranches : on
	# attend la fin (zone.rebuilding), au plus 3 000 images.
	if f > 31 and (not game.zone.rebuilding or f == 3000):
		_expect(not game.zone.rebuilding, "le changement de zone réparti se termine")
		print("ZONE_SPREAD rebuilt in %d frames, slowest %.1f ms" % [f - 30, slowest])
		var spread := _snapshot()
		for key in immediate.keys():
			_expect(str(spread.get(key, "absent")) == str(immediate[key]), "décor réparti identique (%s : %s au lieu de %s)" % [key, str(spread.get(key, "absent")), str(immediate[key])])
		_expect(game.zone.current_zone == 3, "la zone 3 est atteinte")
		_restore_player_saves()
		if failures.is_empty():
			print("ZONE_SPREAD_TEST_OK")
			quit(0)
		else:
			for failure in failures:
				printerr("ZONE_SPREAD_TEST_FAIL: " + failure)
			quit(1)
	return false

func _snapshot() -> Dictionary:
	var z = game.zone
	var out := {}
	for root_name in ["landmark_root", "distant_ridge_root", "environment_dressing_root", "road_detail_root", "stage_root", "cliff_root"]:
		var node: Node = z.get(root_name)
		if is_instance_valid(node):
			var meshes := 0
			for child in node.find_children("*", "GeometryInstance3D", true, false):
				if not child.is_queued_for_deletion():
					meshes += 1
			out[root_name] = meshes
	# V15.91 : même nappe de terrain (sommets, emprise) et même nombre de plantes.
	# Les noms ne servent pas : un nœud ajouté à côté d'un ancien en attente de
	# suppression est renommé (@MeshInstance3D@…).
	var parts: Array[String] = []
	for child in z.cliff_root.get_children():
		var part := child as MeshInstance3D
		if part != null and part.mesh != null and not part.is_queued_for_deletion():
			parts.append("%d %s" % [part.mesh.surface_get_array_len(0), str(part.mesh.get_aabb())])
	parts.sort()
	out["cliff_meshes"] = ", ".join(parts)
	var plants := 0
	if is_instance_valid(z.environment_dressing_root):
		for mm in z.environment_dressing_root.find_children("*", "MultiMeshInstance3D", true, false):
			plants += (mm as MultiMeshInstance3D).multimesh.instance_count
	out["dressing_instances"] = plants
	return out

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

extends SceneTree

# Test headless (V15.98) : la vallée à gauche du chemin s'ouvre comme sur l'image de
# référence (mountain_zone._valley_vertex_height). Avant : pente douce sur 78 m dont le
# fond montait avec le chemin, et un versant d'en face presque au niveau du chemin ;
# vue de la caméra, une colline rousse bouchait la vallée. Maintenant : talus au bord,
# terrasse 12 m plus bas (temples, oliviers), falaise, fond qui monte à 30 % de la
# pente du chemin (plus on grimpe, plus la vallée est profonde), versant d'en face bas.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/valley_shape_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]

var failures: Array[String] = []
var game
var f := 0
var stashed := {}

func _process(_delta: float) -> bool:
	f += 1
	if f == 1:
		_stash_player_saves()
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
	if f == 10:
		var zone = game.zone
		var edge: float = zone.PATH_EDGE
		for world_z in [-20.0, -150.0, -400.0, -800.0]:
			var path_y: float = zone._surface_height(world_z)
			var rel := func(d: float) -> float: return zone._terrain_height_at(-(edge + d), world_z) - path_y
			_expect(absf(rel.call(0.0)) < 0.1, "z %d : contact avec le chemin (%.2f)" % [world_z, rel.call(0.0)])
			for d in [18.0, 24.0, 28.0]:
				var shelf: float = rel.call(d)
				_expect(shelf < -7.0 and shelf > -17.0, "z %d : terrasse 12 m sous le chemin à %d m (%.1f)" % [world_z, d, shelf])
			var floor_depth: float = zone.VALLEY_DEPTH + (path_y - 0.6) * (1.0 - zone.VALLEY_FLOOR_RISE)
			for d in [70.0, 95.0]:
				var bottom: float = rel.call(d)
				_expect(bottom < -(floor_depth - 12.0), "z %d : fond de vallée à %d m (%.1f, attendu ≈ %.1f)" % [world_z, d, bottom, -floor_depth])
			for d in [130.0, 150.0, 160.0]:
				_expect(rel.call(d) < -12.0, "z %d : versant d'en face bas à %d m (%.1f)" % [world_z, d, rel.call(d)])
		# Plus haut, plus profond.
		var deep_low: float = zone._terrain_height_at(-(edge + 90.0), -20.0) - zone._surface_height(-20.0)
		var deep_high: float = zone._terrain_height_at(-(edge + 90.0), -800.0) - zone._surface_height(-800.0)
		_expect(deep_high < deep_low - 40.0, "la vallée se creuse en altitude (%.1f puis %.1f)" % [deep_low, deep_high])
		# Les temples de vallée sont sur la terrasse.
		var stage = zone.stage_root
		var temples := 0
		for piece in stage.get_children():
			if String(piece.name).begins_with("valley_temple") and (piece as Node3D).visible:
				temples += 1
				var p := (piece as Node3D).position
				var shelf_y: float = p.y - zone._surface_height(p.z)
				_expect(p.x < -20.0 and p.x > -32.0 and shelf_y < -7.0 and shelf_y > -17.0, "temple de vallée sur la terrasse (x %.1f, %.1f m)" % [p.x, shelf_y])
		_expect(temples >= 1, "au moins un temple de vallée en vue (%d)" % temples)
		_restore_player_saves()
		if failures.is_empty():
			print("VALLEY_SHAPE_TEST_OK")
			quit(0)
		else:
			for failure in failures:
				printerr("VALLEY_SHAPE_TEST_FAIL: " + failure)
			quit(1)
	return false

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

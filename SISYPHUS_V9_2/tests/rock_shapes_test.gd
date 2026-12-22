extends SceneTree

# Test headless (V16.00) : plus de « papier froissé » au bord du chemin. Le scan de
# paroi (rock_face_01/02) est une coque mince : bon pour habiller les falaises, il se
# lisait comme un papier froissé posé sur le chemin (éboulis) ou à moitié enterré au
# bord (crêtes). Éboulis et crêtes sont maintenant des blocs scannés pleins.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/rock_shapes_test.gd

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
	if f == 20:
		var zone = game.zone
		var faces := [zone._scanned_rock_mesh("rock_face_01"), zone._scanned_rock_mesh("rock_face_02")]
		# Éboulis : quelques tas posés sur le chemin.
		for i in 6:
			game.hazards._spawn("rubble", -1.5 + float(i) * 0.6, -20.0 - float(i) * 6.0)
		var rubble := 0
		for item in game.hazards.items:
			if str(item.kind) != "rubble":
				continue
			for rock in (item.node as Node).find_children("*", "MeshInstance3D", true, false):
				rubble += 1
				_expect(not faces.has((rock as MeshInstance3D).mesh), "éboulis : pas de scan de paroi")
		_expect(rubble >= 18, "éboulis construits (%d pierres)" % rubble)
		# Crêtes du bord du chemin (côté montagne, x < 8,3) : aucun scan de paroi.
		var near_faces := 0
		var walls := 0
		for node in zone.find_children("*rock_face*", "MultiMeshInstance3D", true, false):
			var mm := (node as MultiMeshInstance3D).multimesh
			for k in mm.instance_count:
				var x := ((node as Node3D).global_transform * mm.get_instance_transform(k)).origin.x
				if x > 0.0 and x < 8.3:
					near_faces += 1
				else:
					walls += 1
		_expect(near_faces == 0, "pas de coque de paroi au bord du chemin (%d)" % near_faces)
		_expect(walls > 0, "les parois de falaise gardent leurs scans (%d)" % walls)
		_restore_player_saves()
		if failures.is_empty():
			print("ROCK_SHAPES_TEST_OK")
			quit(0)
		else:
			for failure in failures:
				printerr("ROCK_SHAPES_TEST_FAIL: " + failure)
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

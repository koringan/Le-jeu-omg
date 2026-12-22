extends SceneTree

# Test headless (V16.24) : de grands rochers encadrent souvent le bas de l'image,
# comme les masses de calcaire au premier plan de l'image de référence
# (scripts/stage_set.gd, emplacements « foreground_right » et « foreground_left »).
# On fait avancer le rocher sur 300 unités monde et on compte combien de fois un
# groupe de rochers côté montagne se trouve dans le coin bas-droit (près de la
# caméra), et on vérifie que ces groupes ne sont posés que près du rocher.
# Le rendu se juge à l'image.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/foreground_frame_test.gd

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
		var stage: Node3D = zone.stage_root
		var kinds: Dictionary = stage.KINDS
		_expect(kinds.has("foreground_right") and kinds.has("foreground_left"), "emplacements de premier plan déclarés")
		# Rochers du premier plan : grands (au moins un bloc de plus de 3 m par groupe).
		for kind in ["foreground_right", "foreground_left"]:
			var nodes: Array = stage.pools[kind].nodes
			_expect(nodes.size() >= 4, "%s : stock de groupes (%d)" % [kind, nodes.size()])
			var biggest := 0.0
			for piece in nodes:
				for node in (piece as Node3D).find_children("*", "MeshInstance3D", true, false):
					var mi := node as MeshInstance3D
					if mi.mesh == null:
						continue
					var extent: Vector3 = mi.mesh.get_aabb().size * mi.scale.abs()
					biggest = maxf(biggest, maxf(extent.x, extent.z))
			var wanted := 3.0 if kind == "foreground_right" else 1.8
			_expect(biggest > wanted, "%s : grands rochers (%.1f m)" % [kind, biggest])
		# Rocher qui avance : coin bas-droit (x 6-11 m, de 2 unités devant à 9 derrière
		# le rocher, là où se tient la caméra) occupé assez souvent.
		var samples := 0
		var framed := 0
		var too_far := 0
		var z := -2.0
		while z > -302.0:
			stage.update(z)
			samples += 1
			var hit := false
			for piece in stage.pools["foreground_right"].nodes:
				var p := piece as Node3D
				if not p.visible:
					continue
				if p.position.z < z - 95.0:
					too_far += 1
				if p.position.x > 6.0 and p.position.x < 11.0 and p.position.z > z - 2.0 and p.position.z < z + 9.0:
					hit = true
			if hit:
				framed += 1
			z -= 1.0
		var share := float(framed) / float(samples)
		print("FOREGROUND_FRAME share=%.2f" % share)
		_expect(share > 0.35 and share < 0.9, "rochers au premier plan souvent, pas toujours (%.0f %%)" % (share * 100.0))
		_expect(too_far == 0, "groupes de premier plan posés seulement près du rocher (%d trop loin)" % too_far)
		_restore_player_saves()
		if failures.is_empty():
			print("FOREGROUND_FRAME_TEST_OK")
			quit(0)
		else:
			for failure in failures:
				printerr("FOREGROUND_FRAME_TEST_FAIL: " + failure)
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

extends SceneTree

# Test headless (V15.96) : les statues des quatre gardiens (scripts/guardian_statues.gd).
# Avant : capsules, sphères, cylindres et tore colorés. Maintenant : Atlas en bronze qui
# porte la sphère céleste, Cerbère à trois têtes, Athéna en marbre (casque, lance,
# bouclier), Hécate à la flamme bleue ; corps des Fidèles posés puis figés, géométrie en cache.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/guardian_statues_test.gd

const GuardianStatues = preload("res://scripts/guardian_statues.gd")
const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]
const IDS := ["Atlas", "Cerberus", "AthenaSentinel", "TartarusWarden"]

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
		for id in IDS:
			var statue: Node3D = zone.guardian_nodes.get(id)
			if statue == null:
				failures.append("%s absent" % id)
				continue
			_expect(_primitives(statue) == 0, "%s : aucune primitive (%d)" % [id, _primitives(statue)])
			var box := _bounds(statue)
			_expect(box.size.y > 2.3 and box.size.y < 6.0, "%s : statue de 2,3 à 6 m (%.2f)" % [id, box.size.y])
			_expect(_vertex_count(statue) > (2500 if id == "Cerberus" else 6000), "%s : sculptée (%d sommets)" % [id, _vertex_count(statue)])
			var moving := 0
			for part in zone.guardian_animated_parts:
				if part.get("guardian") == id and is_instance_valid(part.get("node")):
					moving += 1
			_expect(moving >= (3 if id == "Cerberus" else 1), "%s : partie animée (%d)" % [id, moving])
			# Tournée vers le chemin (x = 0) : l'avant de la statue (+Z local) pointe vers lui.
			var front: Vector3 = statue.global_basis * (Basis(Vector3.UP, deg_to_rad(30.0 * signf(statue.global_position.x))) * Vector3.BACK)
			_expect(front.x * statue.global_position.x < 0.0, "%s : face au chemin" % id)
		var atlas: Node3D = zone.guardian_nodes["Atlas"]
		var globes := atlas.find_children("Statue_Globe*", "MeshInstance3D", false, false)
		var globe: Node3D = globes[0] if not globes.is_empty() else null
		_expect(globe != null and globe.global_position.y - atlas.global_position.y > 3.0, "Atlas porte la sphère au-dessus de sa tête")
		var warden: Node3D = zone.guardian_nodes["TartarusWarden"]
		_expect(warden.get_node_or_null("Statue_Flame") != null, "flamme bleue d'Hécate")
		# Défaite : la statue se ternit, l'éclat de pierre n'est pas une sphère.
		var plinth := atlas.get_node_or_null("Plinth") as MeshInstance3D
		var before: Color = (plinth.material_override as StandardMaterial3D).albedo_color
		zone.set_guardian_defeated("Atlas")
		_expect(not (plinth.material_override as StandardMaterial3D).albedo_color.is_equal_approx(before), "statue vaincue ternie")
		_expect(_primitives(atlas) == 0, "éclat de la statue vaincue taillé")
		# Reconstruction (Ascension) : géométrie en cache, rapide.
		var t0 := Time.get_ticks_usec()
		zone.reset_guardians()
		var ms := float(Time.get_ticks_usec() - t0) / 1000.0
		_expect(ms < 30.0, "reconstruction des statues en cache (%.1f ms)" % ms)
		print("GUARDIAN_STATUES rebuild_ms=%.1f" % ms)
		# Première sculpture (au chargement) : mesurée pour mémoire.
		var holder := Node3D.new()
		root.add_child(holder)
		for id in IDS:
			GuardianStatues._parts.erase(id)
			var t1 := Time.get_ticks_usec()
			GuardianStatues.build(id, holder, 1.0, Color.WHITE)
			print("GUARDIAN_STATUES first_build %s=%.1f ms" % [id, float(Time.get_ticks_usec() - t1) / 1000.0])
		holder.free()
	if f == 14:
		var zone = game.zone
		_expect(zone.guardian_nodes.size() == 4, "quatre statues après reconstruction")
		for id in IDS:
			var statue: Node3D = zone.guardian_nodes.get(id)
			_expect(statue != null and not bool(statue.get_meta("defeated", false)), "%s reconstruit intact" % id)
		_restore_player_saves()
		if failures.is_empty():
			print("GUARDIAN_STATUES_TEST_OK")
			quit(0)
		else:
			for failure in failures:
				printerr("GUARDIAN_STATUES_TEST_FAIL: " + failure)
			quit(1)
	return false

func _bounds(node: Node3D) -> AABB:
	var box := AABB()
	var first := true
	var inverse := node.global_transform.affine_inverse()
	for child in node.find_children("Statue_*", "MeshInstance3D", true, false):
		var mi := child as MeshInstance3D
		if mi.name == "Statue_Flame":
			continue
		var b := inverse * mi.global_transform * mi.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box

func _vertex_count(node: Node) -> int:
	var count := 0
	for child in node.find_children("Statue_*", "MeshInstance3D", true, false):
		var mesh := (child as MeshInstance3D).mesh
		for s in mesh.get_surface_count():
			count += mesh.surface_get_array_len(s)
	return count

func _primitives(node: Node) -> int:
	var count := 0
	for child in node.find_children("*", "MeshInstance3D", true, false):
		if (child as MeshInstance3D).mesh is PrimitiveMesh:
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

extends SceneTree

# Test headless de Sisyphe au chantier (sisyphus_worker.gd) : le corps va où on le place,
# même hors du chemin ; le contact arrive à l'instant annoncé, l'outil ou le poing sur le
# point visé ; un appel pendant un geste attend son tour ; la pierre suit les mains et
# reste où elle est posée ; stop() rend le corps à la montée.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/sisyphus_worker_test.gd

const Worker = preload("res://scripts/sisyphus_worker.gd")
const WorkTools = preload("res://scripts/work_tools.gd")

var failures: Array[String] = []
var game
var rig
var worker
var stone: Node3D
var spot := Vector3.ZERO
var step := 0
var timer := 0.0
var hits: Array = []


func _process(delta: float) -> bool:
	timer += delta
	match step:
		0:
			game = load("res://scenes/main.tscn").instantiate()
			root.add_child(game)
			_next()
		1:
			if timer < 0.5:
				return false
			rig = game.sisyphus
			worker = rig.worker()
			worker.hit.connect(_on_hit)
			spot = Vector3(-1.0, game._surface_y(-6.0) + 0.3, -6.0)
			worker.stand(spot, 0.0)
			_expect(not worker.act("pick", spot), "pas de coup de pioche sans pioche")
			_next()
		2:
			worker.stand(spot, 0.0)
			if timer < 0.5:
				return false
			_expect(rig.body.global_position.distance_to(spot) < 0.05, "le corps est là où on le place")
			var sole: float = (rig.skeleton.global_transform * rig.skeleton.get_bone_global_pose(rig.skeleton.find_bone("foot_l")).origin).y
			_expect(absf(sole - spot.y - 0.1) < 0.12, "ses pieds suivent le sol hors du chemin (%.2f m)" % (sole - spot.y))
			_expect(worker.act("fists", _block()) and worker.act("fists", _block()), "deux coups acceptés, le second attend")
			_next()
		3:
			worker.stand(spot, 0.0)
			if timer < 1.6:
				return false
			_expect(hits.size() == 2, "deux coups de poing, deux contacts (%d)" % hits.size())
			if hits.size() == 2:
				_expect(absf(hits[0].t - Worker.HIT_TIME.fists) < 0.06, "contact à l'instant annoncé (%.2f s)" % hits[0].t)
				_expect(hits[0].gap < 0.25 and hits[1].gap < 0.25, "le poing touche la roche (%.2f et %.2f m)" % [hits[0].gap, hits[1].gap])
				_expect(hits[1].t - hits[0].t >= 0.28, "les deux coups ne se confondent pas")
			hits.clear()
			worker.has_pickaxe = true
			_expect(worker.act("pick", _block()), "coup de pioche accepté")
			_next()
		4:
			worker.stand(spot, 0.0)
			if timer < 1.3:
				return false
			_expect(hits.size() == 1 and hits[0].gap < 0.03, "la pointe touche la roche (%s)" % str(hits))
			hits.clear()
			worker.has_pickaxe = false
			stone = Node3D.new()
			root.add_child(stone)
			stone.global_position = spot + Vector3(0.0, 0.13, -0.6)
			_expect(worker.act("lift", stone.global_position, stone), "il soulève la pierre")
			_next()
		5:
			# Il avance de deux mètres, chargé.
			if timer > 1.0 and timer < 2.0:
				spot += Vector3(0.0, 0.0, -2.0 * delta)
				spot.y = game._surface_y(spot.z)
			worker.stand(spot, 0.0)
			if timer < 2.4:
				return false
			_expect(worker.stone == stone and stone.global_position.y > spot.y + 0.8, "la pierre est dans ses mains")
			var gap := _bone("hand_l").distance_to(stone.global_position)
			_expect(gap < 0.4, "les mains tiennent la pierre (%.2f m)" % gap)
			_expect(not worker.act("fists", _block()), "pas de coup les mains pleines")
			_expect(worker.act("drop", spot + Vector3(0.0, 0.13, -0.6)), "il pose la pierre")
			_next()
		6:
			worker.stand(spot, 0.0)
			if timer < 1.2:
				return false
			_expect(worker.stone == null and stone.global_position.distance_to(spot + Vector3(0.0, 0.13, -0.6)) < 0.01, "la pierre reste où il l'a posée")
			worker.stop()
			_next()
		7:
			if timer < 0.5:
				return false
			_expect(not worker.active and rig.body.global_position.distance_to(rig.global_position) < 1.5, "la montée reprend le corps")
			if failures.is_empty():
				print("SISYPHUS_WORKER_TEST_OK")
				quit(0)
			else:
				for failure in failures:
					printerr("SISYPHUS_WORKER_TEST_FAIL: " + failure)
				quit(1)
			return true
	return false


func _on_hit(kind: String, point: Vector3) -> void:
	# Lu à l'image suivante : le signal part avant que la pose de l'image soit écrite.
	var at := timer
	await process_frame
	var gap := 0.0
	if kind == "fists":
		gap = minf(_bone("hand_l").distance_to(point), _bone("hand_r").distance_to(point))
	elif kind == "pick":
		gap = (rig.get_node("Pickaxe").global_transform * WorkTools.PICK_TIP).distance_to(point)
	hits.append({"t": at, "gap": gap})


func _block() -> Vector3:
	return spot + Vector3(0.0, 0.85, -0.95)


func _bone(bone: String) -> Vector3:
	return rig.skeleton.global_transform * rig.skeleton.get_bone_global_pose(rig.skeleton.find_bone(bone)).origin


func _next() -> void:
	step += 1
	timer = 0.0


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

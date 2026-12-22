extends SceneTree

# Test headless (V15.94) : les Fidèles de la procession (scripts/follower_figure.gd).
# Avant : cylindre, sphère et boule de feu construits dans main.gd. Maintenant : corps
# CC0 (une femme sur deux, des deux côtés du chemin), chiton teint, coiffure, torche
# de bois tenue droite, marche animée quand la procession avance. Aucune primitive.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/follower_figure_test.gd

const FollowerFigure = preload("res://scripts/follower_figure.gd")
const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]

var failures: Array[String] = []
var figures: Array = []
var game
var f := 0
var stashed := {}

func _process(delta: float) -> bool:
	f += 1
	if f == 1:
		var sides := {"-1": {}, "1": {}}
		for i in 4:
			var fig: Node3D = FollowerFigure.new(i)
			root.add_child(fig)
			fig.position = Vector3(float(i) * 3.0, 0.0, 0.0)
			figures.append(fig)
			var side := "-1" if i % 2 == 0 else "1"
			sides[side][fig.female] = true
			for part in ["BodyMesh", "Face", "Chiton", "ChitonBelt", "Sandals"]:
				_expect(fig.skeleton.find_child(part, false, false) != null, "Fidèle %d : %s" % [i, part])
			_expect(fig.torch != null and fig.torch.find_child("Stick", false, false) != null, "Fidèle %d : torche de bois" % i)
			_expect(_primitives(fig) == 0, "Fidèle %d : aucune primitive nue" % i)
			_expect(fig.player.has_animation("Walk") and fig.player.has_animation("Idle"), "Fidèle %d : marche et repos" % i)
		# Dix personnes : dix têtes différentes, et aucune peau sous la robe.
		var faces := {}
		for i in 10:
			var fig: Node3D = FollowerFigure.new(i, false)
			var face := fig.skeleton.find_child("Face", false, false) as MeshInstance3D
			faces[face.mesh.resource_path] = true
			_expect(bool(fig.look.female) == fig.female, "Fidèle %d : la tête va avec le corps" % i)
			_expect(face.skin != null, "Fidèle %d : la tête suit le squelette" % i)
			var body := (fig.skeleton.find_child("BodyMesh", false, false) as MeshInstance3D).mesh
			var thigh := 0
			for p in body.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				if absf(p.x) < 0.2 and p.y > 0.5 and p.y < 1.0:
					thigh += 1
			_expect(thigh == 0, "Fidèle %d : pas de cuisse à travers la robe (%d sommets)" % [i, thigh])
			fig.free()
		_expect(faces.size() == 10, "dix visages différents (%d)" % faces.size())
		_expect(sides["-1"].size() == 2 and sides["1"].size() == 2, "femmes et hommes des deux côtés du chemin")
	if f > 1 and f < 60:
		# Le premier avance (comme derrière Sisyphe), les autres restent.
		figures[0].position.z -= 1.4 * delta
	if f == 60:
		_expect(figures[0].player.current_animation == "Walk", "le Fidèle qui avance marche (%s)" % figures[0].player.current_animation)
		_expect(figures[1].player.current_animation == "Idle", "le Fidèle immobile reste debout (%s)" % figures[1].player.current_animation)
		for fig in figures:
			var sk: Skeleton3D = fig.skeleton
			# Pied d'appui (le plus bas des deux, l'autre peut être levé en marchant).
			var foot: float = minf((sk.global_transform * sk.get_bone_global_pose(sk.find_bone("ball_l"))).origin.y,
				(sk.global_transform * sk.get_bone_global_pose(sk.find_bone("ball_r"))).origin.y) - fig.global_position.y
			_expect(foot > 0.38 and foot < 0.6, "pied d'appui au niveau du chemin (%.2f m au-dessus de la racine)" % foot)
			var hand: Vector3 = (sk.global_transform * sk.get_bone_global_pose(sk.find_bone("hand_r"))).origin
			_expect(fig.torch.global_position.distance_to(hand) < 0.01 and fig.torch.global_basis.is_equal_approx(Basis()), "torche droite dans la main")
		_stash_player_saves()
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
		game.upgrade_levels["procession"] = 3
	if f == 70:
		_expect(game.followers.size() == 3, "trois Fidèles suivent Sisyphe (%d)" % game.followers.size())
		for follower in game.followers:
			_expect(follower.get_script() == FollowerFigure, "main.gd construit des Fidèles du kit")
		# V16.10 : le rocher dévale, chacun s'écarte de son passage.
		game.summit_count = 1
		game._begin_fall()
	if f == 160:
		for follower in game.followers:
			var x: float = (follower.get_node("Body") as Node3D).global_position.x
			_expect(absf(x - 0.15) > 1.75, "le Fidèle laisse passer le rocher (x = %.2f)" % x)
		_restore_player_saves()
		if failures.is_empty():
			print("FOLLOWER_FIGURE_TEST_OK")
			quit(0)
		else:
			for failure in failures:
				printerr("FOLLOWER_FIGURE_TEST_FAIL: " + failure)
			quit(1)
	return false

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
		if file:
			file.store_buffer(stashed[path])

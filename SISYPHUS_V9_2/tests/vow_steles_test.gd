extends SceneTree

# Test headless des Stèles des vœux (V15.46) : stèles dressées à la redescente,
# toucher une stèle prononce son vœu sans panneau, le centre vaut « aucun vœu ».
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/vow_steles_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]
const VowSteles = preload("res://scripts/vow_steles.gd")

var failures: Array[String] = []
var game
var step := 0
var timer := 0.0
var stashed := {}
var round := 0
var target_key := ""

var saw_prepared := false
func _process(delta: float) -> bool:
	match step:
		0:
			_stash_player_saves()
			_expect(VowSteles.slot(0).t == 0.5 and VowSteles.slot(3).t == 0.7, "paires à 50 % et 70 %")
			_expect(VowSteles.slot(0).side < 0.0 and VowSteles.slot(1).side > 0.0, "une stèle de chaque côté")
			game = load("res://scenes/main.tscn").instantiate()
			root.add_child(game)
			game.pass_site.open_passes = 99 # prototype chantier libre : cycle classique, cols ouverts
			game.tutorial_panel.visible = false
			game.cadence_autoplay = false
			# V16.14 : begin() sans préparation pendant la chute (même image) : pas d'erreur, stèles dressées.
			var direct: bool = game.steles.begin(["fardeau", "silence", "sueur"], 0.0, 60.0, -1.5, 1.5)
			_expect(direct and game.steles.steles.size() == 3, "stèles dressées sans préparation")
			game.steles.clear()
			_climb_to(595.0)
			step = 1
		1:
			timer += delta
			_push()
			if game.ascent_phase == "fall" and not saw_prepared and game.steles._prep_nodes.size() == 3:
				saw_prepared = true
				_expect(not (game.steles._prep_nodes[0].node as Node3D).visible, "stèles taillées cachées pendant la chute")
			if game.ascent_phase == "descent":
				_expect(game.steles.active, "les stèles doivent se dresser à la redescente")
				# V15.93 : les stèles taillées pendant la chute sont réutilisées, sans doublon.
				_expect(saw_prepared, "stèles taillées pendant la chute")
				var stele_nodes := 0
				for child in game.get_children():
					if str(child.name).begins_with("VowStele") and str(child.name) != "VowSteles" and not child.is_queued_for_deletion():
						stele_nodes += 1
				_expect(stele_nodes == 3 and game.steles.steles[0].node.visible, "trois stèles visibles, aucune en double (%d)" % stele_nodes)
				_expect(game.steles.steles.size() == 3, "trois vœux, trois stèles (%d)" % game.steles.steles.size())
				_expect(not game.steles.steles[2].label.visible, "libellé de la seconde paire caché au départ")
				_expect(game.steles.steles[0].label.text.count("\n") == 1, "libellé : nom et une ligne courte")
				# HUD allégé : l'annonce en bandeau ne sert qu'aux 3 premières redescentes.
				var sc: int = game.summit_count
				game.summit_count = 2
				_expect(game.steles.announce_text().contains("PROPOSENT"), "annonce des stèles aux premières redescentes")
				game.summit_count = 5
				_expect(game.steles.announce_text() == "", "plus d'annonce en bandeau après la 3e redescente")
				game.summit_count = sc
				target_key = str(game.steles.steles[1].key) if round == 0 else ""
				timer = 0.0
				step = 2
			elif timer > 40.0:
				failures.append("redescente non atteinte")
				step = 9
		2:
			timer += delta
			if game.ascent_phase == "descent" and game.steles.active and game.descent_z > float(game.steles.steles[0].z) + 1.0:
				_expect(game.steles.steles[2].label.visible, "libellé de la seconde paire visible après la première")
			if game.ascent_phase == "descent" and round == 0:
				# Va toucher la stèle de droite de la première paire.
				game.descent_x = float(game.steles.steles[1].x)
			if game.ascent_phase == "climb":
				_expect(not game.rites.offer_pending, "pas de panneau de vœu après les stèles")
				_expect(not game.event_panel.visible or game.event_title.text != game.rites.OFFER_TITLE, "le panneau ne doit pas s'ouvrir")
				_expect(game.rites.vow == target_key, "vœu attendu « %s », obtenu « %s »" % [target_key, game.rites.vow])
				_expect(game.steles.steles.is_empty(), "les stèles sont retirées au pied")
				round += 1
				if round >= 2:
					step = 9
				else:
					game.rites.vow = ""
					_climb_to(995.0)
					timer = 0.0
					step = 1
			elif timer > 60.0:
				failures.append("la redescente ne s'est pas terminée")
				step = 9
		9:
			if is_instance_valid(game):
				game.queue_free()
			_restore_player_saves()
			if failures.is_empty():
				print("VOW_STELES_TEST_OK")
				quit(0)
			else:
				for f in failures:
					printerr("VOW_STELES_TEST_FAIL: " + f)
				quit(1)
			step = 10
	return false

func _push() -> void:
	if game.event_panel.visible:
		game.event_panel.visible = false
	game.stamina = 100000.0
	game.push_momentum = 100.0
	game.active_push = true
	game.cadence_autoplay = game.ascent_phase == "climb"

func _climb_to(distance: float) -> void:
	game.distance_m = distance
	var z: float = game.BOULDER_START_Z - distance * game.WORLD_Z_PER_METER
	game.boulder.global_position = Vector3(0.15, 0.6 + (1.0 - z) * game.CLIMB_SLOPE + 0.95, z)
	game.boulder.linear_velocity = Vector3.ZERO
	game.last_boulder_z = z
	game.boulder_peak_z = z
	game.cycle_peak_z = z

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

extends SceneTree

# PROTOTYPE chantier libre : le rocher bute au col fermé du 1er sommet, chute, Sisyphe
# (en joueur simulé) casse les blocs, porte les pierres, reçoit la pioche, ouvre le col,
# redescend, et la montée suivante vise le col d'après. Ancienne sauvegarde : cols ouverts.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/pass_site_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]
const PassSite = preload("res://scripts/pass_site.gd")
const PavedRoad = preload("res://scripts/paved_road.gd")

var failures: Array[String] = []
var stashed := {}
var game
var step := 0
var timer := 0.0
var saw_chantier := false
var saw_pickaxe_before_end := false
var saw_worker := false
var checked_night := false

func _initialize() -> void:
	for path in SAVE_FILES:
		if FileAccess.file_exists(path):
			stashed[path] = FileAccess.get_file_as_bytes(path)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	_check_legacy()
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	if is_instance_valid(game.tutorial_panel):
		game.tutorial_panel.visible = false
	game.cadence_autoplay = true

# La nuit au col (site_night.gd) : la lune suit Sisyphe, les repères et torches sont là.
func _check_night() -> void:
	var ps = game.pass_site
	var night = game.divine_light.site_night
	if checked_night or not ps.active or timer < 0.5 or game.divine_light.night_w < 0.9:
		return
	checked_night = true
	_expect(night.moon.visible and night.moon.light_energy > 3.0, "la lune éclaire Sisyphe au col")
	var flat: Vector3 = night.moon.global_position - ps.walker
	_expect(Vector2(flat.x, flat.z).length() < 8.0, "la lune suit Sisyphe (%s)" % flat)
	_expect(ps._depot.has_node("Torche0") and ps._depot.has_node("Torche1"), "le chantier porte deux torches")
	for block in ps.blocks:
		if not bool(block.broken):
			_expect(block.node.has_node("NightHalo"), "un bloc à casser se voit de nuit")

func _process(delta: float) -> bool:
	timer += delta
	if game.event_panel.visible:
		game.event_panel.visible = false
	game.stamina = 100000.0
	match step:
		0:
			if timer > 0.5:
				# Muet : un coup encore en lecture à la fermeture compterait comme une fuite.
				game.push_feedback.set_volume_db(-80.0)
				_expect(game.pass_site.open_passes == 0, "partie neuve : aucun col ouvert")
				_expect(game.pass_site.blocks.size() == PassSite.BLOCKS_PER_PASS, "le col du 1er sommet est éboulé dès la montée (%d blocs)" % game.pass_site.blocks.size())
				_place(590.0)
				step = 1
				timer = 0.0
		1:
			game.active_push = true
			if str(game.ascent_phase) == "chantier":
				saw_chantier = true
				step = 2
				timer = 0.0
			elif timer > 60.0:
				failures.append("le chantier aurait dû commencer après la chute du 1er sommet (%s)" % game.ascent_phase)
				step = 9
		2:
			if game.pass_site.has_pickaxe and game.pass_site.active:
				saw_pickaxe_before_end = true
			if game.pass_site._worker != null and game.pass_site._worker.active:
				saw_worker = true
			_check_night()
			if str(game.ascent_phase) == "climb":
				_expect(checked_night, "le chantier d'après la chute commence de nuit, éclairé")
				var ps = game.pass_site
				_expect(ps.open_passes == 1, "le col n°1 doit être ouvert (%d)" % ps.open_passes)
				_expect(saw_worker, "les gestes de Sisyphe (sisyphus_worker) mènent le chantier")
				_expect(ps._worker == null or not ps._worker.active, "la montée reprend le corps après le chantier")
				_expect(saw_pickaxe_before_end, "la pioche arrive pendant le chantier")
				_expect(ps.deposited >= PassSite.STONES_NEEDED, "les pierres sont posées au chantier (%d)" % ps.deposited)
				_expect(ps.strikes >= PassSite.BLOCKS_PER_PASS, "chaque bloc a été frappé (%d coups)" % ps.strikes)
				_expect(ps.strikes < PassSite.BLOCKS_PER_PASS * PassSite.HAND_HITS, "la pioche raccourcit le travail (%d coups)" % ps.strikes)
				_expect(ps.blocks.size() == PassSite.PassPlan.blocks(2), "le col n°2 est éboulé pour la montée suivante")
				_expect(int(game.summit_count) == 1, "un seul sommet compté (%d)" % game.summit_count)
				# V16.29 : le muret devient la route au-delà du col 1.
				var road = ps.road
				_expect(road.paved.size() == 1 and is_equal_approx(float(road.paved[0][0]), 600.0), "la route pavée part du col 1 (%s)" % str(road.paved))
				_expect(is_equal_approx(float(road.paved[0][1]), 600.0 + PavedRoad.PAVE_M_PER_STONE * float(ps.deposited)) or is_equal_approx(float(road.paved[0][1]), 1000.0), "longueur = pierres posées × %d m" % int(PavedRoad.PAVE_M_PER_STONE))
				_expect(road.resistance(1.1, 610.0) < 1.1 * 0.5 and road.resistance(0.0, 610.0) < 0.0, "sur le pavé : raidillon adouci, roulement aidé")
				_expect(is_equal_approx(road.resistance(1.1, 590.0), 1.1), "sous le col : pente inchangée")
				_expect(road.speed_multiplier(610.0) > 1.0 and is_equal_approx(road.speed_multiplier(590.0), 1.0), "le rocher roule plus vite sur le pavé")
				_expect(ps.to_save().paved.size() == 1, "la route est sauvegardée")
				print("PASS_SITE chantier en %.1f s, %d coups, %d pierres" % [timer, ps.strikes, ps.deposited])
				step = 9
			elif timer > 240.0:
				failures.append("le chantier n'a pas abouti en 240 s (%s, blocs restants %d, pierres %d)" % [game.ascent_phase, game.pass_site.blocks_left(), game.pass_site.deposited])
				step = 9
		9:
			_finish()
			step = 10
	return false

func _check_legacy() -> void:
	var ps = PassSite.new()
	var road := PavedRoad.new()
	road.load_from([[600.0, 800.0], "abîmé", [1.0], [900.0, 850.0], [1000.0, 1080.5]])
	_expect(road.paved.size() == 2 and road.is_paved(700.0) and not road.is_paved(880.0), "route relue, entrées abîmées ignorées")
	road.load_from(null)
	_expect(road.paved.is_empty(), "ancienne partie : pas de route, rien d'autre ne change")
	road.free()
	ps.load_from({"summit_count": 7})
	_expect(ps.open_passes == 7 and ps.has_pickaxe, "ancienne partie : cols ouverts jusqu'au record, pioche acquise")
	ps.load_from({"summit_count": 1, "pass_state": {"open": 0}})
	_expect(ps.open_passes == 1, "chantier quitté en cours : le col est compté ouvert")
	ps.load_from({"summit_count": 0, "pass_state": "abîmé"})
	_expect(ps.open_passes == 0, "clé abîmée : rien d'ouvert")
	_expect(ps.needs_work(PassSite.PassPlan.PLAYABLE) and not ps.needs_work(PassSite.PassPlan.PLAYABLE + 1), "hors du prototype, les cols s'ouvrent seuls")
	ps.free()

func _place(distance: float) -> void:
	var z: float = game.BOULDER_START_Z - distance * game.WORLD_Z_PER_METER
	game.boulder.global_position = Vector3(0.15, game._surface_y(z) + 0.95, z)
	game.boulder.linear_velocity = Vector3.ZERO
	game.last_boulder_z = z
	game.boulder_peak_z = z
	game.cycle_peak_z = z

func _finish() -> void:
	if is_instance_valid(game):
		game.queue_free()
	for path in SAVE_FILES:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for path in stashed.keys():
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file:
			file.store_buffer(stashed[path])
			file.close()
	if failures.is_empty():
		print("PASS_SITE_TEST_OK")
		quit(0)
	else:
		for f in failures:
			printerr("PASS_SITE_TEST_FAIL: " + f)
		quit(1)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

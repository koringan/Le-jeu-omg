extends SceneTree

# PROTOTYPE chantier libre (fil gameplay) : les cols 1 à 6 joués par le joueur simulé.
# Vérifie : contenu par col (pass_plan.gd), gros rochers basculés au levier (site_boulder.gd),
# Fidèles qui cassent et portent à partir du col 3 et préparent le col suivant pendant la
# montée (site_crew.gd), panier/charrette, et Forge verrouillée par col.
# Imprime le temps de chantier de chaque col (joueur simulé, pas un humain).
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/chantier_cols_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]
const PassPlan = preload("res://scripts/pass_plan.gd")
const Forge = preload("res://scripts/forge.gd")

var failures: Array[String] = []
var stashed := {}
var game
var step := 0
var timer := 0.0
var col := 1
var times: Array[String] = []
var max_crew_hits := 0

func _initialize() -> void:
	for path in SAVE_FILES:
		if FileAccess.file_exists(path):
			stashed[path] = FileAccess.get_file_as_bytes(path)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	if is_instance_valid(game.tutorial_panel):
		game.tutorial_panel.visible = false
	game.cadence_autoplay = true

func _process(delta: float) -> bool:
	timer += delta
	if game.event_panel.visible:
		game.event_panel.visible = false
	game.stamina = 100000.0
	var ps = game.pass_site
	match step:
		0:
			if timer > 0.5:
				_expect(PassPlan.stones_needed(6) == 14 * 2 + 2 * 4, "pierres du col 6")
				step = 1
				_start_col()
		1:
			game.active_push = true
			if str(game.ascent_phase) == "chantier":
				step = 2
				timer = 0.0
				# Verrou de la Forge : le panier (harnais palier 2) attend le col 4.
				if col == 2:
					game.tools["harnais"] = 1
					Progression().summits_reached = maxi(Progression().summits_reached, 2)
					_expect(Forge.lock_reason(game.upgrade_levels, "harnais").contains("col n°4"), "panier verrouillé avant le col 4 (%s)" % Forge.lock_reason(game.upgrade_levels, "harnais"))
				# Jamais un palier au-delà de ce que le col ouvre, même acheté au chantier.
				for slot in PassPlan.TOOL_COL.keys():
					var t := int(game.tools.get(slot, 0))
					_expect(t == 0 or PassPlan.tool_col_required(slot, t) <= col, "col %d : %s palier %d trop tôt" % [col, slot, t])
				_expect(ps.blocks.size() == PassPlan.blocks(col), "col %d : %d blocs (%d)" % [col, PassPlan.blocks(col), ps.blocks.size()])
				_expect(ps.boulders.rocks.size() == PassPlan.boulders(col), "col %d : gros rochers" % col)
				_expect(ps.crew.workers.size() == PassPlan.crew_size(col, int(game.upgrade_levels.get("temoins", 0))), "col %d : Fidèles au chantier" % col)
				if col == 5:
					_expect(ps.crew.prework_done > 0, "col 5 : les Fidèles ont préparé le col pendant la montée")
			elif timer > 90.0:
				failures.append("col %d : pas de chantier après 90 s (%s)" % [col, game.ascent_phase])
				step = 9
		2:
			max_crew_hits = maxi(max_crew_hits, int(ps.crew.crew_hits) + int(ps.crew.crew_deposits))
			if str(game.ascent_phase) != "chantier":
				_expect(ps.open_passes == col, "col %d ouvert (%d)" % [col, ps.open_passes])
				_expect(ps.boulders_toppled == PassPlan.boulders(col), "col %d : gros rochers basculés (%d)" % [col, ps.boulders_toppled])
				if col >= PassPlan.CREW_FROM:
					_expect(max_crew_hits > 0, "col %d : les Fidèles ont travaillé" % col)
				times.append("col %d %.0f s (Fidèles %d gestes, outils %s)" % [col, timer, max_crew_hits, str(game.tools)])
				max_crew_hits = 0
				col += 1
				if col > PassPlan.PLAYABLE:
					_expect(not ps.needs_work(PassPlan.PLAYABLE + 1), "après le col 6, les cols s'ouvrent seuls")
					_expect(ps.economy.earned > 0 and ps.economy.forged > 0, "boucle de gain : pierres livrées → éclats → outils forgés au chantier (%d éclats, %d achats)" % [ps.economy.earned, ps.economy.forged])
					_expect(ps.carry_capacity() >= 4, "au col 6, au moins le panier a été forgé au chantier")
					step = 9
				else:
					step = 3
					timer = 0.0
			elif timer > 600.0:
				failures.append("col %d : chantier inachevé en 600 s (blocs %d, rochers %d, pierres %d/%d)" % [col, ps.blocks_left(), ps.boulders.left(), ps.deposited, PassPlan.stones_needed(col)])
				step = 9
		3:
			if str(game.ascent_phase) == "climb" and timer > 1.0:
				# Une montée de 2 min 30 : les Fidèles dégagent déjà le col suivant.
				ps.crew.climb_seconds += 150.0
				_start_col()
				step = 1
				timer = 0.0
			elif timer > 120.0:
				failures.append("col %d : la montée ne reprend pas (%s)" % [col, game.ascent_phase])
				step = 9
		9:
			print("CHANTIER_COLS " + " · ".join(times))
			_finish()
			step = 10
	return false

func Progression():
	return load("res://scripts/progression.gd")

func _start_col() -> void:
	# Deux Fidèles à partir du col 3 (5 rangs de Témoins).
	game.upgrade_levels["temoins"] = maxi(int(game.upgrade_levels.get("temoins", 0)), 5)
	game.effort = maxf(float(game.effort), 50000.0)
	# Le harnais demande l'Atelier des Fidèles (arbre) : rang 1 acheté.
	game.upgrade_levels["atelier"] = maxi(int(game.upgrade_levels.get("atelier", 0)), 1)
	var target: float = float(game.current_summit_m()) - 8.0
	var z: float = game.BOULDER_START_Z - target * game.WORLD_Z_PER_METER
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
		print("CHANTIER_COLS_TEST_OK")
		quit(0)
	else:
		for f in failures:
			printerr("CHANTIER_COLS_TEST_FAIL: " + f)
		quit(1)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

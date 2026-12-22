extends SceneTree

# Test headless de l'arbre de la Révolte (V15.6) : coûts, prérequis, effets,
# achat dans la scène, Mémoire du rocher à l'Offrande, sauvegarde des nouveaux nœuds.
# Lancement : godot --headless --path SISYPHUS_V9_2 -s res://tests/progression_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]
const Progression = preload("res://scripts/progression.gd")
const Forge = preload("res://scripts/forge.gd")
const Fates = preload("res://scripts/fates.gd")
const Constructions = preload("res://scripts/constructions.gd")

var failures: Array[String] = []
var stashed := {}
var done := false

func _process(_delta: float) -> bool:
	if done:
		return true
	done = true
	_stash_player_saves()
	_check_rules()
	_check_scene()
	_restore_player_saves()
	if failures.is_empty():
		print("PROGRESSION_TEST_OK")
		quit(0)
	else:
		for failure in failures:
			printerr("PROGRESSION_TEST_FAIL: " + failure)
		quit(1)
	return false

func _check_rules() -> void:
	var levels := Progression.empty_levels()
	_expect(levels.size() >= 19, "l'arbre doit compter au moins 19 nœuds (%d)" % levels.size())
	for key in Progression.NODES.keys():
		var node: Dictionary = Progression.NODES[key]
		for required_key in node.requires.keys():
			_expect(Progression.NODES.has(required_key), "%s : prérequis inconnu %s" % [key, required_key])
		_expect(Progression.cost(key, 1) > Progression.cost(key, 0), "%s : le coût doit croître" % key)
	_expect(Progression.lock_reason(levels, "obstination") == "", "Obstination doit être achetable d'emblée")
	_expect(Progression.lock_reason(levels, "ferveur") != "", "Ferveur doit être verrouillée au départ")
	_expect(Progression.is_hidden(levels, "rage"), "Rage doit être en silhouette au départ")
	_expect(is_equal_approx(Progression.faith_per_meter_multiplier(levels, 0.0, false), 1.0), "Foi de base : 1 par mètre")
	levels["obstination"] = 10
	_expect(is_equal_approx(Progression.obstination_multiplier(levels), 1.6 * 2.0), "palier ×2 au rang 10 d'Obstination")
	levels["ferveur"] = 2
	var calm := Progression.faith_per_meter_multiplier(levels, 10.0, true)
	var fervent := Progression.faith_per_meter_multiplier(levels, 80.0, true)
	_expect(is_equal_approx(fervent / calm, 1.5), "Ferveur rang 2 : +50 % avec élan haut")
	levels["souffle"] = 4
	_expect(is_equal_approx(Progression.max_stamina(levels), 160.0), "Souffle long : endurance max 160")
	# Déblocages de fin de partie : scellés tant que le sommet requis n'est pas atteint.
	Progression.summits_reached = 0
	_expect(Progression.is_hidden(levels, "procession"), "La Procession doit rester en silhouette avant le 15e sommet")
	levels["temoins"] = 10
	_expect(Progression.lock_reason(levels, "procession").contains("Sommet n°15"), "La Procession doit exiger le sommet n°15 (Les Jalons)")
	Progression.summits_reached = 15
	_expect(Progression.lock_reason(levels, "procession") == "", "La Procession doit s'ouvrir au 15e sommet")
	levels["procession"] = 2
	_expect(is_equal_approx(Progression.procession_faith_multiplier(levels), 1.2), "Procession rang 2 : +20 % de Foi")
	levels["foulee"] = 1
	_expect(Progression.stride_active(levels, 95.0) and not Progression.stride_active(levels, 50.0), "Foulée de titan seulement au-delà de 90 % d'élan")
	levels["rampe"] = 2
	_expect(is_equal_approx(Progression.marche_factor(levels), 0.25), "Rampe rang 2 : marches plus douces")
	Progression.summits_reached = 0
	levels["memoire"] = 10
	_expect(Progression.faith_kept_on_prestige(levels) <= 0.30, "Mémoire du rocher plafonnée à 30 %")

func _check_scene() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	_expect(game.upgrade_levels.has("obstination"), "la scène doit utiliser les nœuds de la Révolte")
	game.effort = 100000.0
	game.stone_fragments = 500
	game.upgrade_purchase_mode = "one"
	var before_effort: float = game.effort
	game._buy_upgrade("obstination")
	_expect(int(game.upgrade_levels["obstination"]) == 1, "achat d'Obstination refusé")
	_expect(is_equal_approx(before_effort - game.effort, Progression.cost("obstination", 0)), "Obstination : coût prélevé incorrect")
	game._buy_upgrade("rage")
	_expect(int(game.upgrade_levels["rage"]) == 0, "Rage achetée sans prérequis")
	var push_before: float = game.push_power
	game._buy_upgrade("arms")
	_expect(game.push_power > push_before, "Épaules de titan doit augmenter la poussée active")
	# V15.72 : l'arbre s'ouvre par sommet (Volonté au 2e, Ingéniosité au 3e, Forge au 1er).
	game.upgrade_purchase_mode = "max"
	game._buy_upgrade("priere")
	_expect(int(game.upgrade_levels["priere"]) == 0, "la Volonté reste scellée avant le 2e sommet")
	_expect(Progression.lock_reason(game.upgrade_levels, "atelier").contains("Sommet n°3"), "l'Ingéniosité attend le 3e sommet")
	_expect(Forge.lock_reason(game.upgrade_levels, "mains") != "", "la Forge attend le 1er sommet")
	game.summit_count = 3
	Progression.summits_reached = 3
	game._buy_upgrade("priere")
	_expect(int(game.upgrade_levels["priere"]) > 1, "achat MAX de Prière muette")
	# V16.08 : ×10 achète au plus 10 rangs d'un coup.
	game.effort = 1.0e12
	var rest_before := int(game.upgrade_levels["rest"])
	game.upgrade_purchase_mode = "ten"
	game._buy_upgrade("rest")
	_expect(int(game.upgrade_levels["rest"]) == rest_before + 10, "achat ×10 : %d rangs" % (int(game.upgrade_levels["rest"]) - rest_before))
	game.upgrade_purchase_mode = "max"
	var faith_before: float = game.effort
	game._process(1.0)
	_expect(game.effort > faith_before, "la Prière doit produire de la Foi passive")
	# V15.72 : paliers ×2 aux rangs ronds, Fidèles qui rachètent l'Obstination, Révolte en racine cubique.
	_expect(Progression.rank_milestone_multiplier({"priere": 25}, "priere") == 4.0, "Prière rang 25 : ×4")
	_expect(Progression.next_rank_milestone({"temoins": 12}, "temoins") == 25, "Fidèles : prochain palier au rang 25")
	_expect(Fates.revolt_for_height(20000.0) == 28 and Fates.revolt_for_height(160000.0) == 56, "Révolte : racine cubique raccordée à 20 km")
	var obst_before := int(game.upgrade_levels["obstination"])
	game.upgrade_levels["temoins"] = 4
	game.effort = 1.0e7
	game._disciples_step(1.0)
	_expect(int(game.upgrade_levels["obstination"]) == obst_before, "pas de rachat avant Témoins rang 5")
	game.upgrade_levels["temoins"] = 5
	game._disciples_step(1.0)
	_expect(int(game.upgrade_levels["obstination"]) > obst_before, "les Fidèles rachètent l'Obstination")
	# Forge (V15.43) : mains forgeables d'emblée, levier verrouillé sans Treuil et contrepoids ;
	# chaque palier se forge dans l'une de deux variantes qui changent un geste.
	game.stone_fragments = 500
	game._forge_tool("mains", "a")
	_expect(int(game.tools["mains"]) == 1 and game.tool_variants["mains"] == "a", "forge des mains (Gantelets) refusée")
	# V15.95 : sur le corps du kit, le gantelet est moulé sur l'avant-bras (enfant du squelette).
	_expect(game.sisyphus.find_child("ForgeGauntlet", true, false) != null, "gantelet absent du bras")
	_expect(Forge.smash_window(game.tools, game.tool_variants) > 0.3, "Gantelets : un coup parfait doit briser les éboulis")
	_expect(Forge.streak_cap_bonus(game.tools, game.tool_variants) == 0, "Gantelets : pas de cran de série en plus")
	game._forge_tool("levier")
	_expect(int(game.tools["levier"]) == 0, "levier forgé sans Treuil et contrepoids")
	game._forge_tool("pieds", "a")
	game._forge_tool("pieds", "a")
	_expect(int(game.tools["pieds"]) == 2, "deux paliers de pieds attendus")
	_expect(is_equal_approx(Forge.no_rollback_seconds(game.tools, game.tool_variants), 0.8), "Grèves palier 2 : 0,8 s sans recul")
	game.cadence.since = 0.1
	_expect(is_zero_approx(game._rollback_multiplier()), "Grèves : pas de recul juste après un coup")
	game.upgrade_levels["atelier"] = 1
	var passive_before: float = game.passive_power
	game._forge_tool("harnais", "b")
	_expect(is_equal_approx(game.passive_power - passive_before, Forge.HARNESS_PASSIVE), "Corde de halage : +0,25 force automatique")
	game._forge_tool("harnais", "a")
	_expect(is_equal_approx(game.passive_power, passive_before), "passer au Joug retire la Corde de halage de la force automatique")
	_expect(Forge.hold_bonus(game.tools, game.tool_variants) > 0.4, "Joug palier 2 : poussée tenue plus forte")
	# Arbre par verbes (V15.43).
	game.upgrade_levels["serie"] = 2
	game._tune_cadence()
	_expect(game.cadence.max_streak == 12, "Souffle du rythme rang 2 : série ×12")
	game.upgrade_levels["justesse"] = 2
	_expect(is_equal_approx(game._cadence_window_bonus(), 0.06), "Justesse du pas : fenêtre +0,06 s")
	game.upgrade_levels["priere"] = 3
	game._choose_amulet("olivier")
	_expect(game.amulet == "olivier", "amulette non portée")
	# V15.36 : la Foi sans pousser comprend aussi l'ancienne production de savoir.
	_expect(is_equal_approx(game._passive_faith() / (Progression.passive_faith_per_second(game.upgrade_levels, game.distance_m) + game._knowledge_faith_per_second()), 1.25), "Rameau d'olivier : +25 % de Foi")
	# Fatalités (V15.10) : Révolte au sommet, rangs brisés, effets.
	_expect(Fates.revolt_for_height(2500.0) == 10, "Révolte : floor(sqrt(2500/25)) = 10")
	var stamina_cap: float = game._max_stamina()
	var summit: float = game.current_summit_m()
	var revolt_before: int = game.revolt
	game._begin_fall()
	_expect(game.revolt == revolt_before + Fates.revolt_for_height(summit), "la chute au sommet doit rapporter de la Révolte")
	game.revolt += 1000
	game._break_fate("hades")
	_expect(int(game.fate_ranks["hades"]) == 1, "Lassitude non fissurée")
	_expect(game._max_stamina() > stamina_cap, "briser Hadès doit rendre de l'endurance max")
	for i in range(5):
		game._break_fate("zeus")
	_expect(is_zero_approx(Fates.lightning_interval(game.fate_ranks)), "Zeus brisé : plus de foudre")
	_expect(not game.gods_bored, "les dieux ne doivent pas encore se lasser")
	# Montagne aménagée (V15.11) : horloges, autel, réserve, effets de pente.
	game._end_descent()
	game.stone_fragments = 500
	game.effort += 100000.0
	game._build_work("altar")
	_expect(bool(game.construction_state.altar), "autel non bâti")
	game._advance_construction_clocks(Constructions.ALTAR_CYCLE_SECONDS * 0.5)
	_expect(is_equal_approx(float(game.construction_state.altar_fill), 0.5), "autel à moitié plein après 10 min")
	var faith_pre_collect: float = game.effort
	game._collect_work("altar")
	_expect(is_equal_approx(game.effort, faith_pre_collect), "un autel pas plein ne doit rien rendre")
	game._advance_construction_clocks(Constructions.ALTAR_CYCLE_SECONDS)
	game._collect_work("altar")
	_expect(game.effort > faith_pre_collect and is_zero_approx(float(game.construction_state.altar_fill)), "collecte de l'autel plein")
	var state := Constructions.empty_state()
	state.cales = [50.0, 120.0]
	state.marches = [300.0]
	_expect(is_equal_approx(Constructions.cale_below(state, 130.0), 120.0), "cale la plus haute sous le rocher")
	_expect(Constructions.cale_below(state, 20.0) < 0.0, "aucune cale sous 20 m")
	_expect(Constructions.resistance_multiplier(state, 310.0) < 1.0 and is_equal_approx(Constructions.resistance_multiplier(state, 400.0), 1.0), "marches : pente adoucie seulement autour d'elles")
	game.construction_state.cales = [42.0]
	game._rebuild_constructions()
	_expect(game.construction_nodes.size() == 2, "cale et autel doivent être visibles (%d)" % game.construction_nodes.size())
	# Sauvegarde / rechargement des nouveaux nœuds.
	var expected_constructions: Dictionary = game.construction_state.duplicate(true)
	var expected_fates: Dictionary = game.fate_ranks.duplicate()
	var expected_revolt: int = game.revolt
	var expected_spent: int = game.revolt_spent
	var expected_tools: Dictionary = game.tools.duplicate()
	var expected_amulet: String = game.amulet
	var expected: Dictionary = game.upgrade_levels.duplicate()
	game._save_game()
	root.remove_child(game)
	game.free()
	var second = load("res://scenes/main.tscn").instantiate()
	root.add_child(second)
	for key in expected.keys():
		_expect(int(second.upgrade_levels[key]) == int(expected[key]), "rang de %s perdu au rechargement" % key)
	for slot in expected_tools.keys():
		_expect(int(second.tools[slot]) == int(expected_tools[slot]), "outil %s perdu au rechargement" % slot)
	_expect(second.amulet == expected_amulet, "amulette perdue au rechargement")
	_expect(second.fate_ranks == expected_fates, "Fatalités perdues au rechargement")
	_expect(second.construction_state.cales == expected_constructions.cales and bool(second.construction_state.altar), "constructions perdues au rechargement")
	_expect(second.revolt == expected_revolt and second.revolt_spent == expected_spent, "Révolte perdue au rechargement")
	# Mémoire du rocher : une part de Foi survit à l'Offrande.
	second.distance_m = 2500.0
	second.effort = 10000.0
	second.upgrade_levels["memoire"] = 2
	second.amulet = ""
	second._perform_prestige()
	_expect(is_equal_approx(second.effort, 1000.0), "Mémoire du rocher rang 2 : 10 %% de Foi gardée (%.1f)" % second.effort)
	_expect(int(second.upgrade_levels["memoire"]) == 0, "l'arbre doit être réinitialisé à l'Offrande")
	_expect(int(second.tools["mains"]) == 0 and second.amulet == "", "les outils doivent être réinitialisés à l'Offrande")
	_expect(second.construction_state.cales.is_empty() and bool(second.construction_state.altar), "Offrande : cales retirées, autel conservé")
	root.remove_child(second)
	second.free()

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

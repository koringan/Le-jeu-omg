extends SceneTree

# Joueur simulé (non lancé en CI) : pousse, cale sur les raidillons, ramasse les éclats,
# achète le nœud le moins cher, forge, brise les Fatalités, et journalise sommets et blocages.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/playtest_bot.gd -- 3600
# La sauvegarde locale est mise de côté puis restaurée à la fin.
const Fates = preload("res://scripts/fates.gd")
const Progression = preload("res://scripts/progression.gd")
# Prototype chantier libre : true = cols ouverts, montée seule (coût par image).
var skip_chantier := false
var game
var t := 0.0
var shop_t := 0.0
var cycle_phase_time := {}
var goals_logged := false
var econ_t := 0.0
var econ_foi := 0.0
var foi_spent := 0.0
var print_t := 0.0
var mode := "push"
var last_encounter := ""
var last_claimed := 0
var last_summits := 0
var best_pos := 0.0
var best_pos_t := 0.0
var max_t := 3600.0
const SAVE_FILES := ["user://sisyphus_save.json", "user://sisyphus_save.json.bak", "user://sisyphus_save.json.tmp"]
var stashed := {}
var seen_unlocks := {}
var cry_rate := 0.8
var levels_at_summit := 0
var human := false
var devers_correct := true
var devers_passive := false
# Foi gagnée au total (les achats ne la diminuent pas).
var faith_earned := 0.0
var faith_last := 0.0
var bored_logged := false
var own_fall_logged := false
var bored_summits := 0
var gestures_on := false
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: max_t = float(args[0])
	# Second argument : taux de réussite du Cri de Révolte (défaut 0,8 ; 0 = n'appuie jamais).
	if args.size() > 1: cry_rate = float(args[1])
	# Troisième argument : 0 = le joueur simulé ne corrige pas le Dévers.
	# -1 = ne touche jamais Q/D (pire cas).
	if args.size() > 2:
		devers_correct = float(args[2]) > 0.5
		devers_passive = float(args[2]) < -0.5
	# Quatrième argument : profil « human » = tient Z jusqu'à l'épuisement, achète toutes les 20 s
	# (2 achats au plus), ne pose pas de cales, ne lâche l'héroïque que face aux gardiens.
	if args.size() > 3: human = args[3] == "human"
	# Cinquième argument : « gestes » = se sert des outils actifs 1-4 sur leur terrain.
	if args.size() > 4: gestures_on = args[4] == "gestes"
func _process(delta: float) -> bool:
	if game == null:
		for p in SAVE_FILES:
			if FileAccess.file_exists(p):
				stashed[p] = FileAccess.get_file_as_bytes(p)
				DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
		game.tutorial_panel.visible = false
		game.cadence_autoplay = true
		if skip_chantier and game.get("pass_site") != null:
			game.pass_site.open_passes = 99
		game.gestures.autopilot = gestures_on
		if game.cry != null:
			game.cry.autoplay_rate = cry_rate
		if game.hazards != null:
			game.hazards.autopilot_corrects_devers = devers_correct
			game.hazards.autopilot_passive = devers_passive
		return false
	t += delta
	# Temps par phase du cycle courant (montée, chute, redescente…), journalisé à chaque sommet.
	var ph: String = str(game.ascent_phase)
	cycle_phase_time[ph] = float(cycle_phase_time.get(ph, 0.0)) + delta
	if game.effort > faith_last:
		faith_earned += game.effort - faith_last
	faith_last = game.effort
	if game.event_panel.visible and game.event_buttons.get_child_count() > 0:
		(game.event_buttons.get_child(0) as Button).emit_signal("pressed")
	if game.ascent_phase == "climb":
		var kind: String = game.current_slope_kind
		if human:
			mode = "rest" if game.exhausted else "push"
		elif mode == "push" and game.stamina <= 1.0: mode = "rest"
		elif mode == "rest" and game.stamina >= game._max_stamina() * 0.95: mode = "push"
		game.active_push = mode == "push"
		game.bracing = mode == "rest" and kind == "raidillon"
		if game.encounter != null:
			game.bracing = mode == "rest"
			if str(game.encounter.key) == "athena" and game.encounter.window_open:
				game.active_push = false
				game.bracing = true
			if str(game.encounter.key) != last_encounter:
				last_encounter = str(game.encounter.key)
				print("ENCOUNTER %s at t=%d" % [last_encounter, t])
		# V15.74 : l'héroïque se garde ; le joueur simulé la lâche sur un raidillon ou face à un gardien.
		if mode == "push" and ((kind == "raidillon" and not human) or game.encounter != null) and game.heroic.charges > 0:
			game._release_heroic()
		var pos: float = game.climb_position_m()
		if pos > best_pos + 1.0:
			best_pos = pos; best_pos_t = t
		if t - best_pos_t > 240.0:
			print("STUCK t=%d pos=%.1f kind=%s passive=%.2f push=%.2f" % [t, pos, kind, game.passive_power, game.push_power])
			best_pos_t = t
	else:
		best_pos = 0.0; best_pos_t = t
		if game.ascent_phase == "descent":
			var target_x: float = game.descent_x
			var best := 1e9
			for s in game.descent_shards:
				if is_instance_valid(s) and s.visible and s.global_position.z > game.descent_z and s.global_position.z - game.descent_z < best:
					best = s.global_position.z - game.descent_z; target_x = s.global_position.x
			# bot steers by directly moving (no key input in headless)
			game.descent_x = move_toward(game.descent_x, target_x, 4.2 * delta)
	shop_t += delta
	if shop_t >= (20.0 if human else 2.0):
		shop_t = 0.0
		for i in range(2 if human else 6):
			var best_key := ""
			var best_cost := 1e30
			for key in Progression.NODES.keys():
				if game._upgrade_lock_reason(key) != "" or Progression.is_maxed(game.upgrade_levels, key): continue
				var c := Progression.cost(key, int(game.upgrade_levels[key]))
				if game._currency_amount(str(Progression.NODES[key].currency)) >= c and c < best_cost:
					best_cost = c; best_key = key
			if best_key == "": break
			if str(Progression.NODES[best_key].currency) == "foi": foi_spent += best_cost
			game._buy_upgrade(best_key)
		for slot in ["mains", "pieds", "levier", "harnais"]:
			game._forge_tool(slot)
		if game.amulet == "":
			game._choose_amulet("olivier")
		# Montagne aménagée : autel et réserve, puis une cale sur chaque raidillon.
		for work in ["altar", "reserve"]:
			game._construction_action(work)
		if game.ascent_phase == "climb" and game.current_slope_kind == "raidillon" and not human:
			game._place_cale()
		for god in ["zeus", "hera", "hades", "hermes", "thanatos"]:
			game._break_fate(god)
	if game.guardian_trials_claimed.size() != last_claimed:
		last_claimed = game.guardian_trials_claimed.size()
		print("GUARDIAN DEFEATED %s at t=%d" % [str(game.guardian_trials_claimed), t])
	for key in game.upgrade_levels.keys():
		if int(game.upgrade_levels[key]) > 0 and not seen_unlocks.has(key):
			seen_unlocks[key] = t
			print("UNLOCK node %s at t=%d (summit %d)" % [key, t, game.summit_count])
	for slot in game.tools.keys():
		var tool_key := "tool_%s_%d" % [slot, int(game.tools[slot])]
		if int(game.tools[slot]) > 0 and not seen_unlocks.has(tool_key):
			seen_unlocks[tool_key] = t
			print("UNLOCK %s at t=%d (summit %d)" % [tool_key, t, game.summit_count])
	if game.summit_count != last_summits:
		last_summits = game.summit_count
		var total_cycle := 0.0
		for k in cycle_phase_time.keys(): total_cycle += float(cycle_phase_time[k])
		var off_climb: float = float(cycle_phase_time.get("fall", 0.0)) + float(cycle_phase_time.get("descent", 0.0))
		print("CYCLE %d climb=%.0f fall=%.0f descent=%.0f other=%.0f share_fall_descent=%.0f%%" % [last_summits, float(cycle_phase_time.get("climb", 0.0)), float(cycle_phase_time.get("fall", 0.0)), float(cycle_phase_time.get("descent", 0.0)), total_cycle - off_climb - float(cycle_phase_time.get("climb", 0.0)), 100.0 * off_climb / maxf(0.001, total_cycle)])
		cycle_phase_time = {}
		var levels_now := 0
		for k in game.upgrade_levels.keys(): levels_now += int(game.upgrade_levels[k])
		print("BUYS cycle %d : %d rangs achetes (%d au total)" % [last_summits, levels_now - levels_at_summit, levels_now])
		levels_at_summit = levels_now
		print("SUMMIT %d at t=%d (record %.0f, revolt %d/%d, fates %s, tools %s, cales %d, slips %d, foi %.0f, gagnee %.0f, eclats %d, gestes %s)" % [last_summits, t, game.distance_m, game.revolt - game.revolt_spent, game.revolt, str(game.fate_ranks), str(game.tools), game.construction_state.cales.size(), game.hazards.slips_total, game.effort, faith_earned, game.stone_fragments, str(game.gestures.used)])
	# Économie : revenu de Foi (brut) et prix du nœud de Foi le moins cher encore achetable plus tard.
	econ_t += delta
	if econ_t >= 60.0:
		var income: float = (game.effort - econ_foi + foi_spent) / econ_t
		var cheapest := 1e30
		var cheapest_key := ""
		for key in Progression.NODES.keys():
			if str(Progression.NODES[key].currency) != "foi" or Progression.is_maxed(game.upgrade_levels, key) or game._upgrade_lock_reason(key) != "": continue
			var c := Progression.cost(key, int(game.upgrade_levels[key]))
			if c < cheapest:
				cheapest = c; cheapest_key = key
		print("ECON t=%d income=%.1f/s cheapest=%.0f wait=%.1f min summits=%d key=%s" % [t, income, cheapest, cheapest / maxf(0.001, income) / 60.0, game.summit_count, cheapest_key])
		econ_t = 0.0; econ_foi = game.effort; foi_spent = 0.0
	if not goals_logged and t >= 1800.0 and game.hud_reveal != null:
		goals_logged = true
		print("GOALS changes_in_30min=%d" % game.hud_reveal.goal_changes)
	print_t += delta
	if print_t >= 300.0:
		print_t = 0.0
		print("t=%d phase=%s pos=%.0f rec=%.0f foi=%.0f eclats=%d passive=%.2f push=%.2f speed=%.2f lvl=%s" % [t, game.ascent_phase, game.climb_position_m(), game.distance_m, game.effort, game.stone_fragments, game.passive_power, game.push_power, game.physical_speed, str(game.upgrade_levels)])
	if game.gods_bored and not bored_logged:
		bored_logged = true
		print("GODS_BORED t=%d summits=%d record=%.0f revolt=%d" % [t, game.summit_count, game.distance_m, game.revolt])
		bored_summits = game.summit_count
		# V15.59 : la partie continue jusqu'à la chute poussée par Sisyphe, puis 5 min de partie libre.
	if game.own_fall and not own_fall_logged:
		own_fall_logged = true
		print("OWN_FALL t=%d summits=%d (sommets après l'ennui : %d)" % [t, game.summit_count, game.summit_count - bored_summits])
		max_t = minf(max_t, t + 300.0)
	if t > max_t:
		print("END t=%d summits=%d own_fall=%s phase=%s" % [t, game.summit_count, str(game.own_fall), game.ascent_phase])
		if game.hazards != null:
			print("PATH dodges=%d offerings=%d/%d smashed=%d clean_summits=%d slips=%d" % [game.hazards.dodges, game.hazards.offerings, game.hazards.offerings_spawned, game.hazards.smashed, game.hazards.clean_summits, game.hazards.slips_total])
		if game.rites != null:
			print("RITES omens=%d vows_kept=%d feats=%d/%d best_pace=%.1f streak_hold=%.0f" % [game.rites.omens.caught, game.rites.vows_kept, game.rites.feats_done.size(), game.rites.Feats.FEATS.size(), game.rites.best_regain_pace, game.rites.best_streak_hold])
		if game.cry != null:
			print("CRY rate=%.2f cries=%d perfect=%d best=%d revolt_total=%d" % [cry_rate, game.cry.cries, game.cry.perfect_falls, game.cry.best_bonus, game.revolt])
		print("END t=%d summits=%d record=%.0f" % [t, game.summit_count, game.distance_m])
		game.set_process(false)
		game.set_physics_process(false)
		print("PASSIVE_TOTAL=%.3f passive_power=%.3f mult=%.3f foi=%.0f eclats=%d levels=%s fates=%s weight=%.3f biome=%.3f" % [game.passive_power * game._passive_force_multiplier(), game.passive_power, game._passive_force_multiplier(), game.effort, game.stone_fragments, str(game.upgrade_levels), str(game.fate_ranks), Fates.weight_multiplier(game.fate_ranks, int(game.distance_m / 500.0)), game._biome_passive_multiplier()])
		game.queue_free()
		for p in SAVE_FILES:
			if FileAccess.file_exists(p): DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
		for p in stashed.keys():
			var f := FileAccess.open(p, FileAccess.WRITE)
			if f: f.store_buffer(stashed[p])
		quit(0)
	return false

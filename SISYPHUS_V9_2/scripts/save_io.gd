extends RefCounted
# V15.86 — Sauvegarde et chargement de la partie, sortis de main.gd sans changer le comportement.
# Les fonctions gardent leurs noms ; main.gd garde de petites fonctions relais (mêmes noms) qui appellent celles-ci.
# `game` est le nœud principal (main.gd).

const AscentCycle = preload("res://scripts/ascent_cycle.gd")
const Constructions = preload("res://scripts/constructions.gd")
const Fates = preload("res://scripts/fates.gd")
const Forge = preload("res://scripts/forge.gd")
const HeroicCharges = preload("res://scripts/heroic_charges.gd")
const Progression = preload("res://scripts/progression.gd")
const SaveMigration = preload("res://scripts/save_migration.gd")
const SlopeProfile = preload("res://scripts/slope_profile.gd")

var game

func _init(main_node) -> void:
	game = main_node

# V15.43 : les six anciens nœuds de force automatique sont fusionnés. Une sauvegarde
# qui en a gardé des rangs est remboursée de tout ce qu'ils ont coûté, et ce remboursement
# rachète aussitôt Atelier des Fidèles (Foi) et Treuil et contrepoids (éclats) ; le reste
# est rendu. Appelée une fois au chargement.
func _migrate_legacy_nodes() -> void:
	var foi_back = 0.0
	var eclats_back = 0
	var any = false
	for key in Progression.LEGACY_NODES.keys():
		var level = int(game.upgrade_levels.get(key, 0))
		if level <= 0:
			continue
		any = true
		var spent = Progression.legacy_spent(key, level)
		if str(Progression.LEGACY_NODES[key].currency) == "foi":
			foi_back += spent
		else:
			eclats_back += int(spent)
		game.passive_power -= float(Progression.LEGACY_PASSIVE.get(key, 0.0)) * float(level)
		game.upgrade_levels[key] = 0
	if not any:
		return
	game.passive_power = maxf(0.18, game.passive_power)
	game.effort += foi_back
	game.stone_fragments += eclats_back
	var budgets = {"atelier": foi_back, "machinerie": float(eclats_back)}
	for key in ["atelier", "machinerie"]:
		var budget: float = budgets[key]
		while not Progression.is_maxed(game.upgrade_levels, key):
			var price = Progression.cost(key, int(game.upgrade_levels[key]))
			if price > budget:
				break
			budget -= price
			game._spend_currency(str(Progression.NODES[key].currency), price)
			game._apply_node_rank(key)
			game.upgrade_levels[key] = int(game.upgrade_levels[key]) + 1
		budgets[key] = budget
	game.tree_migration_note = "L'ARBRE A CHANGÉ — %s Foi et %d éclats rendus · Atelier des Fidèles rang %d · Treuil et contrepoids rang %d" % [Progression.format_amount(float(budgets.atelier)), int(budgets.machinerie), int(game.upgrade_levels.atelier), int(game.upgrade_levels.machinerie)]
	game.chronicle_entries.append("L'arbre a changé : les machines sont fusionnées en deux nœuds. %s Foi et %d éclats rendus." % [Progression.format_amount(float(budgets.atelier)), int(budgets.machinerie)])

# Le savoir reçu d'un coup (événements, serments) devient aussitôt de la Foi.
func _melt_knowledge() -> void:
	if game.knowledge > 0.0:
		game.effort += game.knowledge * game.KNOWLEDGE_TO_FAITH
		game.knowledge = 0.0

func _save_game() -> void:
	var data = {"divine_pact": game.divine_pact, "ascension_count": game.ascension_count, "ascension_legacy": game.ascension_legacy, "ascension_records": game.ascension_records, "divine_relics": game.divine_relics, "divine_trials_claimed": game.divine_trials_claimed, "mountain_trials_claimed": game.mountain_trials_claimed, "guardian_trials_claimed": game.guardian_trials_claimed, "guardian_trial_baselines": game.guardian_trial_baselines, "upgrade_purchase_mode": game.upgrade_purchase_mode, "pantheon_devotion": game.pantheon_devotion, "apotheosis_claimed": game.apotheosis_claimed, "lifetime_knowledge_generated": game.lifetime_knowledge_generated, "lifetime_active_push_seconds": game.lifetime_active_push_seconds, "lifetime_stamina_recovered": game.lifetime_stamina_recovered, "lifetime_high_momentum_seconds": game.lifetime_high_momentum_seconds, "tutorial_seen": game.tutorial_seen, "shadows_enabled": game.shadows_enabled, "fullscreen_enabled": game.fullscreen_enabled, "audio_volume_step": game.audio_volume_step, "quality_preset": game.quality_preset, "fps_cap": game.fps_cap, "heroic_burst_cooldown": game.heroic_burst_cooldown, "specialization": game.specialization, "specialization_mastery": game.specialization_mastery, "automation_doctrine": game.automation_doctrine, "distance_m": game.distance_m, "summit_count": game.summit_count, "climb_position_m": game.climb_position_m(), "effort": game.effort, "knowledge": game.knowledge, "divine_favor": game.divine_favor, "divine_favor_spent": game.divine_favor_spent, "divine_blessings": game.divine_blessings, "stone_fragments": game.stone_fragments, "stamina": game.stamina, "push_momentum": game.push_momentum, "upgrade_levels": game.upgrade_levels, "tools": game.tools, "tool_variants": game.tool_variants, "amulet": game.amulet, "fate_ranks": game.fate_ranks, "constructions": game.construction_state, "revolt": game.revolt, "revolt_spent": game.revolt_spent, "gods_bored": game.gods_bored, "own_fall": game.own_fall, "seen_events": game.events.seen if is_instance_valid(game.events) else {}, "push_power": game.push_power, "passive_power": game.passive_power, "passive_knowledge": game.passive_knowledge, "stamina_recovery": game.stamina_recovery, "milestones_claimed": game.milestone_claimed, "chronicle_entries": game.chronicle_entries, "heroic_charges": game.heroic.to_save(), "stats_book": _stats_book().to_save() if _stats_book() != null else {}, "saved_at": int(Time.get_unix_time_from_system())}
	if is_instance_valid(game.rites):
		data["rites"] = game.rites.to_save()
	if is_instance_valid(game.hazards):
		data["path"] = game.hazards.to_save()
	data["furrow"] = game.furrow.to_save(game.distance_m)
	if is_instance_valid(game.cry):
		data["cry"] = game.cry.to_save()
	if game.pass_site != null and is_instance_valid(game.pass_site):
		data["pass_state"] = game.pass_site.to_save()
	# Outils actifs (tool_gestures.gd) : clés optionnelles tool_cooldowns et tool_auto.
	if game.gestures != null and is_instance_valid(game.gestures):
		data.merge(game.gestures.to_save(), true)
	var temp_path = game.SAVE_PATH + ".tmp"
	var temp_file = FileAccess.open(temp_path, FileAccess.WRITE)
	if temp_file == null:
		push_warning("Impossible d’ouvrir le fichier temporaire de sauvegarde.")
		return
	temp_file.store_string(JSON.stringify(data))
	temp_file.flush()
	temp_file.close()
	var save_absolute = ProjectSettings.globalize_path(game.SAVE_PATH)
	var temp_absolute = ProjectSettings.globalize_path(temp_path)
	var backup_path = game.SAVE_PATH + ".bak"
	var backup_absolute = ProjectSettings.globalize_path(backup_path)
	if FileAccess.file_exists(game.SAVE_PATH):
		if FileAccess.file_exists(backup_path):
			DirAccess.remove_absolute(backup_absolute)
		var backup_error = DirAccess.rename_absolute(save_absolute, backup_absolute)
		if backup_error != OK:
			push_warning("La sauvegarde précédente n’a pas pu être déplacée vers le backup.")
			return
	var save_error = DirAccess.rename_absolute(temp_absolute, save_absolute)
	if save_error != OK:
		if FileAccess.file_exists(backup_path):
			DirAccess.rename_absolute(backup_absolute, save_absolute)
		push_warning("Échec du remplacement de la sauvegarde ; restauration du backup tentée.")

# V15.84 — lectures tolérantes : une clé au mauvais type retombe sur sa valeur par défaut,
# sans erreur de script ; une sauvegarde saine se lit exactement comme avant.
func _save_bool(parsed: Dictionary, key: String, default_value: bool) -> bool:
	var value = parsed.get(key, default_value)
	if value is bool:
		return value
	if value is int or value is float:
		return value != 0
	return default_value

func _stats_book():
	var hud = game.get("hud_reveal")
	if hud == null or not is_instance_valid(hud):
		return null
	var tablet = hud.get("tablet")
	if tablet == null or not is_instance_valid(tablet):
		return null
	return tablet.get("stats")

func _save_dict(parsed: Dictionary, key: String) -> Dictionary:
	var value = parsed.get(key, {})
	return value if value is Dictionary else {}

func _load_game() -> void:
	# V15.40 : user:// ne dépend plus de la version ; au premier lancement, on reprend
	# la partie restée dans un ancien dossier versionné (copie, rien n'est effacé).
	# Pas pendant les tests headless (-s), qui ne doivent pas lire la vraie partie.
	# PROTOTYPE chantier libre : dossier de sauvegarde à part (Sisyphus_Chantier), jamais d'import.
	var separate_proto := str(ProjectSettings.get_setting("application/config/custom_user_dir_name", "Sisyphus")) != "Sisyphus"
	if not separate_proto and game.get_tree() != null and game.get_tree().get_script() == null:
		var imported = SaveMigration.import_legacy(game.SAVE_PATH)
		if imported != "":
			print("Sauvegarde reprise depuis l'ancien dossier : " + imported)
	var parsed: Dictionary = {}
	var loaded_backup = false
	for candidate_path in [game.SAVE_PATH, game.SAVE_PATH + ".bak"]:
		if not FileAccess.file_exists(candidate_path):
			continue
		var candidate_file = FileAccess.open(candidate_path, FileAccess.READ)
		if candidate_file == null:
			continue
		var candidate_data = JSON.parse_string(candidate_file.get_as_text())
		candidate_file.close()
		if typeof(candidate_data) == TYPE_DICTIONARY:
			parsed = candidate_data
			loaded_backup = candidate_path != game.SAVE_PATH
			break
	if parsed.is_empty():
		game.last_boulder_z = game.boulder.global_position.z
		game.boulder_peak_z = game.last_boulder_z
		game.cycle_peak_z = game.last_boulder_z
		return
	if loaded_backup:
		print("Sauvegarde principale invalide : restauration depuis le backup.")
	game.quality_preset = clampi(int(parsed.get("quality_preset", 1)), 0, 2)
	game.fps_cap = int(parsed.get("fps_cap", 120))
	if not [0, 60, 120, 240].has(game.fps_cap):
		game.fps_cap = 120
	game.tutorial_seen = _save_bool(parsed, "tutorial_seen", false)
	if is_instance_valid(game.rites):
		game.rites.load_from(parsed.get("rites", {}))
	if is_instance_valid(game.hazards):
		game.hazards.load_from(parsed.get("path", {}))
	if is_instance_valid(game.cry):
		game.cry.load_from(parsed.get("cry", {}))
	game.shadows_enabled = _save_bool(parsed, "shadows_enabled", true)
	game.fullscreen_enabled = _save_bool(parsed, "fullscreen_enabled", false)
	game.audio_volume_step = clampi(int(parsed.get("audio_volume_step", 2)), 0, 3)
	game.heroic_burst_cooldown = clampf(float(parsed.get("heroic_burst_cooldown", 0.0)), 0.0, 35.0)
	game.divine_pact = str(parsed.get("divine_pact", ""))
	if game.divine_pact not in ["", "zeus", "athena", "hephaestus"]:
		game.divine_pact = ""
	game.specialization = str(parsed.get("specialization", "")) if parsed.get("specialization", "") is String else ""
	if not game.specialization in ["", "champion", "engineer", "chronicler", "oracle"]:
		game.specialization = ""
	game.specialization_mastery = _save_bool(parsed, "specialization_mastery", false)
	game.automation_doctrine = str(parsed.get("automation_doctrine", ""))
	if game.automation_doctrine not in ["", "traction", "archive", "cooperative"]:
		game.automation_doctrine = ""
	game.distance_m = float(parsed.get("distance_m", 0.0))
	# V15.9 : position dans le cycle (anciennes sauvegardes : au record, sommets déjà dépassés comptés).
	var loaded_position = clampf(float(parsed.get("climb_position_m", game.distance_m)), 0.0, game.distance_m)
	game.summit_count = maxi(0, int(parsed.get("summit_count", AscentCycle.summits_below(game.distance_m))))
	game.furrow.load_from(parsed.get("furrow", null), game.distance_m)
	game.furrow_dirty = true
	game.ascent_phase = "climb"
	game.effort = float(parsed.get("effort", 0.0))
	game.knowledge = float(parsed.get("knowledge", 0.0))
	game.divine_favor = int(parsed.get("divine_favor", 0))
	game.divine_favor_spent = int(parsed.get("divine_favor_spent", 0))
	game.ascension_count = maxi(0, int(parsed.get("ascension_count", 0)))
	game.ascension_records.clear()
	for record_variant in parsed.get("ascension_records", []):
		if typeof(record_variant) == TYPE_DICTIONARY:
			game.ascension_records.append(record_variant)
	while game.ascension_records.size() > 12:
		game.ascension_records.pop_back()
	var saved_legacy: Dictionary = _save_dict(parsed, "ascension_legacy")
	for legacy_key in game.ascension_legacy.keys():
		game.ascension_legacy[legacy_key] = clampi(int(saved_legacy.get(legacy_key, 0)), 0, 10)
	var saved_relics: Dictionary = _save_dict(parsed, "divine_relics")
	for relic_key in game.divine_relics.keys():
		game.divine_relics[relic_key] = clampi(int(saved_relics.get(relic_key, 0)), 0, 5)
	game.divine_trials_claimed.clear()
	for trial_key in parsed.get("divine_trials_claimed", []):
		if str(trial_key) in ["titans", "athena", "hephaestus"]:
			game.divine_trials_claimed.append(str(trial_key))
	game.mountain_trials_claimed.clear()
	for trial_key in parsed.get("mountain_trials_claimed", []):
		if str(trial_key) in ["arms", "breath", "ember", "craft"]:
			game.mountain_trials_claimed.append(str(trial_key))
	game.guardian_trials_claimed.clear()
	for guardian_key in parsed.get("guardian_trials_claimed", []):
		if str(guardian_key) in ["atlas", "cerberus", "athena", "hades"]:
			game.guardian_trials_claimed.append(str(guardian_key))
	game.apotheosis_claimed = _save_bool(parsed, "apotheosis_claimed", false)
	var saved_pantheon_devotion: Dictionary = _save_dict(parsed, "pantheon_devotion")
	for god_key in ["zeus", "athena", "hephaestus"]:
		game.pantheon_devotion[god_key] = clampi(int(saved_pantheon_devotion.get(god_key, 0)), 0, 20)
	game.lifetime_knowledge_generated = maxf(0.0, float(parsed.get("lifetime_knowledge_generated", 0.0)))
	game.upgrade_purchase_mode = str(parsed.get("upgrade_purchase_mode", "one"))
	if not ["one", "five", "ten", "hundred", "max"].has(game.upgrade_purchase_mode):
		game.upgrade_purchase_mode = "one"
	game.guardian_trial_baselines.clear()
	var saved_guardian_baselines: Dictionary = _save_dict(parsed, "guardian_trial_baselines")
	for baseline_key in ["atlas", "cerberus", "athena", "hades"]:
		var baseline_value = saved_guardian_baselines.get(baseline_key, {})
		if typeof(baseline_value) == TYPE_DICTIONARY:
			game.guardian_trial_baselines[baseline_key] = baseline_value
	game.lifetime_active_push_seconds = maxf(0.0, float(parsed.get("lifetime_active_push_seconds", 0.0)))
	game.lifetime_stamina_recovered = maxf(0.0, float(parsed.get("lifetime_stamina_recovered", 0.0)))
	game.lifetime_high_momentum_seconds = maxf(0.0, float(parsed.get("lifetime_high_momentum_seconds", 0.0)))
	var saved_blessings: Dictionary = _save_dict(parsed, "divine_blessings")
	for god in game.divine_blessings.keys():
		game.divine_blessings[god] = int(saved_blessings.get(god, 0))
	game.stone_fragments = int(parsed.get("stone_fragments", 0))
	game.chronicle_entries.clear()
	for entry in parsed.get("chronicle_entries", []):
		game.chronicle_entries.append(str(entry))
	game.next_fragment_distance = (floor(game.distance_m / 100.0) + 1.0) * 100.0
	game.stamina = maxf(0.0, float(parsed.get("stamina", 100.0)))
	game.push_momentum = clampf(float(parsed.get("push_momentum", 0.0)), 0.0, 100.0)
	var saved_levels: Dictionary = _save_dict(parsed, "upgrade_levels")
	for key in game.upgrade_levels.keys():
		game.upgrade_levels[key] = clampi(int(saved_levels.get(key, 0)), 0, int(Progression.NODES[key].max) if Progression.NODES.has(key) else 1000)
	game.stamina = clampf(game.stamina, 0.0, game._max_stamina())
	game.heroic.set_max(HeroicCharges.max_for(Progression.level_of(game.upgrade_levels, "rage")))
	game.heroic.load_from(parsed.get("heroic_charges", 0))
	# V16.14 : statistiques du Registre (clé optionnelle ; absente = compteurs à zéro).
	if _stats_book() != null:
		_stats_book().load_from(parsed.get("stats_book", {}))
	var saved_tools: Dictionary = _save_dict(parsed, "tools")
	for slot in game.tools.keys():
		game.tools[slot] = clampi(int(saved_tools.get(slot, 0)), 0, Forge.MAX_TIER)
	var saved_variants = parsed.get("tool_variants", null)
	game.tool_variants = Forge.empty_variants()
	if game.gestures != null and is_instance_valid(game.gestures):
		game.gestures.load_from(parsed)
	if game.pass_site != null and is_instance_valid(game.pass_site):
		game.pass_site.load_from(parsed)
	if typeof(saved_variants) == TYPE_DICTIONARY:
		for slot in game.tool_variants.keys():
			game.tool_variants[slot] = Forge.variant_of(saved_variants, slot)
	elif Forge.tier_of(game.tools, "mains") > 0:
		# V15.46 — Sauvegarde d'avant la Forge par verbes : les mains donnaient +12 % de
		# poussée par palier. Pour ne rien perdre, le même gain revient en rangs gratuits de
		# Coup juste (+6 % par coup parfait et par rang : deux rangs par palier).
		var free_ranks = 2 * Forge.tier_of(game.tools, "mains")
		game.upgrade_levels["frappe"] = mini(int(Progression.NODES.frappe.max), int(game.upgrade_levels.get("frappe", 0)) + free_ranks)
		game.chronicle_entries.append("La Forge a changé : tes mains forgées deviennent %d rang(s) gratuits de Coup juste." % free_ranks)
	game.amulet = str(parsed.get("amulet", ""))
	var saved_fates: Dictionary = _save_dict(parsed, "fate_ranks")
	for god in game.fate_ranks.keys():
		game.fate_ranks[god] = clampi(int(saved_fates.get(god, 0)), 0, Fates.MAX_RANK)
	game.gods_bored = _save_bool(parsed, "gods_bored", false)
	# Clé optionnelle (V15.59) : une partie déjà terminée sans elle verra la scène au sommet suivant.
	game.own_fall = _save_bool(parsed, "own_fall", false) and game.gods_bored
	game.construction_state = Constructions.sanitize(parsed.get("constructions", {}))
	var construction_saved_at = int(parsed.get("saved_at", 0))
	if construction_saved_at > 0:
		game._advance_construction_clocks(clampf(float(Time.get_unix_time_from_system() - construction_saved_at), 0.0, 86400.0))
	if parsed.has("revolt"):
		game.revolt = maxi(0, int(parsed.get("revolt", 0)))
		game.revolt_spent = clampi(int(parsed.get("revolt_spent", 0)), 0, game.revolt)
	else:
		# Migration V15.9 : chaque ascension passée vaut 5 Révolte (pactes, reliques,
		# spécialisations et doctrines ne sont plus proposés).
		game.revolt = maxi(0, int(parsed.get("ascension_count", 0))) * 5
		game.revolt_spent = 0
	if not Forge.AMULETS.has(game.amulet):
		game.amulet = ""
	if parsed.has("push_power") and parsed.has("passive_power") and parsed.has("stamina_recovery"):
		game.push_power = float(parsed.get("push_power", 2.4))
		game.passive_power = float(parsed.get("passive_power", 0.18))
		game.passive_knowledge = float(parsed.get("passive_knowledge", 0.04 + float(game.divine_favor) * 0.01))
		game.stamina_recovery = float(parsed.get("stamina_recovery", 7.0))
	else:
		game.push_power = 2.4 + float(game.divine_favor) * 0.08 + float(game.upgrade_levels["arms"]) * 0.75 + float(game.divine_blessings["zeus"]) * 0.45
		game.passive_power = 0.18 + float(game.divine_favor) * 0.12 + float(game.upgrade_levels["method"]) * 0.12 + float(game.upgrade_levels["stonework"]) * 0.18 + float(game.upgrade_levels["assistant"]) * 0.22 + float(game.upgrade_levels["winch"]) * 0.42 + float(game.divine_blessings["hephaestus"]) * 0.20
		game.passive_knowledge = 0.04 + float(game.divine_favor) * 0.01 + float(game.upgrade_levels["scribe"]) * 0.12 + float(game.divine_blessings["athena"]) * 0.05
		game.stamina_recovery = 7.0 + float(game.upgrade_levels["rest"]) * 2.5
	_migrate_legacy_nodes()
	game.milestone_claimed.clear()
	for milestone_value in parsed.get("milestones_claimed", []):
		game.milestone_claimed.append(int(milestone_value))
	var saved_at = int(parsed.get("saved_at", 0))
	if saved_at > 0:
		var elapsed = clampf(float(Time.get_unix_time_from_system() - saved_at), 0.0, 28800.0)
		game.heroic_burst_cooldown = maxf(0.0, game.heroic_burst_cooldown - elapsed)
		if elapsed >= 60.0:
			var previous_distance = game.distance_m
			# V15.5 : même règle qu'en jeu (vitesse mesurée, raidillons infranchissables sans force suffisante).
			# V15.9 : moitié du rythme en ligne, arrêt sous le sommet du cycle, Foi passive et savoir à 50 %.
			var climbed = SlopeProfile.offline_distance(loaded_position, game.passive_power * game._passive_force_multiplier(), elapsed, game._offline_cap_m(loaded_position))
			loaded_position += climbed
			var offline_gain = maxf(0.0, loaded_position - game.distance_m)
			var memory_meters = climbed - offline_gain
			# V15.35 : la production de savoir est comptée dans la Foi sans pousser.
			var offline_knowledge = game.passive_knowledge * game._knowledge_multiplier() * elapsed * SlopeProfile.OFFLINE_RATE
			game.distance_m += offline_gain
			var offline_faith = (offline_gain + memory_meters * game._memory_faith_rate()) * game._faith_per_meter(0.0, false) + game._passive_faith() * elapsed * SlopeProfile.OFFLINE_RATE
			game.effort += offline_faith
			game.lifetime_knowledge_generated += offline_knowledge
			game.stone_fragments += maxi(0, int(floor(game.distance_m / 100.0)) - int(floor(previous_distance / 100.0)))
			# Le palier suivant doit tenir compte des mètres déjà gagnés hors ligne,
			# sinon le premier traitement en jeu attribue une seconde fois les mêmes éclats.
			game.next_fragment_distance = (floor(game.distance_m / 100.0) + 1.0) * 100.0
			game.offline_summary = "Hors ligne : +%.1f m gravis / +%s Foi" % [climbed, Progression.format_amount(offline_faith)]
			game.absence_report = {"elapsed": elapsed, "capped": float(Time.get_unix_time_from_system() - saved_at) > 28800.0,
				"climbed": climbed, "record_gain": offline_gain, "faith": offline_faith,
				"fragments": maxi(0, int(floor(game.distance_m / 100.0)) - int(floor(previous_distance / 100.0))),
				"stopped_at_summit": climbed > 0.0 and loaded_position >= game._offline_cap_m(loaded_position - climbed) - 0.5,
				"altar_full": bool(game.construction_state.altar) and float(game.construction_state.altar_fill) >= 1.0,
				"reserve_full": bool(game.construction_state.reserve) and float(game.construction_state.reserve_fill) >= 1.0}
	game._process_milestones()
	# V15.35 : le savoir d'une ancienne sauvegarde devient de la Foi (la clé reste lue).
	_melt_knowledge()
	game._process_divine_trials()
	game._process_mountain_trials()
	game.last_zone = int(game.distance_m / 500.0)
	if is_instance_valid(game.events):
		game.events.seen = _save_dict(parsed, "seen_events")
	if is_instance_valid(game.zone):
		game.zone.set_zone(game.last_zone)
	var restored_z = -1.15 - game.distance_m * game.WORLD_Z_PER_METER
	var position_z = -1.15 - clampf(loaded_position, 0.0, game.distance_m) * game.WORLD_Z_PER_METER
	var restored_surface = 0.6 + (1.0 - position_z) * game.CLIMB_SLOPE
	game.boulder.global_position = Vector3(0.15, restored_surface + 0.95, position_z)
	game.boulder.linear_velocity = Vector3.ZERO
	game.boulder.angular_velocity = Vector3.ZERO
	game.last_boulder_z = position_z
	game.cycle_peak_z = position_z
	game.boulder_peak_z = restored_z

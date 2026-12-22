extends Node

# V15.32 — Rites de l'ascension : ce qui rend chaque montée différente et active.
# - Présages (omens.gd) : défis brefs à saisir en cadence pendant la montée ;
# - Vœux (vows.gd) : un pari choisi au pied après chaque chute, pour la montée suivante ;
# - Exploits (feats.gd) : objectifs permanents, +3 % de Foi chacun ;
# - Course contre l'ombre : la remontée jusqu'au record est chronométrée, battre
#   sa meilleure allure rapporte de la Révolte.
# main.gd ne fait qu'interroger les multiplicateurs et signaler sommet, coup et redescente.

const Omens = preload("res://scripts/omens.gd")
const Vows = preload("res://scripts/vows.gd")
const Feats = preload("res://scripts/feats.gd")
const Fates = preload("res://scripts/fates.gd")
const Progression = preload("res://scripts/progression.gd")
const Lore = preload("res://scripts/lore.gd")
const Guardians = preload("res://scripts/guardians.gd")
const AscentCycle = preload("res://scripts/ascent_cycle.gd")

const REGAIN_MIN_M := 300.0
const OFFER_TITLE := "AU PIED DE LA MONTAGNE — PRONONCE UN VŒU"

var game: Node
var omens = Omens.new()
var vow := ""
var offer_pending := false
var offer_open := false
var offer_keys: Array[String] = []
var feats_done: Array = []
var vows_kept := 0
var best_streak_hold := 0.0
var tireless_summits := 0
var regain_fast60 := 0
var regain_fast20 := 0
var best_regain_pace := 0.0
var last_regain_text := ""
var last_regain_timer := 0.0

var streak_hold := 0.0
var exhausted_this_climb := false
var regain_active := false
var regain_time := 0.0
var regain_from := 0.0
var regain_target := 0.0
var feat_timer := 0.0
var ui_timer := 0.0
var loaded := false

# Chants de Corinthe (lore.gd, V15.52) : gagnés, puis révélés à un moment calme.
var chants_done: Array[String] = []
var chants_pending: Array[String] = []
var _chant_phase := ""
var _chant_climb_time := 0.0
var _chant_idle_time := 0.0
var _chant_dawn_window := false
var _chant_shown_this_cycle := false
var _chant_descent_checked := false

var _panel: PanelContainer
var _omen_label: Label
var _status_label: Label

func setup(main_node: Node, ui_root: Control) -> void:
	game = main_node
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_panel.position = Vector2(-270.0, -214.0)
	_panel.custom_minimum_size = Vector2(540.0, 0.0)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.05, 0.04, 0.72)
	style.border_color = Color(0.86, 0.66, 0.32, 0.9)
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 6.0
	style.content_margin_bottom = 6.0
	_panel.add_theme_stylebox_override("panel", style)
	_panel.visible = false
	ui_root.add_child(_panel)
	_omen_label = Label.new()
	_omen_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_omen_label.add_theme_font_size_override("font_size", 16)
	_omen_label.add_theme_color_override("font_color", Color("f6dfaa"))
	_omen_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_omen_label)
	_status_label = Label.new()
	_status_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_status_label.position = Vector2(-300.0, -66.0)
	_status_label.size = Vector2(600.0, 20.0)
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 13)
	_status_label.add_theme_color_override("font_color", Color("e9d7b0"))
	_status_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_status_label.add_theme_constant_override("outline_size", 4)
	_status_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(_status_label)

# --- Multiplicateurs lus par main.gd -------------------------------------------

func feats_multiplier() -> float:
	return Feats.faith_multiplier(feats_done.size())

func meter_faith_multiplier() -> float:
	return feats_multiplier() * omens.faith_multiplier() * float(Vows.value(vow, "meter_faith", 1.0))

func passive_faith_multiplier() -> float:
	return feats_multiplier() * omens.faith_multiplier() * float(Vows.value(vow, "passive_faith", 1.0))

func force_multiplier() -> float:
	return omens.force_multiplier() * float(Vows.value(vow, "force", 1.0))

func drain_multiplier() -> float:
	return omens.drain_multiplier()

func stamina_multiplier() -> float:
	return float(Vows.value(vow, "stamina", 1.0))

func memory_multiplier() -> float:
	return float(Vows.value(vow, "memory", 1.0))

func _omen_interval() -> float:
	return float(Vows.value(vow, "omen_interval", 1.0))

# --- Événements signalés par main.gd -----------------------------------------

func on_heave(grade: String) -> void:
	if grade == "early" and _vow_has("early_cost"):
		game.stamina = maxf(0.0, game.stamina - float(Vows.value(vow, "early_cost", 0.0)))
	if omens.on_heave(grade, _omen_interval()) == "success":
		_grant_omen(omens.last_caught)

func _vow_has(field: String) -> bool:
	return vow != "" and Vows.VOWS[vow].has(field)

# Au sommet : rend les ajustements du vœu, puis le vœu prend fin.
func on_summit(reached_m: float) -> Dictionary:
	var result := {"revolt": float(Vows.value(vow, "revolt", 1.0)), "summit_faith": float(Vows.value(vow, "summit_faith", 1.0)), "shards": 0}
	if _vow_has("summit_shards"):
		result.shards = Vows.summit_shards(int(game.summit_count))
		game.stone_fragments += int(result.shards)
	if vow != "":
		vows_kept += 1
		_chronicle("%.0f m — Vœu tenu : %s." % [reached_m, Vows.title(vow)])
	if not exhausted_this_climb:
		tireless_summits += 1
	vow = ""
	omens.cancel()
	regain_active = false
	return result

func on_descent_end(stele_used: bool = false, stele_vow: String = "") -> void:
	exhausted_this_climb = false
	streak_hold = 0.0
	var start_m: float = float(game.rock_position_m()) if game.has_method("rock_position_m") else 0.0
	regain_target = float(game.distance_m)
	regain_from = start_m
	regain_time = 0.0
	regain_active = regain_target - regain_from >= REGAIN_MIN_M
	if int(game.summit_count) >= 1:
		offer_keys = Vows.offer(int(game.summit_count), Progression.vow_choices(game.upgrade_levels))
		# V15.46 : le vœu a été choisi aux stèles de la redescente (ou le centre : aucun) ;
		# sinon, repli sur le panneau au pied.
		offer_pending = not stele_used
		if stele_used and Vows.is_valid(stele_vow):
			vow = stele_vow
			_chronicle("Au pied — Sisyphe a touché la stèle : %s." % Vows.title(vow))

# --- Boucle ----------------------------------------------------------------

func _process(delta: float) -> void:
	if game == null or bool(game.game_paused):
		return
	var event_open: bool = is_instance_valid(game.event_panel) and game.event_panel.visible
	if offer_open and event_open and game.event_title.text != OFFER_TITLE:
		# Un événement de la montagne a pris la place : le vœu sera proposé après.
		offer_open = false
		offer_pending = true
	if offer_open and not event_open:
		# Panneau refermé sans choix (tests, autre fenêtre) : pas de vœu.
		offer_open = false
	if offer_pending and not event_open and not offer_open and str(game.ascent_phase) == "climb":
		_show_offer()
		event_open = true
	var climbing: bool = str(game.ascent_phase) == "climb" and game.encounter == null and not event_open
	var position_m: float = float(game.climb_position_m())
	# V15.36 : plus de défis abstraits ; seules les faveurs reçues par les offrandes s'écoulent.
	omens.update(delta, false, position_m, _omen_interval())
	if bool(game.exhausted):
		exhausted_this_climb = true
	if climbing and int(game.cadence.streak) >= 10:
		streak_hold += delta
		best_streak_hold = maxf(best_streak_hold, streak_hold)
	else:
		streak_hold = 0.0
	last_regain_timer = maxf(0.0, last_regain_timer - delta)
	if regain_active and str(game.ascent_phase) == "climb" and not event_open:
		regain_time += delta
		if position_m >= regain_target - 0.5:
			_finish_regain()
	feat_timer += delta
	if feat_timer >= 1.0:
		feat_timer = 0.0
		check_feats(loaded)
		check_chants(loaded)
		loaded = true
	_update_chant_reveal(delta, event_open)
	ui_timer += delta
	if ui_timer >= 0.1:
		ui_timer = 0.0
		_refresh_ui()

# Une offrande ramassée sur le chemin : le don d'un dieu tiré au sort.
# Alléger l'écran (audit de surcharge) : une offrande rend le souffle et un peu de
# Foi (et quelques éclats), sans bienfait nommé ni minuteur. Le dieu qui la reçoit
# reste nommé pour le lore (Chronique, lumière, son). OFFERING_FAITH_SECONDS =
# secondes de Foi de poussée à l'allure du moment (moyenne des anciens bienfaits).
const OFFERING_FAITH_SECONDS := 4.0
const VOW_REMINDER_SECONDS := 6.0
const OFFERING_SHARD_SHARE := 0.25

func grant_offering() -> String:
	var key: String = omens.random_key()
	var data: Dictionary = Omens.info(key)
	omens.caught += 1
	omens.last_caught = key
	# Souffle : l'offrande rend déjà 20 % d'endurance (path_hazards), on y ajoute 20 %.
	game.stamina = minf(game._max_stamina(), float(game.stamina) + game._max_stamina() * 0.2)
	game.exhausted = false
	var speed := maxf(0.5, float(game.physical_speed))
	var faith: float = game._faith_per_meter(game.push_momentum, true) * speed * OFFERING_FAITH_SECONDS
	game.effort += faith
	var shards := int(round(Omens.shard_reward(int(game.summit_count)) * OFFERING_SHARD_SHARE))
	game.stone_fragments += shards
	_banner("OFFRANDE — souffle repris · +%s Foi · +%d éclats" % [Progression.format_amount(faith), shards])
	_chronicle(("%.0f m — Offrande reçue par %s. " % [game.distance_m, data.god]) + Lore.offering_line(str(data.god)))
	game._play_sfx(game.purchase_sfx)
	return str(data.get("god", ""))

func offering_share_multiplier() -> float:
	return 1.0 / maxf(0.25, _omen_interval())

func _grant_omen(key: String) -> void:
	var data: Dictionary = Omens.info(key)
	match str(data.get("reward", "")):
		"breath":
			game.stamina = game._max_stamina()
			game.exhausted = false
		"shards":
			var amount := Omens.shard_reward(int(game.summit_count))
			game.stone_fragments += amount
			_banner("%s — +%d éclats" % [data.boon, amount])
			_chronicle(("%.0f m — %s accorde %d éclats. " % [game.distance_m, data.god, amount]) + Lore.offering_line(str(data.god)))
			game._play_sfx(game.purchase_sfx)
			return
	_banner("OFFRANDE À %s — %s : %s" % [str(data.god).to_upper(), data.boon, data.reward_text])
	_chronicle(("%.0f m — Offrande reçue par %s : %s. " % [game.distance_m, data.god, data.reward_text]) + Lore.offering_line(str(data.god)))
	game._play_sfx(game.purchase_sfx)

func _finish_regain() -> void:
	regain_active = false
	var length := regain_target - regain_from
	var pace := length / maxf(0.1, regain_time)
	if regain_target >= 600.0 and regain_time < 60.0:
		regain_fast60 = 1
	if regain_target >= 600.0 and regain_time < 20.0:
		regain_fast20 = 1
	var reward := 0
	if best_regain_pace > 0.0 and pace > best_regain_pace * 1.001:
		reward = maxi(1, int(floor(float(Fates.revolt_for_height(regain_target)) * 0.15)))
		game.revolt += reward
	best_regain_pace = maxf(best_regain_pace, pace)
	if reward > 0:
		last_regain_text = "Record retrouvé en %s · allure %s m/s, ta meilleure : +%d Révolte" % [_clock(regain_time), _num(pace), reward]
		_chronicle("%.0f m — Plus vite que ton ombre : record retrouvé en %s (+%d Révolte)." % [regain_target, _clock(regain_time), reward])
	else:
		last_regain_text = "Record retrouvé en %s · allure %s m/s (meilleure %s m/s)" % [_clock(regain_time), _num(pace), _num(best_regain_pace)]
	last_regain_timer = 6.0
	_banner(last_regain_text)

# --- Vœux ------------------------------------------------------------------

func _show_offer() -> void:
	offer_pending = false
	if not is_instance_valid(game.event_panel) or offer_keys.is_empty():
		return
	game.event_title.text = OFFER_TITLE
	game.event_text.text = "Le rocher t'attend. Pour cette montée, Sisyphe peut se lier par un vœu : un renoncement contre une récompense, jusqu'au prochain sommet."
	for child in game.event_buttons.get_children():
		child.queue_free()
	for key in offer_keys:
		var button := Button.new()
		button.text = "%s\n%s" % [Vows.title(key), Vows.VOWS[key].text]
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(choose_vow.bind(key))
		game.event_buttons.add_child(button)
	var none := Button.new()
	none.text = "Aucun vœu\nPousser comme avant."
	none.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	none.pressed.connect(choose_vow.bind(""))
	game.event_buttons.add_child(none)
	game.event_panel.visible = true
	game.active_push = false
	offer_open = true

func choose_vow(key: String) -> void:
	vow = key if Vows.is_valid(key) else ""
	offer_open = false
	if is_instance_valid(game.event_panel):
		game.event_panel.visible = false
	game.stamina = minf(game.stamina, game._max_stamina())
	if vow != "":
		_chronicle("Au pied — Sisyphe fait un vœu : %s." % Vows.title(vow))
	game._play_sfx(game.event_sfx)

# --- Exploits --------------------------------------------------------------

func stats() -> Dictionary:
	var fates_total := 0
	for god in game.fate_ranks.keys():
		fates_total += int(game.fate_ranks[god])
	var tool_total := 0
	for slot in game.tools.keys():
		tool_total += int(game.tools[slot])
	return {
		"record": float(game.distance_m),
		"summits": float(game.summit_count),
		"best_streak_hold": best_streak_hold,
		"omens": float(omens.caught),
		"vows_kept": float(vows_kept),
		"regain_fast60": float(regain_fast60),
		"regain_fast20": float(regain_fast20),
		"tireless_summits": float(tireless_summits),
		"guardians": float(game.guardian_trials_claimed.size()),
		"fates": float(fates_total),
		"own_fall": 1.0 if bool(game.get("own_fall")) else 0.0,
		"tool_tiers": float(tool_total),
		"obstination": float(game.upgrade_levels.get("obstination", 0)),
		"dodges": float(game.hazards.dodges) if is_instance_valid(game.hazards) else 0.0,
		"offerings": float(game.hazards.offerings) if is_instance_valid(game.hazards) else 0.0,
		"smashed": float(game.hazards.smashed) if is_instance_valid(game.hazards) else 0.0,
		"clean_summits": float(game.hazards.clean_summits) if is_instance_valid(game.hazards) else 0.0,
		"perfect_falls": float(game.cry.perfect_falls) if is_instance_valid(game.cry) else 0.0,
		"cries": float(game.cry.cries) if is_instance_valid(game.cry) else 0.0,
	}

# announce = false au premier passage après un chargement : une partie ancienne
# reçoit ses exploits déjà mérités en une seule ligne, sans pluie de bandeaux.
func check_feats(announce: bool) -> void:
	var fresh := Feats.newly_done(feats_done, stats())
	if fresh.is_empty():
		return
	for feat in fresh:
		feats_done.append(str(feat.key))
	if announce:
		# Exploits muets (audit de surcharge) : ils s'inscrivent à la Chronique du
		# Registre (I), sans bandeau ni son ; leur +3 % de Foi est toujours acquis.
		for feat in fresh:
			_chronicle("%.0f m — Exploit : %s. Toute la Foi +3 %%." % [game.distance_m, feat.title])
	else:
		_chronicle("Exploits déjà accomplis reconnus : %d (Foi ×%.2f)." % [fresh.size(), feats_multiplier()])

# --- Chants de Corinthe ----------------------------------------------------------

# announce = false au premier passage après un chargement : une partie ancienne
# reçoit en silence les Chants déjà mérités (lisibles dans le Registre).
func check_chants(announce: bool) -> void:
	var fresh := Lore.newly_earned(chants_done, stats())
	if fresh.is_empty():
		return
	for key in fresh:
		chants_done.append(key)
		if announce:
			chants_pending.append(key)
	if not announce:
		_chronicle("Chants de Corinthe déjà gravés : %d/%d (Registre, I)." % [chants_done.size(), Lore.CHANTS.size()])

# Moments calmes (accord du superviseur design, 17/12) : jamais pendant la chute
# ni pendant la poussée. Après un sommet : une fois la dernière paire de stèles
# dépassée (≈ 76 % de la redescente) s'il reste au moins 3 s de marche, sinon à
# l'aube, avant le premier coup. Un Chant par cycle. Avant le premier sommet :
# pendant une pause de poussée (≥ 1,5 s) ou l'épuisement, hors tutoriel et événement.
func _update_chant_reveal(delta: float, event_open: bool) -> void:
	var phase := str(game.ascent_phase)
	if phase != _chant_phase:
		if phase == "fall":
			_chant_shown_this_cycle = false
			_chant_descent_checked = false
		if phase == "climb" and _chant_phase == "descent":
			_chant_climb_time = 0.0
			_chant_dawn_window = true
		_chant_phase = phase
	if phase == "climb":
		_chant_climb_time += delta
		if game._push_is_effective():
			_chant_idle_time = 0.0
			_chant_dawn_window = false
		else:
			_chant_idle_time += delta
	if chants_pending.is_empty() or _chant_shown_this_cycle:
		return
	if is_instance_valid(game.hud_reveal) and game.hud_reveal.has_method("chant_visible") and game.hud_reveal.chant_visible():
		return
	var tutorial_open: bool = game.tutorial_panel != null and is_instance_valid(game.tutorial_panel) and game.tutorial_panel.visible
	var calm: bool = not event_open and game.encounter == null and not tutorial_open
	match phase:
		"descent":
			if _chant_descent_checked:
				return
			var span: float = float(game.descent_to_z) - float(game.descent_from_z)
			if absf(span) < 0.01:
				return
			var frac: float = (float(game.descent_z) - float(game.descent_from_z)) / span
			if frac < 0.76:
				return
			_chant_descent_checked = true
			var remaining_s: float = absf(float(game.descent_to_z) - float(game.descent_z)) / AscentCycle.DESCENT_SPEED
			if remaining_s >= 1.8 and calm:
				_reveal_chant()
		"climb":
			if int(game.summit_count) >= 1:
				if _chant_dawn_window and calm and _chant_climb_time <= 12.0:
					_reveal_chant()
			elif calm and (_chant_idle_time >= 1.5 or bool(game.exhausted)):
				_reveal_chant()

func _reveal_chant() -> void:
	if chants_pending.is_empty():
		return
	var key: String = chants_pending.pop_front()
	var chant := Lore.info(key)
	if chant.is_empty():
		return
	if int(game.summit_count) >= 1:
		_chant_shown_this_cycle = true
	_chant_dawn_window = false
	if is_instance_valid(game.hud_reveal) and game.hud_reveal.has_method("show_chant"):
		game.hud_reveal.show_chant(Lore.banner_text(key), Lore.BANNER_SECONDS)
	_chronicle("Chant de Corinthe — %s" % chant.title)

# Registre (V15.61) : les cinq Fatalités et les quatre gardiens, chacun avec sa raison.
func grudge_registre_lines() -> Array[String]:
	var lines: Array[String] = []
	lines.append("LES DIEUX ET LEURS RANCUNES")
	for god in Fates.GODS.keys():
		var data: Dictionary = Fates.GODS[god]
		var rank := Fates.rank_of(game.fate_ranks, god)
		var state := "brisée, %s se détourne" % data.god if rank >= Fates.MAX_RANK else "rang %d/%d" % [rank, Fates.MAX_RANK]
		lines.append("   %s %s · %s (%s)" % [data.icon, data.god, data.name, state])
		lines.append("      %s" % Lore.grudge(god))
	lines.append("")
	lines.append("LES GARDIENS DU CHEMIN")
	for key in Guardians.ORDER:
		var spec: Dictionary = Guardians.SPECS[key]
		var beaten: bool = game.guardian_trials_claimed.has(key)
		lines.append("   %s (%s)" % [spec.name, "vaincu" if beaten else "attend à %s m" % _num(float(spec.gate))])
		lines.append("      %s" % Lore.guardian_line(key))
	return lines

func chant_registre_lines() -> Array[String]:
	var lines: Array[String] = []
	lines.append("CHANTS DE CORINTHE — %d/%d gravés" % [chants_done.size(), Lore.CHANTS.size()])
	if chants_done.is_empty():
		lines.append("   Aucun encore. Les Fidèles gravent ce qu'ils voient.")
	for key in chants_done:
		var chant := Lore.info(key)
		if chant.is_empty():
			continue
		lines.append("   %s" % chant.title)
		lines.append("      %s" % chant.text)
	return lines

# --- Interface ---------------------------------------------------------------

func _refresh_ui() -> void:
	var omen_text: String = omens.status_text()
	_panel.visible = omen_text != "" and str(game.ascent_phase) == "climb"
	_omen_label.text = omen_text
	var parts: Array[String] = []
	if str(game.ascent_phase) == "climb":
		if is_instance_valid(game.hazards) and game.hazards.edge_factor() > 0.15:
			parts.append("BORD DU RAVIN — Foi ×%.2f" % game.hazards.edge_faith_multiplier())
		# HUD allégé : le vœu ne s'affiche qu'au début de la remontée (il reste au
		# Registre), et le chronomètre de remontée n'est plus affiché en continu.
		if vow != "" and regain_active and regain_time < VOW_REMINDER_SECONDS:
			parts.append("Vœu : %s" % Vows.title(vow))
		if not regain_active and last_regain_timer > 0.0:
			parts.append(last_regain_text)
	_status_label.text = "   ·   ".join(parts)

func registre_lines() -> Array[String]:
	var lines: Array[String] = []
	lines.append("RITES DE L'ASCENSION")
	lines.append("   Exploits : %d/%d · toute la Foi ×%.2f" % [feats_done.size(), Feats.FEATS.size(), feats_multiplier()])
	var next := Feats.closest(feats_done, stats())
	if not next.is_empty():
		lines.append("   Prochain exploit : %s — %s" % [next.title, next.text])
	lines.append("   Dons des dieux reçus : %d · vœux tenus : %d" % [omens.caught, vows_kept])
	lines.append("   Vœu en cours : %s" % Vows.title(vow))
	if best_regain_pace > 0.0:
		lines.append("   Meilleure allure de remontée : %s m/s" % _num(best_regain_pace))
	lines.append("   Série ×10 la plus longue : %.0f s" % best_streak_hold)
	if is_instance_valid(game.cry) and game.cry.cries > 0:
		lines.append("   Cris de Révolte : %d · chutes parfaites : %d · meilleur cri : +%d Révolte" % [game.cry.cries, game.cry.perfect_falls, game.cry.best_bonus])
	lines.append("")
	lines.append_array(grudge_registre_lines())
	lines.append("")
	lines.append_array(chant_registre_lines())
	return lines

# --- Sauvegarde ----------------------------------------------------------------

func to_save() -> Dictionary:
	return {"vow": vow, "feats": feats_done.duplicate(), "omens_caught": omens.caught, "vows_kept": vows_kept,
		"best_streak_hold": best_streak_hold, "tireless_summits": tireless_summits, "regain_fast60": regain_fast60,
		"regain_fast20": regain_fast20, "best_regain_pace": best_regain_pace,
		"chants": chants_done.duplicate(), "chants_pending": chants_pending.duplicate()}

func load_from(data) -> void:
	if typeof(data) != TYPE_DICTIONARY:
		return
	vow = str(data.get("vow", ""))
	if not Vows.is_valid(vow):
		vow = ""
	feats_done.clear()
	for key in data.get("feats", []):
		if Feats.is_known(str(key)) and not feats_done.has(str(key)):
			feats_done.append(str(key))
	omens.caught = maxi(0, int(data.get("omens_caught", 0)))
	vows_kept = maxi(0, int(data.get("vows_kept", 0)))
	best_streak_hold = maxf(0.0, float(data.get("best_streak_hold", 0.0)))
	tireless_summits = maxi(0, int(data.get("tireless_summits", 0)))
	regain_fast60 = clampi(int(data.get("regain_fast60", 0)), 0, 1)
	regain_fast20 = clampi(int(data.get("regain_fast20", 0)), 0, 1)
	best_regain_pace = maxf(0.0, float(data.get("best_regain_pace", 0.0)))
	# Chants (V15.52) : clés optionnelles ; absentes ou d'un autre type = vides.
	chants_done = Lore.sanitize(data.get("chants", []))
	chants_pending.clear()
	for key in Lore.sanitize(data.get("chants_pending", [])):
		if chants_done.has(key):
			chants_pending.append(key)

# --- Outils ------------------------------------------------------------------

func _banner(text: String) -> void:
	if is_instance_valid(game.hud_reveal) and game.hud_reveal.has_method("show_banner"):
		game.hud_reveal.show_banner(text)

func _chronicle(line: String) -> void:
	game.chronicle_entries.append(line)
	while game.chronicle_entries.size() > 40:
		game.chronicle_entries.pop_front()

static func _clock(seconds: float) -> String:
	var s := int(seconds)
	return "%d:%02d" % [s / 60, s % 60]

static func _num(value: float) -> String:
	if value >= 10000.0:
		return "%.1f k" % (value / 1000.0)
	return "%.0f" % value

extends Node

# Interface qui se dévoile, chiffres qui se sentent, Registre et Chronique.
# Leçons des bons jeux incrémentaux (R3 côté HUD, R6, R7, R11, R12) :
# - les éléments du HUD apparaissent quand ils deviennent utiles ;
# - la Foi gagnée monte du rocher en petits chiffres, le compteur roule ;
# - une ligne « objectif » montre toujours la prochaine chose à atteindre ;
# - le Registre (touche I) détaille d'où vient chaque gain ;
# - la Chronique raconte la lassitude croissante des dieux.
#
# Ce script ne fait que lire l'état de main.gd et écrire dans le HUD et la
# Chronique. Rien n'est ajouté à la sauvegarde : tout ce qui est révélé se
# déduit de l'état sauvegardé (distance, monnaies, rangs).

const Progression = preload("res://scripts/progression.gd")
const Fates = preload("res://scripts/fates.gd")
const StaminaPose = preload("res://scripts/stamina_pose.gd")
const Guardians = preload("res://scripts/guardians.gd")
const AscentCycle = preload("res://scripts/ascent_cycle.gd")
const Forge = preload("res://scripts/forge.gd")

const FLOAT_INTERVAL := 0.3
const FLOAT_LIFETIME := 0.9 # DA : petits, en or, partis en moins d'une seconde
const FLOAT_MAX := 14
const RATE_WINDOW := 10.0
const CHRONICLE_IN_REGISTRE := 14

const GOD_LINES := [
	"Sur l'Olympe, on lève à peine les yeux.",
	"Les dieux parient encore sur ta chute. Ils ont perdu.",
	"Héra compte tes pas. Elle s'est trompée deux fois.",
	"Hermès ne porte plus de nouvelles de toi : ce sont toujours les mêmes.",
	"Un dieu a bâillé. Les autres ont fait semblant de ne pas l'entendre.",
	"Le rocher pèse autant qu'au premier jour. Toi, non.",
	"Hadès demande qu'on ne lui parle plus de toi.",
	"Ils ont tiré au sort qui te surveillerait. Personne n'a voulu gagner.",
	"La montagne s'use plus vite que ta volonté.",
	"Sur l'Olympe, ton nom ne fait plus rire personne.",
	"Zeus a oublié pourquoi il t'a condamné. Toi, tu t'en souviens.",
	"Les dieux regardent ailleurs. Tu continues.",
]

# Une ligne par zone de la montagne (mountain_zone.gd ZONES), lore V15.52.
const BIOME_LINES := [
	"Le Sentier des Exilés. Le chemin est le même qu'hier.",
	"Les Bois de l'Oubli. Ce qu'on pose ici, Hermès l'efface. Le rocher, non.",
	"Les Marches de Cendre. La pente respire avec le monde d'en bas.",
	"Le Seuil des Dieux. Le marbre est froid, et quelqu'un regarde.",
]

var game: Node

var _float_root: Control
var _objective_label: Label
var _banner_label: Label
var _banner_timer := 0.0
var _chant_label: Label
var _chant_timer := 0.0
var _registre_panel: PanelContainer
var _registre_text: Label
var _registre_button: Button
# Interface PC (tablet.gd) : quand elle est là, elle remplace la colonne PROGRESSION, le panneau
# des gardiens (repris dans le bandeau) et le bouton REGISTRE.
var tablet = null

var _displayed_faith := 0.0
var _last_faith := 0.0
var _float_accumulator := 0.0
var _float_timer := 0.0
var _floats: Array = []
var _rate_samples: Array = []
var _refresh_timer := 0.0
var _clock := 0.0

var _baseline_ready := false
var _last_zone := -1
# L'effet chiffré du biome ne s'affiche qu'à l'entrée de la zone (audit de surcharge).
const BIOME_EFFECT_SECONDS := 8.0
var _biome_effect_timer := BIOME_EFFECT_SECONDS
const TERRAIN_NOTICE_SECONDS := 4.0
var _terrain_timer := 0.0
var _last_slope_kind := ""

# La ligne d'état de poussée ne reste qu'à bout de forces, à l'entrée d'un raidillon
# et hors montée (chute, redescente : elle porte alors la consigne de phase).
func _push_status_shown() -> bool:
	if str(game.ascent_phase) != "climb":
		return true
	if bool(game.exhausted) or float(game.stamina) <= float(game._max_stamina()) * 0.15:
		return true
	return _terrain_timer > 0.0
var _max_zone := 0
var _last_milestones := 0
var _last_ranks := {}
var _last_obstination := 0
var _next_record := 1000.0

func setup(main_node: Node, ui_root: Control) -> void:
	game = main_node
	# Les chiffres flottants passent sous les panneaux (premier enfant de l'UI).
	_float_root = Control.new()
	_float_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_float_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(_float_root)
	ui_root.move_child(_float_root, 0)
	# Le panneau principal s'ajuste à ce qui est révélé.
	if is_instance_valid(game.ui_label):
		var stats_panel = game.ui_label.get_parent().get_parent()
		if stats_panel is Control:
			stats_panel.custom_minimum_size.y = 0.0

	_objective_label = Label.new()
	_objective_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_objective_label.position = Vector2(-400, 14)
	_objective_label.custom_minimum_size = Vector2(800, 0)
	_objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_objective_label.add_theme_font_size_override("font_size", 15)
	# V15.26 : bandeau sombre derrière l'objectif, illisible sur le ciel clair.
	var objective_style := StyleBoxFlat.new()
	objective_style.bg_color = Color(0.035, 0.045, 0.058, 0.62)
	objective_style.set_corner_radius_all(8)
	objective_style.content_margin_left = 14.0
	objective_style.content_margin_right = 14.0
	objective_style.content_margin_top = 5.0
	objective_style.content_margin_bottom = 5.0
	_objective_label.add_theme_stylebox_override("normal", objective_style)
	_objective_label.add_theme_constant_override("outline_size", 3)
	_objective_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.55))
	_objective_label.add_theme_color_override("font_color", Color("f2e2c4"))
	_objective_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_objective_label.add_theme_constant_override("shadow_offset_x", 1)
	_objective_label.add_theme_constant_override("shadow_offset_y", 1)
	_objective_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(_objective_label)

	_banner_label = Label.new()
	_banner_label.set_anchors_preset(Control.PRESET_CENTER)
	_banner_label.position = Vector2(-300, -150)
	_banner_label.custom_minimum_size = Vector2(600, 60)
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.add_theme_font_size_override("font_size", 34)
	_banner_label.add_theme_color_override("font_color", Color("ffd98a"))
	_banner_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_banner_label.add_theme_constant_override("shadow_offset_x", 2)
	_banner_label.add_theme_constant_override("shadow_offset_y", 2)
	_banner_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_label.visible = false
	_banner_label.z_index = 40
	ui_root.add_child(_banner_label)

	# Chants de Corinthe (lore.gd) : texte plus long que les bandeaux, donc son
	# propre cartouche, plus petit, avec retour à la ligne, au-dessus du centre.
	_chant_label = Label.new()
	_chant_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_chant_label.position = Vector2(-380, 96)
	_chant_label.size = Vector2(760, 0)
	_chant_label.custom_minimum_size = Vector2(760, 0)
	_chant_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chant_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_chant_label.add_theme_font_size_override("font_size", 21)
	_chant_label.add_theme_color_override("font_color", Color("f3e3c0"))
	_chant_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_chant_label.add_theme_constant_override("shadow_offset_x", 2)
	_chant_label.add_theme_constant_override("shadow_offset_y", 2)
	_chant_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chant_label.visible = false
	_chant_label.z_index = 39
	ui_root.add_child(_chant_label)

	_registre_button = Button.new()
	_registre_button.text = "REGISTRE"
	_registre_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_registre_button.position = Vector2(-342, 18)
	_registre_button.custom_minimum_size = Vector2(100, 38)
	_registre_button.pressed.connect(toggle_registre)
	ui_root.add_child(_registre_button)

	_registre_panel = PanelContainer.new()
	_registre_panel.visible = false
	_registre_panel.set_anchors_preset(Control.PRESET_CENTER)
	_registre_panel.position = Vector2(-310, -250)
	_registre_panel.custom_minimum_size = Vector2(620, 500)
	_registre_panel.z_index = 30
	ui_root.add_child(_registre_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_registre_panel.add_child(box)
	var heading := Label.new()
	heading.text = "REGISTRE DE LA RÉVOLTE"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 21)
	heading.add_theme_color_override("font_color", Color("f2d5a0"))
	box.add_child(heading)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(600, 400)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	_registre_text = Label.new()
	_registre_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_registre_text.custom_minimum_size = Vector2(580, 0)
	_registre_text.add_theme_font_size_override("font_size", 13)
	scroll.add_child(_registre_text)
	var close := Button.new()
	close.text = "FERMER · I"
	close.pressed.connect(toggle_registre)
	box.add_child(close)

func toggle_registre() -> void:
	if not is_instance_valid(_registre_panel):
		return
	_registre_panel.visible = not _registre_panel.visible
	if _registre_panel.visible:
		_registre_text.text = registre_text()

func _unhandled_input(event: InputEvent) -> void:
	if game == null or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var tutorial = game.get("tutorial_panel")
	if is_instance_valid(tutorial) and tutorial.visible:
		return
	if event.keycode == KEY_I and not game.game_paused:
		toggle_registre()
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_ESCAPE and is_instance_valid(_registre_panel) and _registre_panel.visible:
		_registre_panel.visible = false
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if game == null or game.game_paused:
		return
	var faith: float = game.effort
	if not _baseline_ready:
		_init_baseline()
	# Compteur qui roule : monte en douceur, descend d'un coup quand on dépense.
	if faith < _displayed_faith:
		_displayed_faith = faith
	else:
		_displayed_faith += (faith - _displayed_faith) * minf(1.0, delta * 7.0)
		if faith - _displayed_faith < 0.05:
			_displayed_faith = faith
	_clock += delta
	var gained := faith - _last_faith
	_last_faith = faith
	if gained > 0.0:
		_float_accumulator += gained
		_rate_samples.append([_clock, gained])
	_float_timer += delta
	if _float_timer >= FLOAT_INTERVAL:
		_float_timer = 0.0
		if _float_accumulator >= 0.05:
			_spawn_float(_float_accumulator)
		_float_accumulator = 0.0
	_update_floats(delta)
	_fade_stamina_bar(delta)
	if _biome_effect_timer > 0.0:
		_biome_effect_timer -= delta
	# Cartouche de terrain : quelques secondes à l'entrée d'un raidillon.
	var slope_kind := str(game.get("current_slope_kind"))
	if slope_kind != _last_slope_kind:
		if slope_kind == "raidillon" and str(game.ascent_phase) == "climb":
			_terrain_timer = TERRAIN_NOTICE_SECONDS
		_last_slope_kind = slope_kind
	if _terrain_timer > 0.0:
		_terrain_timer -= delta
	# V16.08 : un seul cartouche à la fois. Le bandeau des dieux (main._show_banner) a la priorité :
	# le nôtre attend, puis la file se vide dans l'ordre.
	var god_banner = game.get("guardian_banner_label")
	var god_busy: bool = god_banner is Label and is_instance_valid(god_banner) and god_banner.visible
	if god_busy:
		_banner_label.visible = false
	elif _banner_timer > 0.0:
		_banner_timer -= delta
		_banner_label.modulate.a = clampf(_banner_timer / 0.8, 0.0, 1.0)
		_banner_label.visible = _banner_timer > 0.0
	elif not _banner_queue.is_empty():
		_display_banner(str(_banner_queue.pop_front()))
	if _chant_timer > 0.0:
		_chant_timer -= delta
		_chant_label.modulate.a = clampf(_chant_timer / 1.2, 0.0, 1.0)
		_chant_label.visible = _chant_timer > 0.0
	_refresh_timer += delta
	if _refresh_timer >= 0.25:
		_refresh_timer = 0.0
		while not _rate_samples.is_empty() and _clock - float(_rate_samples[0][0]) > RATE_WINDOW:
			_rate_samples.pop_front()
		_check_story()
		_apply_reveal()
		_objective_label.text = objective_text()
		_objective_label.visible = _objective_label.text != ""
		if _registre_panel.visible:
			_registre_text.text = registre_text()

# Le corps parle : la barre d'endurance s'efface tant que Sisyphe est frais
# (c'est son corps qui montre la fatigue) et revient dès qu'il faiblit.
func _fade_stamina_bar(delta: float) -> void:
	var bar = game.get("stamina_bar")
	if bar == null or not is_instance_valid(bar):
		return
	var target := StaminaPose.bar_alpha(float(game.stamina), float(game._max_stamina()), bool(game.exhausted))
	var speed := 6.0 if target > bar.modulate.a else 1.5
	bar.modulate.a = move_toward(bar.modulate.a, target, delta * speed)

func _init_baseline() -> void:
	_baseline_ready = true
	_displayed_faith = game.effort
	_last_faith = game.effort
	_last_zone = game.last_zone
	_max_zone = maxi(0, int(game.last_zone))
	_last_milestones = game.milestone_claimed.size()
	_last_obstination = Progression.level_of(game.upgrade_levels, "obstination")
	_next_record = (floor(game.distance_m / 1000.0) + 1.0) * 1000.0

# --- R3 : le HUD se dévoile -------------------------------------------------

func is_revealed(element: String) -> bool:
	var distance: float = game.distance_m
	var veteran: bool = game.get("ascension_count") != null and int(game.get("ascension_count")) > 0
	match element:
		"faith": return veteran or distance >= 0.5 or game.effort > 0.0
		"knowledge": return veteran or game.knowledge >= 5.0 or Progression.level_of(game.upgrade_levels, "scribe") > 0
		"fragments": return veteran or game.stone_fragments > 0 or distance >= 60.0
		"revolt": return veteran or game.distance_m >= 100.0 or _available_revolt() > 0
		"momentum": return veteran or distance >= 3.0 or game.push_momentum > 0.0
		"heroic": return veteran or distance >= 25.0
		"biome": return veteran or distance >= 40.0
		"milestones": return veteran or distance >= 15.0
		"progression": return veteran or game.effort >= 10.0 or _any_rank()
		"exchange": return veteran or distance >= 2500.0
		# La Chronique est désormais une section du Registre (I) : plus de bouton à part.
		"chronicle": return false
		"registre": return veteran or int(game.summit_count) >= REGISTRE_SUMMIT
		# V16.19 — Apparition progressive de l'interface PC (audit des 30 premières minutes) :
		# le débutant ne voit que ce qui sert. Une partie avancée voit tout, comme avant.
		"bar_summit": return veteran or int(game.summit_count) >= 1
		"bar_next": return veteran or _guardian_near()
		"tab_forge": return veteran or int(game.summit_count) >= Forge.FORGE_SUMMIT or _any_tool()
		"tab_fates": return veteran or _available_revolt() > 0 or int(game.revolt) > 0 or _any_fate()
		"tab_fideles": return veteran or Progression.level_of(game.upgrade_levels, "temoins") > 0 or _any_construction_shown()
		"purchase_bulk": return veteran or int(game.summit_count) >= BULK_SUMMIT
	return true

# Registre au 2e sommet, achats ×10/×100/Max au 3e, prochain gardien deux sommets avant sa porte.
const REGISTRE_SUMMIT := 2
const BULK_SUMMIT := 3
const GUARDIAN_NOTICE_SUMMITS := 2

func _guardian_near() -> bool:
	var gate_info: Dictionary = Guardians.next_gate(game.guardian_trials_claimed)
	if gate_info.is_empty():
		return false
	return int(game.summit_count) >= AscentCycle.summits_below(float(gate_info.gate)) - GUARDIAN_NOTICE_SUMMITS

func _any_tool() -> bool:
	for slot in game.tools.keys():
		if int(game.tools[slot]) > 0:
			return true
	return false

func _any_fate() -> bool:
	for god in game.fate_ranks.keys():
		if int(game.fate_ranks[god]) > 0:
			return true
	return false

func _any_construction_shown() -> bool:
	var refs = game.get("construction_button_refs")
	if typeof(refs) != TYPE_DICTIONARY:
		return false
	for key in refs.keys():
		var button = refs[key]
		if is_instance_valid(button) and _useful_seen.has(str(button.get_instance_id())):
			return true
	return false

func _any_rank() -> bool:
	for key in game.upgrade_levels.keys():
		if int(game.upgrade_levels[key]) > 0:
			return true
	return false

func _set_visible(node, value: bool) -> void:
	if is_instance_valid(node) and node.visible != value:
		node.visible = value

func _apply_reveal() -> void:
	# HUD allégé : l'élan se lit sur Sisyphe et au Registre, plus de jauge.
	_set_visible(game.momentum_label, false)
	_set_visible(game.momentum_bar, false)
	_set_visible(game.get("push_status_label"), _push_status_shown())
	# V15.36 : la poussée héroïque se déclenche par la série ×10, plus de bouton.
	_set_visible(game.heroic_burst_button, false)
	var fragments := is_revealed("fragments")
	_set_visible(game.fragment_bar, fragments)
	if is_instance_valid(game.fragment_bar) and game.fragment_bar.get_index() > 0:
		_set_visible(game.fragment_bar.get_parent().get_child(game.fragment_bar.get_index() - 1), fragments)
	var biome := is_revealed("biome")
	# Biome : un cartouche (nom + effet) à l'entrée de la zone, puis rien.
	_set_visible(game.biome_label, biome and _biome_effect_timer > 0.0)
	_set_visible(game.biome_effect_label, biome and _biome_effect_timer > 0.0)
	_set_visible(game.biome_bar, false)
	if is_instance_valid(game.milestone_label):
		_set_visible(game.milestone_label.get_parent().get_parent(), is_revealed("milestones"))
		# Alléger l'écran (audit de surcharge) : les Serments ne s'affichent plus.
		# Leurs récompenses de distance tombent toujours, en silence ; le panneau ne
		# garde que l'état des gardiens.
		_set_visible(game.milestone_label, false)
		_set_visible(game.get("milestone_bar"), false)
	if tablet != null and is_instance_valid(tablet):
		tablet.apply_reveal()
		if is_instance_valid(game.milestone_label):
			_set_visible(game.milestone_label.get_parent().get_parent(), false)
	else:
		if is_instance_valid(game.upgrade_panel):
			_set_visible(game.upgrade_panel.get_parent().get_parent(), is_revealed("progression") and not bool(game.get("progression_collapsed")))
		if is_instance_valid(game.get("progression_tab")):
			_set_visible(game.progression_tab, is_revealed("progression"))
	if is_instance_valid(game.conversion_status_label):
		var exchange := is_revealed("exchange")
		var index: int = game.conversion_status_label.get_index()
		if index > 0:
			_set_visible(game.upgrade_panel.get_child(index - 1), exchange)
		_set_visible(game.conversion_status_label, exchange)
		# V15.35 : le savoir est fondu dans la Foi, ses échanges disparaissent.
		_set_visible(game.conversion_effort_button, false)
		_set_visible(game.conversion_knowledge_button, false)
		_set_visible(game.conversion_fragments_button, exchange)
	_set_visible(game.chronicle_button, is_revealed("chronicle"))
	_set_visible(_registre_button, is_revealed("registre") and tablet == null)
	_reveal_when_useful(game.get("forge_button_refs"))
	_reveal_when_useful(game.get("construction_button_refs"))

# V15.78 — la Forge et les constructions restent cachées tant qu'elles ne servent à rien :
# un bouton paraît dès qu'il devient utilisable une première fois (achat possible) et ne
# disparaît plus ; un titre de section paraît avec son premier bouton.
var _useful_seen := {}

func _reveal_when_useful(refs) -> void:
	if typeof(refs) != TYPE_DICTIONARY:
		return
	var containers := {}
	for ref_key in refs.keys():
		var button = refs[ref_key]
		if not is_instance_valid(button):
			continue
		var id := str(button.get_instance_id())
		if not _useful_seen.has(id) and (not button.disabled or _owned(str(ref_key))):
			_useful_seen[id] = true
		var seen: bool = _useful_seen.has(id)
		_set_visible(button, seen)
		# Colonne d'outil (Forge) ou rangée : visible si l'un de ses boutons l'est.
		var holder = button.get_parent()
		if holder is VBoxContainer and holder.get_parent() is HBoxContainer:
			containers[holder] = bool(containers.get(holder, false)) or seen
			holder = holder.get_parent()
		if holder is HBoxContainer:
			containers[holder] = bool(containers.get(holder, false)) or seen
	for holder in containers.keys():
		_set_visible(holder, containers[holder])
		# Le titre de section précède sa rangée.
		if holder is HBoxContainer and holder.get_index() > 0:
			var heading = holder.get_parent().get_child(holder.get_index() - 1)
			if heading is Label:
				_set_visible(heading, containers[holder])

# Ce que le joueur possède déjà reste visible (outil forgé, cale posée, autel bâti).
func _owned(ref_key: String) -> bool:
	if ref_key.contains(":"):
		return int(game.tools.get(ref_key.get_slice(":", 0), 0)) > 0
	var state: Dictionary = game.construction_state
	match ref_key:
		"cale", "quick_cale": return not state.get("cales", []).is_empty()
		"marches": return not state.get("marches", []).is_empty()
		"altar", "quick_altar": return bool(state.get("altar", false))
		"reserve": return bool(state.get("reserve", false))
	return false

# Texte du panneau principal (remplace l'ancien bloc fixe de main.gd).
func stats_text() -> String:
	# HUD de montée en 3 lignes : position, Foi, but (ligne OBJECTIF). Vitesse, élan,
	# terrain et biome sont au Registre (I) ; éclats et Révolte s'affichent hors montée.
	var climbing := str(game.ascent_phase) == "climb"
	var lines: Array[String] = [("Position : %.0f m · record %.0f m" % [game.rock_position_m(), game.distance_m] if int(game.summit_count) > 0 or not climbing else "Distance : %.1f m" % game.distance_m)]
	if is_revealed("faith"):
		var shown: float = _displayed_faith if _baseline_ready else float(game.effort)
		var faith_text := Progression.format_amount(shown) if shown >= 10000.0 else "%.1f" % shown
		# V15.72 : le revenu réel (mesuré sur 10 s) est mis en avant.
		var rate := maxf(measured_faith_rate(), _passive_faith())
		var rate_text := Progression.format_amount(rate) if rate >= 10000.0 else "%.1f" % rate
		lines.append("FOI : %s   +%s/s" % [faith_text, rate_text])
	var heroic = game.get("heroic")
	if heroic != null and heroic.hud_text() != "":
		lines.append(heroic.hud_text())
	if is_revealed("knowledge") and float(game.knowledge) > 0.01:
		lines.append("Savoir : %.1f (+%.2f/s)" % [game.knowledge, game.passive_knowledge])
	if is_revealed("fragments") and not climbing:
		lines.append("Éclats : %d" % game.stone_fragments)
	if game.has_method("_available_revolt") and is_revealed("revolt") and not climbing:
		lines.append("Révolte : %d (sommet : +%d)" % [_available_revolt(), _summit_revolt()])
	var offline: String = game.offline_summary
	if offline != "":
		lines.append(offline)
	return "\n".join(lines)

# --- R11 : toujours un objectif ---------------------------------------------

# V15.78 — un seul « prochain but », stable : il ne change de cible qu'une fois atteint.
# Les buts alternent : un achat de l'arbre, puis le prochain sommet, puis un achat…
# Pendant la chute et la redescente, une consigne de phase s'affiche à la place, sans
# changer le but en cours.
var _goal := {}
var _goal_turn := "buy"
var goal_changes := 0

func objective_text() -> String:
	var distance: float = game.distance_m
	if distance < 3.0:
		return "Pousse le rocher : tiens Z (ou ↑). Q/D pour diriger, S pour retenir."
	var phase = game.get("ascent_phase")
	if phase != null and str(phase) == "chantier":
		return "OBJECTIF · Ouvre le col : ZQSD pour marcher, clic ou E pour frapper, porte les pierres au chantier"
	if phase != null and str(phase) == "fall":
		return "OBJECTIF · Le rocher tombe — ESPACE à un rebond si tu veux : bonus de Révolte"
	if phase != null and str(phase) != "climb":
		var steles = game.get("steles")
		if steles != null and is_instance_valid(steles) and bool(steles.active) and str(steles.chosen) == "":
			return "OBJECTIF · Redescends : traverse une stèle (Q/D) pour un vœu, le centre pour aucun"
		return "OBJECTIF · Redescends chercher le rocher"
	_update_goal()
	return "OBJECTIF · " + _goal_text()

func _update_goal() -> void:
	if not _goal.is_empty() and not _goal_reached():
		return
	if not _goal.is_empty():
		_goal_turn = "summit" if str(_goal.kind) == "buy" else "buy"
	var key := _next_purchase_key()
	if _goal_turn == "buy" and key != "":
		_goal = {"kind": "buy", "key": key, "level": Progression.level_of(game.upgrade_levels, key)}
	else:
		_goal = {"kind": "summit", "count": int(game.summit_count)}
	goal_changes += 1

func _goal_reached() -> bool:
	match str(_goal.kind):
		"buy":
			var key := str(_goal.key)
			return Progression.level_of(game.upgrade_levels, key) > int(_goal.level) or Progression.is_maxed(game.upgrade_levels, key)
		"summit":
			return int(game.summit_count) > int(_goal.count)
	return true

func _goal_text() -> String:
	if str(_goal.kind) == "buy":
		var key := str(_goal.key)
		var node_name := str(Progression.NODES[key].name)
		var missing := Progression.cost(key, Progression.level_of(game.upgrade_levels, key)) - float(game.effort)
		if missing <= 0.0:
			return "%s : achetable maintenant (K)" % node_name
		return "%s : encore %s Foi" % [node_name, Progression.format_amount(missing)]
	if game.has_method("current_summit_m") and game.has_method("climb_position_m"):
		return "Atteindre le sommet : encore %.0f m" % maxf(0.0, float(game.current_summit_m()) - float(game.climb_position_m()))
	return "Atteindre le sommet"

func _next_purchase_key() -> String:
	var levels: Dictionary = game.upgrade_levels
	var best_key := ""
	var best_cost := INF
	for key in Progression.NODES.keys():
		if Progression.is_maxed(levels, key) or Progression.is_hidden(levels, key):
			continue
		if Progression.lock_reason(levels, key) != "":
			continue
		if str(Progression.NODES[key].currency) != "foi":
			continue
		var price := Progression.cost(key, Progression.level_of(levels, key))
		if price < best_cost:
			best_cost = price
			best_key = key
	return best_key

# --- R12 : chiffres qui se sentent --------------------------------------------

func _spawn_float(amount: float) -> void:
	var camera = game.get("follow_camera")
	var boulder = game.get("boulder")
	if not is_instance_valid(camera) or not is_instance_valid(boulder):
		return
	if camera.is_position_behind(boulder.global_position):
		return
	var screen_pos: Vector2 = camera.unproject_position(boulder.global_position + Vector3(0.0, 1.3, 0.0))
	if _floats.size() >= FLOAT_MAX:
		var oldest: Dictionary = _floats.pop_front()
		if is_instance_valid(oldest.label):
			oldest.label.queue_free()
	var label := Label.new()
	label.text = "+%s Foi" % (Progression.format_amount(amount) if amount >= 10.0 else "%.1f" % amount)
	label.add_theme_font_size_override("font_size", 15 if amount < 10.0 else 18)
	label.add_theme_color_override("font_color", Color("f2c14e"))
	label.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.05, 0.85))
	label.add_theme_constant_override("outline_size", 3)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.position = screen_pos + Vector2(randf_range(-40.0, 30.0), randf_range(-10.0, 10.0))
	_float_root.add_child(label)
	_floats.append({"label": label, "age": 0.0})

func _update_floats(delta: float) -> void:
	for i in range(_floats.size() - 1, -1, -1):
		var entry: Dictionary = _floats[i]
		var label: Label = entry.label
		if not is_instance_valid(label):
			_floats.remove_at(i)
			continue
		entry.age = float(entry.age) + delta
		label.position.y -= 56.0 * delta
		label.modulate.a = clampf(1.0 - float(entry.age) / FLOAT_LIFETIME, 0.0, 1.0)
		if float(entry.age) >= FLOAT_LIFETIME:
			label.queue_free()
			_floats.remove_at(i)

# Un Chant de Corinthe : titre et texte, affichés plus longtemps qu'un bandeau.
func show_chant(text: String, duration: float = 7.0) -> void:
	if not is_instance_valid(_chant_label):
		return
	_chant_label.text = text
	_chant_label.visible = true
	_chant_label.modulate.a = 1.0
	_chant_timer = duration

func chant_visible() -> bool:
	return is_instance_valid(_chant_label) and _chant_label.visible

var _banner_queue: Array[String] = []

func show_banner(text: String) -> void:
	var god_banner = game.get("guardian_banner_label") if game != null else null
	var god_busy: bool = god_banner is Label and is_instance_valid(god_banner) and god_banner.visible
	if _banner_timer > 0.0 or god_busy:
		if not _banner_queue.has(text) and _banner_label.text != text and _banner_queue.size() < 4:
			_banner_queue.append(text)
		return
	_display_banner(text)

func _display_banner(text: String) -> void:
	_banner_label.text = text
	_banner_label.visible = true
	_banner_label.modulate.a = 1.0
	_banner_timer = 2.4

# --- R7 : la Chronique raconte ------------------------------------------------

func _chronicle(line: String) -> void:
	game.chronicle_entries.append("%.0f m — %s" % [game.distance_m, line])
	while game.chronicle_entries.size() > 40:
		game.chronicle_entries.pop_front()
	if is_instance_valid(game.chronicle_panel) and game.chronicle_panel.visible:
		game._refresh_chronicle()

func god_line(index: int) -> String:
	return GOD_LINES[clampi(index, 0, GOD_LINES.size() - 1)]

func _check_story() -> void:
	var zone_index: int = game.last_zone
	if zone_index != _last_zone:
		_biome_effect_timer = BIOME_EFFECT_SECONDS
		if zone_index > _last_zone and zone_index > 0 and zone_index > _max_zone:
			_max_zone = zone_index
			var biome_line: String = BIOME_LINES[zone_index] if zone_index < BIOME_LINES.size() else "Plus haut que les cartes des dieux. Le rocher ne le sait pas."
			_chronicle(biome_line)
		_last_zone = zone_index
	var claimed: int = game.milestone_claimed.size()
	if claimed > _last_milestones:
		var milestone_name := ""
		for milestone in game.MILESTONES:
			if game.milestone_claimed.has(int(milestone.distance)):
				milestone_name = str(milestone.name)
		_chronicle("Serment tenu : %s. %s" % [milestone_name, god_line(claimed - 1)])
	_last_milestones = claimed
	var rank := Progression.level_of(game.upgrade_levels, "obstination")
	if rank > _last_obstination:
		for palier in Progression.OBSTINATION_MILESTONES:
			if _last_obstination < palier and rank >= palier:
				show_banner("OBSTINATION %d — LA FOI DOUBLE" % palier)
				_chronicle("Obstination rang %d : ta Foi double. Les dieux n'avaient pas prévu ça." % palier)
				if game.has_method("_play_sfx") and game.get("event_sfx") != null:
					game._play_sfx(game.event_sfx)
	_last_obstination = rank
	for key in Progression.RANK_MILESTONES.keys():
		var r := Progression.level_of(game.upgrade_levels, key)
		var before := int(_last_ranks.get(key, r))
		for palier in Progression.RANK_MILESTONES[key]:
			if before < int(palier) and r >= int(palier):
				show_banner("%s %d — DOUBLÉE" % [str(Progression.NODES[key].name).to_upper(), int(palier)])
		_last_ranks[key] = r
	if game.distance_m >= _next_record:
		_chronicle("%d mètres. Personne n'était jamais monté si haut en portant autant." % int(floor(game.distance_m / 1000.0) * 1000.0))
		_next_record = (floor(game.distance_m / 1000.0) + 1.0) * 1000.0

# --- R6 : le Registre ---------------------------------------------------------

# Les fonctions de main.gd sont préférées quand elles existent (outils, amulette).
func _passive_faith() -> float:
	if game.has_method("_passive_faith"):
		return float(game._passive_faith())
	return Progression.passive_faith_per_second(game.upgrade_levels, game.distance_m)

func _faith_per_meter(pushing: bool) -> float:
	if game.has_method("_faith_per_meter"):
		return float(game._faith_per_meter(game.push_momentum, pushing))
	return Progression.faith_per_meter_multiplier(game.upgrade_levels, game.push_momentum, pushing)

func _available_revolt() -> int:
	return int(game._available_revolt()) if game.has_method("_available_revolt") else 0

func _summit_revolt() -> int:
	if not game.has_method("current_summit_m"):
		return 0
	return Fates.revolt_for_height(game.current_summit_m())

func _rollback() -> float:
	if game.has_method("_rollback_multiplier"):
		return float(game._rollback_multiplier())
	return Progression.rollback_multiplier(game.upgrade_levels)

func measured_faith_rate() -> float:
	var total := 0.0
	for sample in _rate_samples:
		total += float(sample[1])
	return total / clampf(_clock, 1.0, RATE_WINDOW)

func registre_text() -> String:
	var levels: Dictionary = game.upgrade_levels
	var obst := Progression.obstination_multiplier(levels)
	var ferveur_rank := Progression.level_of(levels, "ferveur")
	var ferveur := 1.0 + 0.25 * ferveur_rank
	var high_momentum: bool = game.push_momentum >= 60.0
	var per_meter_push := _faith_per_meter(true)
	var per_meter_idle := _faith_per_meter(false)
	var prayer := 0.15 * Progression.level_of(levels, "priere") * obst
	var witnesses: float = 0.4 * Progression.level_of(levels, "temoins") * (1.0 + game.distance_m / 2000.0) * obst
	var passive := _passive_faith()
	var amulet := per_meter_push / maxf(0.0001, Progression.faith_per_meter_multiplier(levels, game.push_momentum, true))
	var measured := measured_faith_rate()
	var active_force_mult: float = game._active_force_multiplier()
	var passive_force_mult: float = game._passive_force_multiplier()
	var tree_passive_mult := Progression.passive_force_multiplier(levels)
	var lines: Array[String] = []
	lines.append("FOI PAR MÈTRE GAGNÉ")
	lines.append("   Base : 1")
	var next_palier := Progression.next_obstination_milestone(levels)
	lines.append("   × %.2f  Obstination (rang %d%s)" % [obst, Progression.level_of(levels, "obstination"), ", ×2 au rang %d" % next_palier if next_palier > 0 else ""])
	lines.append("   × 1.50  quand tu pousses toi-même")
	if ferveur_rank > 0:
		lines.append("   × %.2f  Ferveur, élan ≥ 60 %% (%s)" % [ferveur, "actif" if high_momentum else "inactif"])
	if amulet > 1.001:
		lines.append("   × %.2f  amulette" % amulet)
	lines.append("   = %.2f Foi/m en poussant, %.2f Foi/m quand le rocher monte seul" % [per_meter_push, per_meter_idle])
	lines.append("")
	lines.append("FOI SANS POUSSER")
	lines.append("   Prière muette : %.2f/s" % prayer)
	lines.append("   Fidèles : %.2f/s (plus en altitude)" % witnesses)
	lines.append("   Total : %.2f/s%s" % [passive, " (amulette comprise)" if amulet > 1.001 else ""])
	lines.append("")
	lines.append("FOI MESURÉE (10 dernières secondes)")
	lines.append("   Totale : %.2f/s · dont effort et ascension : %.2f/s" % [measured, maxf(0.0, measured - passive)])
	lines.append("")
	lines.append("FORCE")
	lines.append("   Poussée : %.2f × %.2f (multiplicateurs) × élan +%.0f %%" % [game.push_power, active_force_mult, game.push_momentum * 0.35])
	lines.append("   Automatique : %.2f × %.2f (dont Atelier des Fidèles ×%.2f)" % [game.passive_power, passive_force_mult, tree_passive_mult])
	lines.append("   Recul subi : %.0f %% (Appui ferme et outils)" % (_rollback() * 100.0))
	lines.append("")
	lines.append("ENDURANCE")
	lines.append("   Maximum : %.0f · récupération : %.1f/s" % [game._max_stamina(), game.stamina_recovery * game._recovery_multiplier()])
	lines.append("   Poussée héroïque : durée ×%.2f · recharge ×%.2f" % [Progression.heroic_duration_multiplier(levels), Progression.heroic_cooldown_multiplier(levels)])
	lines.append("")
	if game.has_method("_available_revolt"):
		lines.append("RÉVOLTE")
		lines.append("   Disponible : %d · le prochain sommet rapporte +%d" % [_available_revolt(), _summit_revolt()])
		lines.append("   Formule : racine carrée de la hauteur du sommet / 25 (doubler demande ×4 de hauteur)")
		lines.append("")
	lines.append("ASCENSION")
	lines.append("   Altitude : %.0f m" % game.distance_m)
	# Accès complet aux chiffres retirés de l'écran (HUD de montée en 3 lignes).
	lines.append("   Vitesse : %.2f m/s · élan : %.0f %%" % [float(game.physical_speed), float(game.push_momentum)])
	lines.append("   Éclats : %d · Révolte disponible : %d" % [int(game.stone_fragments), _available_revolt() if game.has_method("_available_revolt") else 0])
	if is_instance_valid(game.get("biome_label")):
		lines.append("   %s" % str(game.biome_label.text))
	if is_instance_valid(game.get("biome_effect_label")) and str(game.biome_effect_label.text) != "":
		lines.append("   %s" % str(game.biome_effect_label.text))
	if is_instance_valid(game.get("push_status_label")):
		lines.append("   " + str(game.push_status_label.text).replace("\n", " · "))
	var ranks := 0
	for key in levels.keys():
		ranks += int(levels[key])
	lines.append("   Rangs acquis dans l'arbre : %d" % ranks)
	var rites = game.get("rites")
	if rites != null and is_instance_valid(rites) and rites.has_method("registre_lines"):
		lines.append("")
		lines.append_array(rites.registre_lines())
	# La Chronique (exploits, gardiens, sommets, redescentes) : les plus récentes d'abord.
	var entries: Array = game.chronicle_entries
	if not entries.is_empty():
		lines.append("")
		lines.append("CHRONIQUE")
		for i in range(entries.size() - 1, maxi(-1, entries.size() - 1 - CHRONICLE_IN_REGISTRE), -1):
			lines.append("   " + str(entries[i]))
	return "\n".join(lines)

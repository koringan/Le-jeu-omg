extends RefCounted
# V15.87-88 — Construction de l'interface (l'arbre de compétences, puis le HUD et les panneaux), sortie de main.gd sans rien changer.
# Les fonctions gardent leurs noms ; main.gd garde de petites fonctions relais (mêmes noms) qui appellent celles-ci.
# `game` est le nœud principal (main.gd).

const Fates = preload("res://scripts/fates.gd")
const Forge = preload("res://scripts/forge.gd")
const Progression = preload("res://scripts/progression.gd")
const AbsencePanel = preload("res://scripts/absence_panel.gd")
const AscentRites = preload("res://scripts/ascent_rites.gd")
const DivineLight = preload("res://scripts/divine_light.gd")
const HelladeUI = preload("res://scripts/hellade_ui.gd")
const HudReveal = preload("res://scripts/hud_reveal.gd")
const PathHazards = preload("res://scripts/path_hazards.gd")
const RevoltCry = preload("res://scripts/revolt_cry.gd")
const VowSteles = preload("res://scripts/vow_steles.gd")
const Tablet = preload("res://scripts/tablet.gd")
const PassSite = preload("res://scripts/pass_site.gd")
const ToolGestures = preload("res://scripts/tool_gestures.gd")
const ToolBar = preload("res://scripts/tool_bar.gd")
const RunSummary = preload("res://scripts/run_summary.gd")

var game

func _init(main_node) -> void:
	game = main_node

func _build_skill_tree(layer: Control) -> void:
	game.skill_tree_panel = PanelContainer.new()
	game.skill_tree_panel.visible = false
	game.skill_tree_panel.set_anchors_preset(Control.PRESET_CENTER)
	game.skill_tree_panel.position = Vector2(-560, -365)
	game.skill_tree_panel.custom_minimum_size = Vector2(1120, 730)
	game.skill_tree_panel.z_index = 25
	layer.add_child(game.skill_tree_panel)
	var scroll = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	game.skill_tree_panel.add_child(scroll)
	var root = VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(root)
	var title = Label.new()
	title.text = "ARBRE DE LA RÉVOLTE — chaque rang est arraché aux dieux"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 21)
	root.add_child(title)
	var subtitle = Label.new()
	subtitle.text = "Les dieux ont décrété que le rocher retomberait toujours. Chaque mètre gagné contre eux nourrit ta Foi : dépense-la pour pousser plus fort, plus loin, plus longtemps."
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", 12)
	root.add_child(subtitle)
	var trunk_row = HBoxContainer.new()
	trunk_row.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(trunk_row)
	trunk_row.set_meta("tablet_page", "arbre")
	var trunk_button = _make_tree_node_button("obstination")
	trunk_button.custom_minimum_size = Vector2(420, 120)
	trunk_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	trunk_row.add_child(trunk_button)
	var defi_button = _make_tree_node_button("defi")
	defi_button.custom_minimum_size = Vector2(300, 120)
	defi_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	trunk_row.add_child(defi_button)
	var trunk_link = Label.new()
	trunk_link.text = "╱            │            ╲"
	trunk_link.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	trunk_link.add_theme_color_override("font_color", Color("b0814f"))
	root.add_child(trunk_link)
	var branches = HBoxContainer.new()
	branches.size_flags_vertical = Control.SIZE_EXPAND_FILL
	branches.add_theme_constant_override("separation", 12)
	root.add_child(branches)
	for branch in Progression.BRANCHES:
		if str(branch.key) == "trunk":
			continue
		_add_revolt_branch(branches, branch)
	var forge_heading = Label.new()
	forge_heading.text = "LA FORGE — des outils pour défier la pente · éclats + Foi"
	forge_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	forge_heading.add_theme_font_size_override("font_size", 16)
	forge_heading.add_theme_color_override("font_color", Color("e8a25c"))
	root.add_child(forge_heading)
	forge_heading.set_meta("tablet_page", "forge")
	var forge_row = HBoxContainer.new()
	forge_row.add_theme_constant_override("separation", 8)
	root.add_child(forge_row)
	for slot in Forge.SLOTS.keys():
		# Un outil, deux variantes : chaque bouton forge le palier suivant dans sa variante.
		var slot_column = VBoxContainer.new()
		slot_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot_column.add_theme_constant_override("separation", 3)
		forge_row.add_child(slot_column)
		for variant in ["a", "b"]:
			var forge_button = Button.new()
			forge_button.custom_minimum_size = Vector2(0, 74)
			forge_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			forge_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			forge_button.add_theme_font_size_override("font_size", 10)
			forge_button.pressed.connect(game._forge_tool.bind(str(slot), variant))
			slot_column.add_child(forge_button)
			game.forge_button_refs["%s:%s" % [slot, variant]] = forge_button
	var mountain_heading = Label.new()
	mountain_heading.text = "LA MONTAGNE AMÉNAGÉE — ce que tu bâtis résiste aux chutes"
	mountain_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mountain_heading.add_theme_font_size_override("font_size", 16)
	mountain_heading.add_theme_color_override("font_color", Color("e8a25c"))
	root.add_child(mountain_heading)
	mountain_heading.set_meta("tablet_page", "fideles")
	var mountain_row = HBoxContainer.new()
	mountain_row.add_theme_constant_override("separation", 8)
	root.add_child(mountain_row)
	for construction_key in ["cale", "marches", "altar", "reserve"]:
		var construction_button = Button.new()
		construction_button.custom_minimum_size = Vector2(0, 76)
		construction_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		construction_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		construction_button.add_theme_font_size_override("font_size", 11)
		construction_button.pressed.connect(game._construction_action.bind(construction_key))
		mountain_row.add_child(construction_button)
		game.construction_button_refs[construction_key] = construction_button
	var amulet_heading = Label.new()
	amulet_heading.text = "AMULETTE — une seule portée à la fois"
	amulet_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	amulet_heading.add_theme_color_override("font_color", Color("e0c18f"))
	root.add_child(amulet_heading)
	amulet_heading.set_meta("tablet_page", "forge")
	var amulet_row = HBoxContainer.new()
	amulet_row.add_theme_constant_override("separation", 8)
	root.add_child(amulet_row)
	for amulet_key in Forge.AMULETS.keys():
		var amulet_button = Button.new()
		amulet_button.custom_minimum_size = Vector2(0, 66)
		amulet_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		amulet_button.add_theme_font_size_override("font_size", 11)
		amulet_button.pressed.connect(game._choose_amulet.bind(str(amulet_key)))
		amulet_row.add_child(amulet_button)
		game.amulet_button_refs[str(amulet_key)] = amulet_button
	var fates_heading = Label.new()
	fates_heading.text = "LES FATALITÉS — ce que les dieux ont décrété · brise-les avec la Révolte"
	fates_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fates_heading.add_theme_font_size_override("font_size", 16)
	fates_heading.add_theme_color_override("font_color", Color("e07a5c"))
	root.add_child(fates_heading)
	fates_heading.set_meta("tablet_page", "fates")
	var fates_row = HBoxContainer.new()
	fates_row.add_theme_constant_override("separation", 8)
	root.add_child(fates_row)
	for god in Fates.GODS.keys():
		var fate_button = Button.new()
		fate_button.custom_minimum_size = Vector2(0, 150)
		fate_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fate_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fate_button.add_theme_font_size_override("font_size", 11)
		fate_button.add_theme_stylebox_override("normal", game._ui_button_style(Color(0.22, 0.07, 0.05, 0.95), Color("a3442f")))
		fate_button.pressed.connect(game._break_fate.bind(str(god)))
		fates_row.add_child(fate_button)
		game.fate_button_refs[str(god)] = fate_button
	game.fates_status_label = Label.new()
	game.fates_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game.fates_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	game.fates_status_label.add_theme_color_override("font_color", Color("f0b49a"))
	root.add_child(game.fates_status_label)
	# Anciens systèmes (panthéon, spécialisations, pactes, reliques, doctrines) :
	# leurs effets déjà acquis restent actifs, mais ils ne sont plus proposés.
	var legacy_box = VBoxContainer.new()
	legacy_box.visible = false
	root.add_child(legacy_box)
	var pantheon_row = HBoxContainer.new()
	pantheon_row.add_theme_constant_override("separation", 12)
	legacy_box.add_child(pantheon_row)
	_add_skill_branch(pantheon_row, "PANTHÉON — ce que les dieux concèdent encore", "Faveur divine. Ces dons deviendront des Fatalités à briser.", [
		{"key":"divine_zeus", "name":"Foudre de Zeus", "icon":"ϟ", "detail":"+0,45 force active / niveau"},
		{"key":"divine_athena", "name":"Sagesse d’Athéna", "icon":"✦", "detail":"+0,05 savoir / seconde"},
		{"key":"divine_hephaestus", "name":"Forge d’Héphaïstos", "icon":"⚒", "detail":"+0,20 force passive / niveau"}
	])
	var specialization_heading = Label.new()
	specialization_heading.text = "CHOISIS TA SPÉCIALISATION — déblocage à 500 m, un choix par ascension"
	specialization_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	specialization_heading.add_theme_color_override("font_color", Color("e0c18f"))
	legacy_box.add_child(specialization_heading)
	var specialization_row = HBoxContainer.new()
	specialization_row.add_theme_constant_override("separation", 6)
	legacy_box.add_child(specialization_row)
	var specialization_data = [
		{"key":"champion", "name":"CHAMPION", "detail":"+20 % poussée · +15 % récupération"},
		{"key":"engineer", "name":"INGÉNIEUR", "detail":"+20 % force automatique"},
		{"key":"chronicler", "name":"CHRONIQUEUR", "detail":"+25 % production de savoir"},
		{"key":"oracle", "name":"ÉLU DES DIEUX", "detail":"+10 % force et savoir"}
	]
	for choice in specialization_data:
		var choice_button = Button.new()
		choice_button.text = "%s\n%s" % [choice.name, choice.detail]
		choice_button.custom_minimum_size = Vector2(0, 62)
		choice_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choice_button.pressed.connect(game._choose_specialization.bind(str(choice.key)))
		specialization_row.add_child(choice_button)
		game.specialization_button_refs[str(choice.key)] = choice_button
	game.legacy_status_label = Label.new()
	game.legacy_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game.legacy_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	game.legacy_status_label.add_theme_color_override("font_color", Color("c9b58e"))
	legacy_box.add_child(game.legacy_status_label)
	game.pantheon_devotion_label = Label.new()
	game.pantheon_devotion_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game.pantheon_devotion_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	game.pantheon_devotion_label.add_theme_color_override("font_color", Color("e0c18f"))
	legacy_box.add_child(game.pantheon_devotion_label)
	game.apotheosis_status_label = Label.new()
	game.apotheosis_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game.apotheosis_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	game.apotheosis_status_label.add_theme_color_override("font_color", Color("f0d7a1"))
	legacy_box.add_child(game.apotheosis_status_label)
	game.specialization_trial_label = Label.new()
	game.specialization_trial_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game.specialization_trial_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	game.specialization_trial_label.add_theme_color_override("font_color", Color("e2c58d"))
	legacy_box.add_child(game.specialization_trial_label)
	game.ascension_history_label = Label.new()
	game.ascension_history_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	game.ascension_history_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	game.ascension_history_label.add_theme_color_override("font_color", Color("b9aa91"))
	root.add_child(game.ascension_history_label)
	game.specialization_mastery_button = Button.new()
	game.specialization_mastery_button.custom_minimum_size = Vector2(0, 58)
	game.specialization_mastery_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	game.specialization_mastery_button.pressed.connect(game._buy_specialization_mastery)
	legacy_box.add_child(game.specialization_mastery_button)
	var pact_heading = Label.new()
	pact_heading.text = "PACTE DIVIN — après le premier prestige · un pacte par ascension · coût : 3 faveurs"
	pact_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pact_heading.add_theme_color_override("font_color", Color("e0c18f"))
	legacy_box.add_child(pact_heading)
	var pact_row = HBoxContainer.new()
	pact_row.add_theme_constant_override("separation", 8)
	legacy_box.add_child(pact_row)
	for pact_key in ["zeus", "athena", "hephaestus"]:
		var pact_button = Button.new()
		pact_button.custom_minimum_size = Vector2(0, 76)
		pact_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pact_button.pressed.connect(game._choose_divine_pact.bind(pact_key))
		pact_row.add_child(pact_button)
		game.divine_pact_buttons[pact_key] = pact_button
	game.divine_pact_status = Label.new()
	game.divine_pact_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game.divine_pact_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	legacy_box.add_child(game.divine_pact_status)
	var relic_heading = Label.new()
	relic_heading.text = "RELIQUES ÉTERNELLES — déblocage après le premier prestige · bonus permanents"
	relic_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	relic_heading.add_theme_color_override("font_color", Color("e0c18f"))
	legacy_box.add_child(relic_heading)
	var relic_row = HBoxContainer.new()
	relic_row.add_theme_constant_override("separation", 8)
	legacy_box.add_child(relic_row)
	for relic_key in ["laurel", "hourglass", "tablet"]:
		var relic_button = Button.new()
		relic_button.custom_minimum_size = Vector2(0, 72)
		relic_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		relic_button.pressed.connect(game._buy_relic.bind(relic_key))
		relic_row.add_child(relic_button)
		game.relic_button_refs[relic_key] = relic_button
	game.divine_trial_status = Label.new()
	game.divine_trial_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game.divine_trial_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	game.divine_trial_status.add_theme_font_size_override("font_size", 11)
	legacy_box.add_child(game.divine_trial_status)
	game.synergy_status = Label.new()
	game.synergy_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game.synergy_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	game.synergy_status.add_theme_font_size_override("font_size", 11)
	legacy_box.add_child(game.synergy_status)
	var doctrine_heading = Label.new()
	doctrine_heading.text = "DOCTRINE D’AUTOMATISATION — choix unique à partir de 1 500 m"
	doctrine_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	doctrine_heading.add_theme_color_override("font_color", Color("e0c18f"))
	legacy_box.add_child(doctrine_heading)
	var doctrine_row = HBoxContainer.new()
	doctrine_row.add_theme_constant_override("separation", 8)
	legacy_box.add_child(doctrine_row)
	for doctrine_key in ["traction", "archive", "cooperative"]:
		var doctrine_button = Button.new()
		doctrine_button.custom_minimum_size = Vector2(0, 88)
		doctrine_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		doctrine_button.pressed.connect(game._choose_automation_doctrine.bind(doctrine_key))
		doctrine_row.add_child(doctrine_button)
		game.automation_doctrine_buttons[doctrine_key] = doctrine_button
	game.skill_tree_status = Label.new()
	game.skill_tree_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game.skill_tree_status.add_theme_font_size_override("font_size", 12)
	root.add_child(game.skill_tree_status)
	# Interface PC (tablet.gd) : ce qui suit reste dans l'ancienne fenêtre, cachée.
	game.skill_tree_status.set_meta("tablet_page", "")
	var close_button = Button.new()
	close_button.text = "FERMER L’ARBRE"
	close_button.pressed.connect(game._toggle_skill_tree)
	root.add_child(close_button)

func _make_tree_node_button(key: String) -> Button:
	var button = Button.new()
	button.custom_minimum_size = Vector2(0, 132)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_font_size_override("font_size", 11)
	button.pressed.connect(game._buy_upgrade.bind(key))
	game.upgrade_button_refs[key] = button
	return button

func _add_revolt_branch(parent: HBoxContainer, branch: Dictionary) -> void:
	var branch_panel = PanelContainer.new()
	branch_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	branch_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	branch_panel.add_theme_stylebox_override("panel", game._ui_button_style(Color(0.17, 0.09, 0.05, 0.92), Color("8a5a32")))
	parent.add_child(branch_panel)
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	branch_panel.add_child(column)
	var heading = Label.new()
	heading.text = str(branch.title)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 16)
	heading.add_theme_color_override("font_color", Color("e8a25c"))
	column.add_child(heading)
	var detail = Label.new()
	detail.text = str(branch.detail)
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_theme_font_size_override("font_size", 11)
	detail.add_theme_color_override("font_color", Color("d9c3a0"))
	column.add_child(detail)
	var tier_rows = {}
	var tiers: Array[int] = []
	for key in Progression.node_keys_for(str(branch.key)):
		var tier = int(Progression.NODES[key].tier)
		if not tier_rows.has(tier):
			if not tiers.is_empty():
				var link = Label.new()
				link.text = "▼"
				link.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				link.add_theme_color_override("font_color", Color("b0814f"))
				column.add_child(link)
			var row = HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			column.add_child(row)
			tier_rows[tier] = row
			tiers.append(tier)
		(tier_rows[tier] as HBoxContainer).add_child(_make_tree_node_button(str(key)))

func _add_skill_branch(parent: HBoxContainer, branch_title: String, branch_detail: String, nodes: Array) -> void:
	var branch_panel = PanelContainer.new()
	branch_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	branch_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(branch_panel)
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	branch_panel.add_child(column)
	var heading = Label.new()
	heading.text = branch_title
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.add_theme_font_size_override("font_size", 15)
	heading.add_theme_color_override("font_color", Color("d7b27c"))
	column.add_child(heading)
	var detail = Label.new()
	detail.text = branch_detail
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_theme_font_size_override("font_size", 11)
	column.add_child(detail)
	for index in range(nodes.size()):
		var node: Dictionary = nodes[index]
		if index > 0:
			var connector = Label.new()
			connector.text = "│  PRÉREQUIS  │"
			connector.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			connector.add_theme_color_override("font_color", Color("9b876d"))
			connector.add_theme_font_size_override("font_size", 10)
			column.add_child(connector)
		var key = str(node.key)
		var button = Button.new()
		button.custom_minimum_size = Vector2(0, 94)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(game._buy_upgrade.bind(key))
		column.add_child(button)
		if key.begins_with("divine_"):
			game.divine_button_refs[key] = button
		else:
			game.upgrade_button_refs[key] = button

func _build_ui() -> void:
	var layer = CanvasLayer.new()
	game.add_child(layer)
	var ui_root = Control.new()
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.theme = game._build_ui_theme()
	layer.add_child(ui_root)
	var panel = PanelContainer.new()
	panel.position = Vector2(18, 18)
	panel.custom_minimum_size = Vector2(326, 395)
	ui_root.add_child(panel)
	var milestone_panel = PanelContainer.new()
	milestone_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	milestone_panel.position = Vector2(-360, 68)
	milestone_panel.custom_minimum_size = Vector2(340, 166)
	ui_root.add_child(milestone_panel)
	var milestone_box = VBoxContainer.new()
	milestone_panel.add_child(milestone_box)
	game.milestone_label = Label.new()
	game.milestone_label.add_theme_font_size_override("font_size", 12)
	game.milestone_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	milestone_box.add_child(game.milestone_label)
	game.milestone_bar = ProgressBar.new()
	game.milestone_bar.min_value = 0.0
	game.milestone_bar.max_value = 100.0
	game.milestone_bar.show_percentage = false
	game.milestone_bar.custom_minimum_size = Vector2(310, 10)
	milestone_box.add_child(game.milestone_bar)
	game.guardian_status_label = Label.new()
	game.guardian_status_label.add_theme_font_size_override("font_size", 11)
	game.guardian_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	milestone_box.add_child(game.guardian_status_label)
	game.guardian_progress_bar = ProgressBar.new()
	game.guardian_progress_bar.min_value = 0.0
	game.guardian_progress_bar.max_value = 100.0
	game.guardian_progress_bar.show_percentage = false
	game.guardian_progress_bar.custom_minimum_size = Vector2(310, 8)
	milestone_box.add_child(game.guardian_progress_bar)
	game.guardian_prompt_label = Label.new()
	game.guardian_prompt_label.set_anchors_preset(Control.PRESET_CENTER)
	game.guardian_prompt_label.position = Vector2(-460.0, -170.0)
	game.guardian_prompt_label.size = Vector2(920.0, 60.0)
	game.guardian_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game.guardian_prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	game.guardian_prompt_label.add_theme_font_size_override("font_size", 34)
	game.guardian_prompt_label.add_theme_color_override("font_color", Color("fff0c8"))
	game.guardian_prompt_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
	game.guardian_prompt_label.add_theme_constant_override("shadow_offset_x", 2)
	game.guardian_prompt_label.add_theme_constant_override("shadow_offset_y", 2)
	game.guardian_prompt_label.visible = false
	game.guardian_prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(game.guardian_prompt_label)
	game.guardian_banner_label = Label.new()
	game.guardian_banner_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	game.guardian_banner_label.position = Vector2(0.0, 112.0)
	game.guardian_banner_label.custom_minimum_size = Vector2(0.0, 44.0)
	# Bandeau centré entre les panneaux latéraux, sur plusieurs lignes si besoin.
	game.guardian_banner_label.offset_left = 430.0
	game.guardian_banner_label.offset_right = -430.0
	game.guardian_banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	game.guardian_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game.guardian_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	game.guardian_banner_label.add_theme_font_size_override("font_size", 24)
	game.guardian_banner_label.add_theme_color_override("font_color", Color("f3d49a"))
	game.guardian_banner_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	game.guardian_banner_label.visible = false
	ui_root.add_child(game.guardian_banner_label)
	var stats = VBoxContainer.new()
	stats.add_theme_constant_override("separation", 8)
	panel.add_child(stats)
	game.ui_label = Label.new()
	game.ui_label.add_theme_font_size_override("font_size", 17)
	stats.add_child(game.ui_label)
	game.stamina_bar = ProgressBar.new()
	game.stamina_bar.min_value = 0
	game.stamina_bar.max_value = 100
	game.stamina_bar.show_percentage = true
	game.stamina_bar.custom_minimum_size = Vector2(280, 18)
	stats.add_child(game.stamina_bar)
	game.momentum_label = Label.new()
	game.momentum_label.add_theme_font_size_override("font_size", 12)
	stats.add_child(game.momentum_label)
	game.momentum_bar = ProgressBar.new()
	game.momentum_bar.min_value = 0.0
	game.momentum_bar.max_value = 100.0
	game.momentum_bar.show_percentage = false
	game.momentum_bar.custom_minimum_size = Vector2(280, 10)
	stats.add_child(game.momentum_bar)
	game.push_status_label = Label.new()
	game.push_status_label.text = "AU REPOS"
	game.push_status_label.add_theme_font_size_override("font_size", 13)
	stats.add_child(game.push_status_label)
	# Jauge de cadence, au centre bas de l'écran : la fenêtre dorée est le bon moment.
	game.cadence_gauge = Control.new()
	game.cadence_gauge.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	game.cadence_gauge.position = Vector2(-game.cadence_gauge_width * 0.5, -122.0)
	game.cadence_gauge.size = Vector2(game.cadence_gauge_width, 40.0)
	game.cadence_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(game.cadence_gauge)
	game.cadence_label = Label.new()
	game.cadence_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game.cadence_label.position = Vector2(-90.0, -2.0)
	game.cadence_label.size = Vector2(game.cadence_gauge_width + 180.0, 20.0)
	game.cadence_label.add_theme_font_size_override("font_size", 15)
	game.cadence_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	game.cadence_label.add_theme_constant_override("outline_size", 4)
	game.cadence_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.cadence_gauge.add_child(game.cadence_label)
	var cadence_back = ColorRect.new()
	cadence_back.color = Color(0.04, 0.05, 0.06, 0.72)
	cadence_back.position = Vector2(0.0, 24.0)
	cadence_back.size = Vector2(game.cadence_gauge_width, 10.0)
	cadence_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.cadence_gauge.add_child(cadence_back)
	game.cadence_window_rect = ColorRect.new()
	game.cadence_window_rect.position = Vector2(0.0, 24.0)
	game.cadence_window_rect.size = Vector2(10.0, 10.0)
	game.cadence_window_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.cadence_gauge.add_child(game.cadence_window_rect)
	game.cadence_needle = ColorRect.new()
	game.cadence_needle.color = Color(1, 1, 1, 0.95)
	game.cadence_needle.position = Vector2(0.0, 20.0)
	game.cadence_needle.size = Vector2(4.0, 18.0)
	game.cadence_needle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	game.cadence_gauge.add_child(game.cadence_needle)
	game.heroic_burst_button = Button.new()
	game.heroic_burst_button.custom_minimum_size = Vector2(280, 38)
	game.heroic_burst_button.pressed.connect(game._activate_heroic_burst)
	stats.add_child(game.heroic_burst_button)
	var fragment_label = Label.new()
	fragment_label.text = "Progression vers le prochain éclat"
	fragment_label.add_theme_font_size_override("font_size", 12)
	stats.add_child(fragment_label)
	game.fragment_bar = ProgressBar.new()
	game.fragment_bar.min_value = 0.0
	game.fragment_bar.max_value = 100.0
	game.fragment_bar.show_percentage = false
	game.fragment_bar.custom_minimum_size = Vector2(280, 12)
	stats.add_child(game.fragment_bar)
	game.biome_label = Label.new()
	game.biome_label.add_theme_font_size_override("font_size", 12)
	stats.add_child(game.biome_label)
	game.biome_effect_label = Label.new()
	game.biome_effect_label.add_theme_font_size_override("font_size", 11)
	game.biome_effect_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	game.biome_effect_label.custom_minimum_size = Vector2(280, 28)
	stats.add_child(game.biome_effect_label)
	game.biome_bar = ProgressBar.new()
	game.biome_bar.min_value = 0.0
	game.biome_bar.max_value = 100.0
	game.biome_bar.show_percentage = false
	game.biome_bar.custom_minimum_size = Vector2(280, 9)
	stats.add_child(game.biome_bar)
	var hint_panel = PanelContainer.new()
	hint_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint_panel.offset_left = 18.0
	hint_panel.offset_top = -42.0
	hint_panel.offset_right = -18.0
	hint_panel.offset_bottom = -10.0
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(hint_panel)
	game.controls_hint_panel = hint_panel
	var hint = Label.new()
	hint.text = "Z (TENIR) : POUSSER   ·   ESPACE SUR LE PAS : FRAPPER   ·   S : RETENIR   ·   Q/D : DIRIGER   ·   E : HÉROÏQUE   ·   K F C T I : TABLETTE   ·   TAB : REPLIER   ·   CLIC DROIT : ORBITE   ·   MOLETTE : ZOOM   ·   R : RECENTRER   ·   F3 : FPS   ·   ÉCHAP : PAUSE"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 10)
	hint.add_theme_color_override("font_color", Color("f0dfc2"))
	hint_panel.add_child(hint)
	game.performance_label = Label.new()
	game.performance_label.position = Vector2(18, 18)
	game.performance_label.add_theme_font_size_override("font_size", 12)
	game.performance_label.add_theme_color_override("font_color", Color("d6e0e9"))
	game.performance_label.visible = false
	ui_root.add_child(game.performance_label)
	game.pause_button = Button.new()
	game.pause_button.text = "PAUSE"
	game.pause_button.position = Vector2(-118, 18)
	game.pause_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	game.pause_button.custom_minimum_size = Vector2(100, 38)
	game.pause_button.pressed.connect(game._toggle_pause)
	ui_root.add_child(game.pause_button)
	var upgrades = PanelContainer.new()
	# Colonne de droite, sous le panneau des serments : le panneau de gauche
	# (statistiques) grandit avec le HUD qui se dévoile et ne doit plus être recouvert.
	upgrades.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	upgrades.offset_left = -342.0
	upgrades.offset_right = -18.0
	upgrades.offset_top = 250.0
	upgrades.offset_bottom = 840.0
	upgrades.custom_minimum_size = Vector2(310, 350)
	ui_root.add_child(upgrades)
	game.progression_tab = Button.new()
	game.progression_tab.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	game.progression_tab.offset_left = -190.0
	game.progression_tab.offset_right = -18.0
	game.progression_tab.offset_top = 210.0
	game.progression_tab.offset_bottom = 242.0
	game.progression_tab.add_theme_font_size_override("font_size", 11)
	game.progression_tab.pressed.connect(game._toggle_progression_panel)
	ui_root.add_child(game.progression_tab)
	var upgrade_scroll = ScrollContainer.new()
	upgrade_scroll.custom_minimum_size = Vector2(300, 560)
	upgrade_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	upgrades.add_child(upgrade_scroll)
	game.upgrade_panel = VBoxContainer.new()
	game.upgrade_panel.add_theme_constant_override("separation", 7)
	game.upgrade_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	upgrade_scroll.add_child(game.upgrade_panel)
	var heading = Label.new()
	heading.text = "PROGRESSION"
	heading.add_theme_font_size_override("font_size", 17)
	heading.add_theme_color_override("font_color", Color("f2d5a0"))
	game.upgrade_panel.add_child(heading)
	var open_tree_button = Button.new()
	open_tree_button.text = "OUVRIR L’ARBRE DE COMPÉTENCES"
	open_tree_button.custom_minimum_size = Vector2(292, 52)
	open_tree_button.add_theme_font_size_override("font_size", 13)
	open_tree_button.pressed.connect(game._toggle_skill_tree)
	game.upgrade_panel.add_child(open_tree_button)
	var tree_hint = Label.new()
	tree_hint.text = "Arbre de la Révolte (%d compétences) et Forge · touche K" % Progression.NODES.size()
	tree_hint.add_theme_font_size_override("font_size", 11)
	game.upgrade_panel.add_child(tree_hint)
	var purchase_mode_row = HBoxContainer.new()
	purchase_mode_row.add_theme_constant_override("separation", 6)
	var purchase_mode_title = Label.new()
	purchase_mode_title.text = "ACHAT"
	purchase_mode_title.add_theme_font_size_override("font_size", 11)
	purchase_mode_row.add_child(purchase_mode_title)
	game.purchase_mode_buttons.clear()
	for mode_data in [{"key":"one", "label":"x1"}, {"key":"five", "label":"x5"}, {"key":"max", "label":"MAX"}]:
		var mode_button = Button.new()
		mode_button.text = str(mode_data.label)
		mode_button.toggle_mode = true
		mode_button.custom_minimum_size = Vector2(64, 32)
		mode_button.pressed.connect(game._set_upgrade_purchase_mode.bind(str(mode_data.key)))
		game.purchase_mode_buttons[str(mode_data.key)] = mode_button
		purchase_mode_row.add_child(mode_button)
	game.upgrade_panel.add_child(purchase_mode_row)
	for quick_key in ["obstination", "arms", "rest", "priere", "atelier", "machinerie"]:
		game._add_upgrade_button(quick_key, "")
	for quick_construction in ["quick_cale", "quick_altar"]:
		var quick_button = Button.new()
		quick_button.custom_minimum_size = Vector2(280, 52)
		quick_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		quick_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		quick_button.add_theme_font_size_override("font_size", 11)
		quick_button.pressed.connect(game._construction_action.bind(quick_construction))
		game.upgrade_panel.add_child(quick_button)
		game.construction_button_refs[quick_construction] = quick_button
	var exchange_heading = Label.new()
	exchange_heading.text = "AUTEL D’ÉCHANGE — débloqué à 3 000 m"
	exchange_heading.add_theme_font_size_override("font_size", 14)
	game.upgrade_panel.add_child(exchange_heading)
	game.conversion_status_label = Label.new()
	game.conversion_status_label.add_theme_font_size_override("font_size", 11)
	game.conversion_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	game.upgrade_panel.add_child(game.conversion_status_label)
	game.conversion_effort_button = Button.new()
	game.conversion_effort_button.text = "300 Foi → 20 savoir"
	game.conversion_effort_button.pressed.connect(game._exchange_effort_to_knowledge)
	game.upgrade_panel.add_child(game.conversion_effort_button)
	game.conversion_knowledge_button = Button.new()
	game.conversion_knowledge_button.text = "60 savoir → 15 éclats"
	game.conversion_knowledge_button.pressed.connect(game._exchange_knowledge_to_fragments)
	game.upgrade_panel.add_child(game.conversion_knowledge_button)
	game.conversion_fragments_button = Button.new()
	game.conversion_fragments_button.text = "30 éclats → 250 Foi"
	game.conversion_fragments_button.pressed.connect(game._exchange_fragments_to_effort)
	game.upgrade_panel.add_child(game.conversion_fragments_button)
	_build_skill_tree(ui_root)
	game.prestige_button = Button.new()
	game.prestige_button.text = "Offrande"
	game.prestige_button.pressed.connect(game._perform_prestige)
	game.prestige_button.visible = false
	game.upgrade_panel.add_child(game.prestige_button)
	game.event_panel = PanelContainer.new()
	# V15.63 : jamais caché sous la Pause (événement d'Athéna au retour d'une longue absence).
	game.event_panel.z_index = 22
	game.event_panel.visible = false
	game.event_panel.set_anchors_preset(Control.PRESET_CENTER)
	game.event_panel.position = Vector2(-260, -125)
	game.event_panel.custom_minimum_size = Vector2(560, 300)
	ui_root.add_child(game.event_panel)
	var event_box = VBoxContainer.new()
	game.event_panel.add_child(event_box)
	game.event_title = Label.new()
	game.event_title.add_theme_font_size_override("font_size", 21)
	event_box.add_child(game.event_title)
	game.event_text = Label.new()
	game.event_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	event_box.add_child(game.event_text)
	game.event_buttons = HBoxContainer.new()
	event_box.add_child(game.event_buttons)
	game.pause_panel = PanelContainer.new()
	game.pause_panel.visible = false
	game.pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	game.pause_panel.position = Vector2(-190, -125)
	game.pause_panel.custom_minimum_size = Vector2(380, 250)
	game.pause_panel.z_index = 20
	ui_root.add_child(game.pause_panel)
	var pause_box = VBoxContainer.new()
	game.pause_panel.add_child(pause_box)
	var pause_title = Label.new()
	pause_title.text = "PAUSE — LE ROCHER ATTEND"
	pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_title.add_theme_font_size_override("font_size", 20)
	pause_box.add_child(pause_title)
	game.pause_status_label = Label.new()
	game.pause_status_label.text = "La progression est suspendue."
	game.pause_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_box.add_child(game.pause_status_label)
	var resume_button = Button.new()
	resume_button.text = "Reprendre la montée"
	resume_button.pressed.connect(game._toggle_pause)
	pause_box.add_child(resume_button)
	var save_button = Button.new()
	save_button.text = "Sauvegarder maintenant"
	save_button.pressed.connect(game._save_from_pause)
	pause_box.add_child(save_button)
	var settings_button = Button.new()
	settings_button.text = "Paramètres"
	settings_button.pressed.connect(game._toggle_settings)
	pause_box.add_child(settings_button)

	game.settings_panel = PanelContainer.new()
	game.settings_panel.visible = false
	game.settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	game.settings_panel.position = Vector2(-210, -155)
	game.settings_panel.custom_minimum_size = Vector2(420, 360)
	game.settings_panel.z_index = 25
	ui_root.add_child(game.settings_panel)
	var settings_box = VBoxContainer.new()
	game.settings_panel.add_child(settings_box)
	var settings_heading = Label.new()
	settings_heading.text = "PARAMÈTRES"
	settings_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	settings_heading.add_theme_font_size_override("font_size", 21)
	settings_box.add_child(settings_heading)
	game.settings_status_label = Label.new()
	game.settings_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	settings_box.add_child(game.settings_status_label)
	var quality_label = Label.new()
	quality_label.text = "Qualité graphique"
	settings_box.add_child(quality_label)
	game.settings_quality_option = OptionButton.new()
	game.settings_quality_option.add_item("Faible — performances", 0)
	game.settings_quality_option.add_item("Équilibrée", 1)
	game.settings_quality_option.add_item("Élevée — détails", 2)
	game.settings_quality_option.item_selected.connect(game._set_quality_preset)
	settings_box.add_child(game.settings_quality_option)
	game.settings_shadows_button = Button.new()
	game.settings_shadows_button.pressed.connect(game._toggle_shadows)
	settings_box.add_child(game.settings_shadows_button)
	game.settings_fullscreen_button = Button.new()
	game.settings_fullscreen_button.pressed.connect(game._toggle_fullscreen)
	settings_box.add_child(game.settings_fullscreen_button)
	game.settings_audio_button = Button.new()
	game.settings_audio_button.pressed.connect(game._cycle_audio_volume)
	settings_box.add_child(game.settings_audio_button)
	var close_settings_button = Button.new()
	close_settings_button.text = "Retour à la pause"
	close_settings_button.pressed.connect(game._toggle_settings)
	settings_box.add_child(close_settings_button)
	game._refresh_settings_ui()

	game.tutorial_panel = PanelContainer.new()
	game.tutorial_panel.visible = false
	# Centré quelle que soit la hauteur du texte : le bouton reste toujours à l'écran.
	game.tutorial_panel.set_anchors_preset(Control.PRESET_CENTER)
	game.tutorial_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	game.tutorial_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	game.tutorial_panel.custom_minimum_size = Vector2(720, 0)
	game.tutorial_panel.z_index = 40
	ui_root.add_child(game.tutorial_panel)
	var tutorial_box = VBoxContainer.new()
	game.tutorial_panel.add_child(tutorial_box)
	var tutorial_title = Label.new()
	tutorial_title.text = "SISYPHE — PREMIERS PAS"
	tutorial_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tutorial_title.add_theme_font_size_override("font_size", 22)
	tutorial_box.add_child(tutorial_title)
	var tutorial_copy = Label.new()
	tutorial_copy.text = "TROIS VERBES\n\nPOUSSER — tiens Z (ou ↑, Espace, clic) : Sisyphe pousse, pas après pas. Plus tu tiens, plus la série monte ; frappe aussi ESPACE (ou clic) quand le pied part : le coup est plus fort et la série grimpe plus vite. À ×10, tu gagnes une POUSSÉE HÉROÏQUE : lâche-la avec E quand tu veux, elle traverse les éboulis. S (ou ↓) retient le rocher et te laisse souffler.\n\nDIRIGER — Q/D (ou ←/→). Évite les ÉBOULIS, prends les OFFRANDES. Suis l’ornière de tes montées : sous ton record, elle porte le rocher.\n\nRÉPONDRE — au sommet, les dieux font choir le rocher : tout est à refaire. Frappe Z ou ESPACE à chaque rebond : c’est le CRI DE RÉVOLTE. En redescendant, traverse une STÈLE pour prononcer un vœu (le centre : aucun vœu).\n\nLe reste se dévoile en jouant : la FOI paie l’arbre et la Forge (K), la RÉVOLTE brise les Fatalités des dieux, le Registre (I) garde tout, jusqu’aux Chants de Corinthe.\n\nCaméra : clic droit + glisser, molette, R pour recentrer. F3 : FPS · Échap : pause."
	tutorial_copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tutorial_copy.custom_minimum_size = Vector2(680, 0)
	tutorial_box.add_child(tutorial_copy)
	var tutorial_button = Button.new()
	tutorial_button.text = "Compris — commencer l’ascension"
	tutorial_button.custom_minimum_size = Vector2(0, 42)
	tutorial_button.pressed.connect(game._dismiss_tutorial)
	tutorial_box.add_child(tutorial_button)

	game.chronicle_button = Button.new()
	game.chronicle_button.text = "CHRONIQUES"
	game.chronicle_button.position = Vector2(-230, 18)
	game.chronicle_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	game.chronicle_button.custom_minimum_size = Vector2(100, 38)
	game.chronicle_button.pressed.connect(game._toggle_chronicle)
	ui_root.add_child(game.chronicle_button)

	game.chronicle_panel = PanelContainer.new()
	game.chronicle_panel.visible = false
	game.chronicle_panel.set_anchors_preset(Control.PRESET_CENTER)
	game.chronicle_panel.position = Vector2(-330, -230)
	game.chronicle_panel.custom_minimum_size = Vector2(660, 460)
	game.chronicle_panel.z_index = 30
	ui_root.add_child(game.chronicle_panel)
	var chronicle_box = VBoxContainer.new()
	game.chronicle_panel.add_child(chronicle_box)
	var chronicle_heading = Label.new()
	chronicle_heading.text = "CHRONIQUES DE L’ASCENSION"
	chronicle_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chronicle_heading.add_theme_font_size_override("font_size", 21)
	chronicle_box.add_child(chronicle_heading)
	game.chronicle_text = Label.new()
	game.chronicle_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	game.chronicle_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	game.chronicle_text.text = "Aucune chronique pour le moment. Les choix des dieux apparaîtront ici."
	var chronicle_scroll = ScrollContainer.new()
	chronicle_scroll.custom_minimum_size = Vector2(630, 350)
	chronicle_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chronicle_scroll.add_child(game.chronicle_text)
	chronicle_box.add_child(chronicle_scroll)
	var close_chronicle = Button.new()
	close_chronicle.text = "Fermer les chroniques"
	close_chronicle.pressed.connect(game._toggle_chronicle)
	chronicle_box.add_child(close_chronicle)
	# Interface qui se dévoile, chiffres de Foi, Registre et Chronique (hud_reveal.gd).
	game.hud_reveal = HudReveal.new()
	game.hud_reveal.name = "HudReveal"
	game.add_child(game.hud_reveal)
	game.hud_reveal.setup(game, ui_root)
	# Interface PC (tablet.gd, V16.06) : bandeau des ressources, tablette à droite, HUD de montée en bas à gauche.
	var tablet = Tablet.new()
	ui_root.add_child(tablet)
	game.hud_reveal.tablet = tablet
	tablet.setup(game, ui_root)
	# Présages, vœux, exploits et course contre l'ombre (ascent_rites.gd, V15.32).
	game.rites = AscentRites.new()
	game.rites.name = "AscentRites"
	game.add_child(game.rites)
	game.rites.setup(game, ui_root)
	# Direction du rocher, éboulis et offrandes (path_hazards.gd, V15.33).
	game.hazards = PathHazards.new()
	game.hazards.name = "PathHazards"
	game.add_child(game.hazards)
	game.hazards.setup(game)
	# PROTOTYPE chantier libre : cols éboulés à ouvrir à la main (pass_site.gd).
	game.pass_site = PassSite.new()
	game.add_child(game.pass_site)
	game.pass_site.setup(game)
	# Outils actifs, touches 1 à 4 (tool_gestures.gd).
	game.gestures = ToolGestures.new()
	game.add_child(game.gestures)
	game.gestures.setup(game)
	# Barre d'outils 1-4 + E, en bas au centre (tool_bar.gd), et cases « confier aux Fidèles » de la Forge.
	var tool_bar = ToolBar.new()
	tool_bar.setup(game, ui_root)
	# Bilan de la montée à la redescente, Arbre ouvert s'il y a des achats prêts (run_summary.gd, V16.33).
	var run_summary = RunSummary.new()
	run_summary.setup(game, ui_root)
	# Cri de Révolte pendant la chute (revolt_cry.gd, V15.40).
	game.cry = RevoltCry.new()
	game.cry.name = "RevoltCry"
	game.add_child(game.cry)
	game.cry.setup(game)
	# « Pendant ton absence » (absence_panel.gd, V15.61).
	game.absence = AbsencePanel.new()
	game.absence.name = "AbsencePanel"
	game.add_child(game.absence)
	game.absence.setup(game, ui_root)
	# Stèles des vœux sur la redescente (vow_steles.gd, V15.46).
	game.steles = VowSteles.new()
	game.steles.name = "VowSteles"
	game.add_child(game.steles)
	game.steles.setup(game)
	# Langage des dieux et nuit de la chute, aube de la reprise (divine_light.gd, V15.47).
	game.divine_light = DivineLight.new()
	game.divine_light.name = "DivineLight"
	game.add_child(game.divine_light)
	game.divine_light.setup(game, ui_root)
	# Titres en Cinzel sur frise, bandeaux des dieux, plaques sous le texte posé sur la 3D.
	HelladeUI.skin(ui_root, game)

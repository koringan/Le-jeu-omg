extends RefCounted
# V15.87 — Construction de l'interface (partie 1 : l'arbre de compétences), sortie de main.gd sans rien changer.
# Les fonctions gardent leurs noms ; main.gd garde de petites fonctions relais (mêmes noms) qui appellent celles-ci.
# `game` est le nœud principal (main.gd).

const Fates = preload("res://scripts/fates.gd")
const Forge = preload("res://scripts/forge.gd")
const Progression = preload("res://scripts/progression.gd")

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

extends Control
# V16.06 — Interface PC, étape 1 (maquette validée par mARIUS : « c'est déjà mieux ») :
# - un bandeau fin des ressources en haut (Foi et Foi/s, éclats, Révolte, record, sommet, prochain gardien) ;
# - une tablette fixe à droite (~26 % de la largeur) qui remplace la colonne PROGRESSION et la fenêtre
#   plein écran de l'arbre. Tab la replie ; onglets Arbre K, Forge F, Fidèles et constructions C,
#   Fatalités T, Registre I ;
# - le HUD de montée (3 lignes + but) passe en bas à gauche.
# Les boutons, libellés et rafraîchissements existants sont DÉPLACÉS tels quels (main.gd continue de les
# mettre à jour par leurs références) ; seuls leurs conteneurs changent. Style : hellade_ui.gd (inchangé).

const HelladeUI = preload("res://scripts/hellade_ui.gd")
const Progression = preload("res://scripts/progression.gd")
const StatsBook = preload("res://scripts/stats_book.gd")

const BAR_HEIGHT := 44.0
const TABLET_SHARE := 0.26
const NAV_WIDTH := 78.0
const BANNER_WIDTH := 720.0
const BANNER_FONT := 21
const TABS := [
	{"id": "arbre", "glyph": "Ψ", "label": "Arbre", "key": KEY_K, "key_label": "K", "title": "ARBRE DE LA RÉVOLTE"},
	{"id": "forge", "glyph": "Δ", "label": "Forge", "key": KEY_F, "key_label": "F", "title": "LA FORGE"},
	{"id": "fideles", "glyph": "Φ", "label": "Fidèles", "key": KEY_C, "key_label": "C", "title": "FIDÈLES ET CONSTRUCTIONS"},
	{"id": "fates", "glyph": "Θ", "label": "Fatalités", "key": KEY_T, "key_label": "T", "title": "LES FATALITÉS"},
	{"id": "registre", "glyph": "Ρ", "label": "Registre", "key": KEY_I, "key_label": "I", "title": "REGISTRE DE LA RÉVOLTE"},
]
# Modes d'achat proposés (clé de main.upgrade_purchase_mode, libellé).
const PURCHASE_MODES := [["one", "×1"], ["ten", "×10"], ["hundred", "×100"], ["max", "Max"]]

var game: Node
var current := "arbre"
var bar: PanelContainer
var panel: PanelContainer
var pages := {}
var tab_buttons := {}
# Onglets déjà vus (au 1er affichage) et onglets apparus depuis, marqués jusqu'à leur ouverture.
var _known_tabs := {}
var _new_tabs := {}
var _setup_frame := 0
var title_label: Label
var _bar_labels := {}
var _refresh := 0.0
var _registre_text: Label
var _ending_button: Button
var stats: Node
var _numbers_button: Button
var _registre_refresh := 0.0

func setup(main_node: Node, ui_root: Control) -> void:
	game = main_node
	_setup_frame = Engine.get_process_frames()
	name = "Tablet"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Sur PC, la tablette est ouverte par défaut (Tab la replie).
	game.progression_collapsed = false
	_build_bar()
	_build_panel()
	_move_existing(ui_root)
	_show_tab(current)

# --- Bandeau des ressources -------------------------------------------------

func _build_bar() -> void:
	bar = PanelContainer.new()
	bar.name = "ResourceBar"
	bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar.offset_bottom = BAR_HEIGHT
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := HelladeUI.panel_style(HelladeUI.INK_DEEP, Color(HelladeUI.RESERVE, 0.9))
	style.set_border_width_all(0)
	style.border_width_bottom = 2
	style.set_corner_radius_all(0)
	style.content_margin_left = 20.0
	style.content_margin_right = 12.0
	style.set_meta("hellade", true)
	bar.add_theme_stylebox_override("panel", style)
	add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	bar.add_child(row)
	var brand := Label.new()
	brand.text = "SISYPHUS"
	# Cinzel doré, sans la frise des titres de panneau : le bandeau reste fin (44 px).
	var title_font := HelladeUI.title_font(700)
	if title_font != null:
		brand.add_theme_font_override("font", title_font)
	brand.add_theme_color_override("font_color", HelladeUI.RESERVE_LIGHT)
	brand.add_theme_font_size_override("font_size", 15)
	brand.set_meta("hellade_plain", true)
	brand.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(brand)
	for key in ["faith", "fragments", "revolt", "record", "summit"]:
		var label := Label.new()
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 15)
		label.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(label)
		_bar_labels[key] = label
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spacer)
	var next := Label.new()
	next.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	next.add_theme_font_size_override("font_size", 13)
	next.add_theme_color_override("font_color", HelladeUI.LINEN_DIM)
	next.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(next)
	_bar_labels["next"] = next

func bar_text(key: String) -> String:
	var hud = game.get("hud_reveal")
	match key:
		"faith":
			var shown: float = float(hud._displayed_faith) if hud != null and bool(hud._baseline_ready) else float(game.effort)
			var rate: float = maxf(hud.measured_faith_rate(), hud._passive_faith()) if hud != null else 0.0
			return "FOI  %s   +%s/s" % [_fmt(shown), _fmt(rate)]
		"fragments":
			return "ÉCLATS  %d" % int(game.stone_fragments)
		"revolt":
			return "RÉVOLTE  %d" % (int(hud._available_revolt()) if hud != null else 0)
		"record":
			return "RECORD  %s m" % _fmt(float(game.distance_m))
		"summit":
			return "SOMMET  %d" % int(game.summit_count)
		"next":
			var g = game.get("guardian_status_label")
			if g is Label and str(g.text) != "":
				var line := str(g.text).split("\n")[0]
				for prefix in ["PROCHAIN GARDIEN : ", "PROCHAIN GARDIEN — "]:
					line = line.trim_prefix(prefix)
				return "Prochain : " + line
			return ""
	return ""

static func _fmt(value: float) -> String:
	if value >= 10000.0:
		return Progression.format_amount(value)
	if value >= 100.0:
		return "%.0f" % value
	return "%.1f" % value

func _bar_visible(key: String) -> bool:
	var hud = game.get("hud_reveal")
	if hud == null:
		return true
	match key:
		"faith": return hud.is_revealed("faith")
		# Apparition progressive : la Foi seule pendant la 1re montée, le reste au 1er sommet,
		# le prochain gardien deux sommets avant sa porte (hud_reveal.is_revealed).
		"fragments", "revolt", "record", "summit": return hud.is_revealed("bar_summit")
		"next": return hud.is_revealed("bar_next")
	return true

# Un onglet n'apparaît que lorsqu'il a quelque chose à faire (Arbre dès la tablette).
func tab_revealed(id: String) -> bool:
	var hud = game.get("hud_reveal")
	if hud == null:
		return true
	match id:
		"forge": return hud.is_revealed("tab_forge")
		"fideles": return hud.is_revealed("tab_fideles")
		"fates": return hud.is_revealed("tab_fates")
		"registre": return hud.is_revealed("registre")
	return true

# --- Tablette ---------------------------------------------------------------

func _build_panel() -> void:
	panel = PanelContainer.new()
	panel.name = "TabletPanel"
	panel.anchor_left = 1.0 - TABLET_SHARE
	panel.anchor_right = 1.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_top = BAR_HEIGHT
	var style := HelladeUI.panel_style(Color(HelladeUI.INK_DEEP, 0.94), Color(HelladeUI.RESERVE, 0.9))
	style.set_border_width_all(0)
	style.border_width_left = 2
	style.set_corner_radius_all(0)
	style.set_meta("hellade", true)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var split := HBoxContainer.new()
	split.add_theme_constant_override("separation", 0)
	panel.add_child(split)
	var nav := VBoxContainer.new()
	nav.name = "TabletNav"
	nav.custom_minimum_size = Vector2(NAV_WIDTH, 0)
	nav.add_theme_constant_override("separation", 2)
	split.add_child(nav)
	for tab in TABS:
		var b := Button.new()
		b.name = "Tab_" + str(tab.id)
		b.text = "%s\n%s\n[ %s ]" % [tab.glyph, tab.label, tab.key_label]
		b.custom_minimum_size = Vector2(NAV_WIDTH, 76)
		b.add_theme_font_size_override("font_size", 13)
		b.toggle_mode = true
		b.tooltip_text = "%s · touche %s" % [tab.label, tab.key_label]
		b.pressed.connect(open_tab.bind(str(tab.id)))
		nav.add_child(b)
		tab_buttons[str(tab.id)] = b
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 8)
	split.add_child(content)
	var margin := MarginContainer.new()
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 10)
	content.add_child(margin)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 8)
	margin.add_child(inner)
	var header := VBoxContainer.new()
	header.add_theme_constant_override("separation", 0)
	inner.add_child(header)
	title_label = Label.new()
	title_label.theme_type_variation = &"HelladeTitle"
	title_label.add_theme_font_size_override("font_size", 17)
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.add_child(title_label)
	var fold := Label.new()
	fold.text = "Tab : replier la tablette"
	fold.add_theme_font_size_override("font_size", 12)
	fold.add_theme_color_override("font_color", HelladeUI.LINEN_DIM)
	header.add_child(fold)
	var modes := HBoxContainer.new()
	modes.name = "PurchaseModes"
	modes.add_theme_constant_override("separation", 6)
	inner.add_child(modes)
	game.purchase_mode_buttons.clear()
	for mode in PURCHASE_MODES:
		var mb := Button.new()
		mb.text = str(mode[1])
		mb.toggle_mode = true
		mb.custom_minimum_size = Vector2(0, 30)
		mb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mb.add_theme_font_size_override("font_size", 12)
		mb.tooltip_text = "Quantité achetée à chaque clic"
		mb.pressed.connect(game._set_upgrade_purchase_mode.bind(str(mode[0])))
		modes.add_child(mb)
		game.purchase_mode_buttons[str(mode[0])] = mb
	var scroll := ScrollContainer.new()
	scroll.name = "TabletScroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	inner.add_child(scroll)
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(stack)
	for tab in TABS:
		var page := VBoxContainer.new()
		page.name = "Page_" + str(tab.id)
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.add_theme_constant_override("separation", 8)
		stack.add_child(page)
		pages[str(tab.id)] = page
	# V16.14 : le Registre devient une page de statistiques (stats_book.gd), Chronique en bas.
	stats = StatsBook.new()
	add_child(stats)
	stats.setup(game)
	_numbers_button = Button.new()
	_numbers_button.name = "NumbersFormat"
	_numbers_button.custom_minimum_size = Vector2(0, 30)
	_numbers_button.add_theme_font_size_override("font_size", 12)
	_numbers_button.tooltip_text = "Affichage des grands nombres"
	_numbers_button.pressed.connect(toggle_number_format)
	pages["registre"].add_child(_numbers_button)
	_update_numbers_button()
	# La cinématique de fin, à revoir une fois vue (ending_scene.gd).
	_ending_button = Button.new()
	_ending_button.name = "ReplayEnding"
	_ending_button.text = "Revoir la fin"
	_ending_button.custom_minimum_size = Vector2(0, 30)
	_ending_button.add_theme_font_size_override("font_size", 12)
	_ending_button.visible = false
	_ending_button.pressed.connect(func(): game.ending.replay())
	pages["registre"].add_child(_ending_button)
	_registre_text = Label.new()
	_registre_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_registre_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_registre_text.add_theme_font_size_override("font_size", 13)
	pages["registre"].add_child(_registre_text)

# Déplace les contenus existants (colonne PROGRESSION, fenêtre de l'arbre, HUD de montée).
func _move_existing(ui_root: Control) -> void:
	# Colonne PROGRESSION : achats rapides et autel d'échange en tête de l'onglet Arbre.
	var upgrade_panel = game.get("upgrade_panel")
	if upgrade_panel is VBoxContainer:
		var old_column: Node = upgrade_panel.get_parent().get_parent()
		for i in range(mini(4, upgrade_panel.get_child_count())):
			# Titre PROGRESSION, bouton « ouvrir l'arbre », rappel de la touche K, ancien choix x1/x5/MAX.
			(upgrade_panel.get_child(i) as CanvasItem).visible = false
			upgrade_panel.get_child(i).set_meta("tablet_hidden", true)
		upgrade_panel.get_parent().remove_child(upgrade_panel)
		pages["arbre"].add_child(upgrade_panel)
		if old_column is CanvasItem:
			(old_column as CanvasItem).visible = false
	# Fenêtre plein écran de l'arbre : ses sections passent dans les onglets.
	var tree_panel = game.get("skill_tree_panel")
	if tree_panel is Control:
		var root: Node = tree_panel.get_child(0).get_child(0)
		var target := ""
		for child in root.get_children():
			if child.has_meta("tablet_page"):
				target = str(child.get_meta("tablet_page"))
			if target == "" or not pages.has(target):
				continue
			root.remove_child(child)
			pages[target].add_child(_reflow(child, target))
		tree_panel.visible = false
	# HUD de montée en bas à gauche ; le but (objectif) devient sa dernière ligne.
	var stats_label = game.get("ui_label")
	if stats_label is Label:
		var stats_panel = stats_label.get_parent().get_parent()
		if stats_panel is Control:
			stats_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
			stats_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
			stats_panel.offset_left = 18.0
			stats_panel.offset_right = 18.0
			stats_panel.offset_top = -56.0
			stats_panel.offset_bottom = -56.0
		var hud = game.get("hud_reveal")
		if hud != null and hud._objective_label is Label:
			var objective: Label = hud._objective_label
			objective.get_parent().remove_child(objective)
			objective.custom_minimum_size = Vector2(300, 0)
			objective.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			objective.add_theme_font_size_override("font_size", 14)
			stats_label.get_parent().add_child(objective)
			stats_label.get_parent().move_child(objective, stats_label.get_index() + 1)
	_compact_stats()
	# Les éléments posés sous l'ancien coin haut ne doivent pas passer sous le bandeau.
	var perf = game.get("performance_label")
	if perf is Control:
		perf.position.y = BAR_HEIGHT + 8.0
	var pause_button = game.get("pause_button")
	if pause_button is Control:
		pause_button.get_parent().remove_child(pause_button)
		pause_button.custom_minimum_size = Vector2(88, 32)
		pause_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.get_child(0).add_child(pause_button)
	var tab = game.get("progression_tab")
	if tab is Control:
		tab.offset_top = BAR_HEIGHT + 8.0
		tab.offset_bottom = BAR_HEIGHT + 40.0

# Hors montée, le bloc du bas garde la jauge d'éclats et le biome, mais sur deux lignes compactes.
func _compact_stats() -> void:
	var bar_node = game.get("fragment_bar")
	if bar_node is ProgressBar and bar_node.get_index() > 0:
		var box: Node = bar_node.get_parent()
		var caption = box.get_child(bar_node.get_index() - 1)
		var row := HBoxContainer.new()
		row.name = "FragmentRow"
		row.add_theme_constant_override("separation", 8)
		box.add_child(row)
		box.move_child(row, bar_node.get_index())
		if caption is Label:
			box.remove_child(caption)
			caption.add_theme_font_size_override("font_size", 11)
			row.add_child(caption)
		box.remove_child(bar_node)
		bar_node.custom_minimum_size = Vector2(80, 8)
		bar_node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar_node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(bar_node)
	var biome = game.get("biome_label")
	var effect = game.get("biome_effect_label")
	if biome is Label and effect is Label:
		biome.add_theme_font_size_override("font_size", 11)
		effect.add_theme_font_size_override("font_size", 11)
		effect.custom_minimum_size = Vector2(280, 0)
		effect.add_theme_color_override("font_color", HelladeUI.LINEN_DIM)

# Les rangées horizontales de l'ancienne fenêtre (1 120 px) se replient en grilles à la largeur
# de la tablette ; les branches de l'arbre s'empilent.
func _reflow(node: Node, page: String) -> Node:
	if not (node is HBoxContainer):
		if node is Label:
			(node as Label).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			(node as Label).custom_minimum_size.x = 0.0
		return node
	var box := node as HBoxContainer
	var replacement: Container
	if page == "arbre" and box.get_child_count() > 2:
		replacement = VBoxContainer.new()
	else:
		var grid := GridContainer.new()
		grid.columns = 2
		replacement = grid
	replacement.name = box.name
	replacement.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	replacement.add_theme_constant_override("separation", 8)
	replacement.add_theme_constant_override("h_separation", 6)
	replacement.add_theme_constant_override("v_separation", 6)
	for child in box.get_children():
		box.remove_child(child)
		if child is Control:
			(child as Control).custom_minimum_size.x = 0.0
			(child as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		replacement.add_child(child)
	box.queue_free()
	return replacement

# Bandeaux et messages centrés : au centre de la scène visible (à gauche de la tablette ouverte).
func _recenter(tablet_open: bool) -> void:
	var center := (1.0 - TABLET_SHARE) * 0.5 if tablet_open else 0.5
	var hud = game.get("hud_reveal")
	var nodes: Array = [game.get("guardian_prompt_label"), game.get("cadence_gauge")]
	if hud != null:
		nodes.append(hud.get("_chant_label"))
	for node in nodes:
		if node is Control and is_instance_valid(node) and absf(node.anchor_left - node.anchor_right) < 0.001:
			node.anchor_left = center
			node.anchor_right = center
	# V16.08 : un seul cartouche à la fois (file dans hud_reveal), au même endroit : centré sous le
	# bandeau des ressources, police 21, une ou deux lignes.
	var banners: Array = [game.get("guardian_banner_label")]
	if hud != null:
		banners.append(hud.get("_banner_label"))
	for banner in banners:
		if banner is Label and is_instance_valid(banner):
			banner.anchor_left = center
			banner.anchor_right = center
			banner.anchor_top = 0.0
			banner.anchor_bottom = 0.0
			banner.offset_left = -BANNER_WIDTH * 0.5
			banner.offset_right = BANNER_WIDTH * 0.5
			banner.offset_top = BAR_HEIGHT + 24.0
			banner.offset_bottom = BAR_HEIGHT + 24.0
			banner.custom_minimum_size = Vector2(BANNER_WIDTH, 0)
			banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
			banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			banner.add_theme_font_size_override("font_size", BANNER_FONT)
	# Les Chants passent sous le cartouche.
	if hud != null and hud.get("_chant_label") is Control:
		hud._chant_label.position.y = BAR_HEIGHT + 104.0
	# L'aide des touches (bas de l'écran) s'arrête au bord de la tablette.
	var hint = game.get("controls_hint_panel")
	if hint is Control and is_instance_valid(hint):
		hint.anchor_right = 1.0 - TABLET_SHARE if tablet_open else 1.0

# --- Onglets et touches -------------------------------------------------------

func open_tab(id: String) -> void:
	if not pages.has(id):
		return
	if not is_open():
		game.progression_collapsed = false
	_show_tab(id)
	apply_reveal()

func _show_tab(id: String) -> void:
	current = id
	for key in pages.keys():
		(pages[key] as CanvasItem).visible = key == id
	for key in tab_buttons.keys():
		(tab_buttons[key] as Button).set_pressed_no_signal(key == id)
	for tab in TABS:
		if str(tab.id) == id:
			title_label.text = str(tab.title)
	_new_tabs.erase(id)
	if tab_buttons.has(id):
		(tab_buttons[id] as Button).modulate = Color.WHITE
	_apply_purchase_modes()
	if id == "registre":
		_refresh_registre()
	if game.has_method("_update_ui"):
		game._update_ui()

func toggle() -> void:
	if game.has_method("_toggle_progression_panel"):
		game._toggle_progression_panel()
	else:
		game.progression_collapsed = not game.progression_collapsed
	apply_reveal()

func is_open() -> bool:
	return not bool(game.progression_collapsed)

func _refresh_registre() -> void:
	if is_instance_valid(_ending_button):
		_ending_button.visible = bool(game.get("own_fall"))
		_ending_button.disabled = not is_instance_valid(game.get("ending")) or not game.ending.can_replay()
		_ending_button.tooltip_text = "Disponible pendant la montée, hors combat de gardien" if _ending_button.disabled else ""
	var hud = game.get("hud_reveal")
	if hud != null and is_instance_valid(_registre_text):
		var head: Array[String] = stats.lines() if stats != null else []
		_registre_text.text = "\n".join(head) + "\n\n" + hud.registre_text()

func toggle_number_format() -> void:
	Progression.scientific_numbers = not Progression.scientific_numbers
	_update_numbers_button()
	_refresh_registre()
	if game.has_method("_update_ui"):
		game._update_ui()

func _update_numbers_button() -> void:
	if is_instance_valid(_numbers_button):
		_numbers_button.text = "Nombres : %s  (cliquer pour %s)" % (["1.17e6", "1.17 M"] if Progression.scientific_numbers else ["1.17 M", "1.17e6"])

func _input(event: InputEvent) -> void:
	if game == null or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var tutorial = game.get("tutorial_panel")
	if (is_instance_valid(tutorial) and tutorial.visible) or bool(game.game_paused):
		return
	var hud = game.get("hud_reveal")
	if hud != null and not hud.is_revealed("progression"):
		return
	if event.keycode == KEY_TAB:
		toggle()
		get_viewport().set_input_as_handled()
		return
	for tab in TABS:
		if event.keycode == int(tab.key) and tab_revealed(str(tab.id)):
			if is_open() and current == str(tab.id):
				toggle()
			else:
				open_tab(str(tab.id))
			get_viewport().set_input_as_handled()
			return

# Appelé par hud_reveal._apply_reveal à la place de l'ancienne colonne.
func apply_reveal() -> void:
	var hud = game.get("hud_reveal")
	var revealed: bool = hud == null or hud.is_revealed("progression")
	panel.visible = revealed and is_open()
	_recenter(panel.visible)
	var tab = game.get("progression_tab")
	if tab is CanvasItem:
		(tab as CanvasItem).visible = revealed and not is_open()
	_apply_tab_reveal()
	bar.visible = hud == null or hud.is_revealed("faith")
	for key in _bar_labels.keys():
		var label: Label = _bar_labels[key]
		label.visible = _bar_visible(str(key))

# Onglets visibles ; un onglet apparu en cours de partie porte une marque jusqu'à sa 1re ouverture.
func _apply_tab_reveal() -> void:
	# Au chargement (premières images), rien n'est « nouveau » : seuls les onglets apparus en jouant sont marqués.
	var first := _known_tabs.is_empty() or Engine.get_process_frames() - _setup_frame < 30
	for id in tab_buttons.keys():
		var button := tab_buttons[id] as Button
		var shown := tab_revealed(str(id))
		button.visible = shown
		if not shown:
			continue
		if not _known_tabs.has(id):
			_known_tabs[id] = true
			if not first:
				_new_tabs[id] = true
		button.modulate = HelladeUI.GOLD if _new_tabs.has(id) else Color.WHITE
	if not tab_revealed(current):
		_show_tab("arbre")
	_apply_purchase_modes()

func _apply_purchase_modes() -> void:
	var modes := panel.find_child("PurchaseModes", true, false) if is_instance_valid(panel) else null
	if modes is CanvasItem:
		var hud = game.get("hud_reveal")
		(modes as CanvasItem).visible = current == "arbre" and (hud == null or hud.is_revealed("purchase_bulk"))

func is_new_tab(id: String) -> bool:
	return _new_tabs.has(id)

func _process(delta: float) -> void:
	if game == null:
		return
	_refresh -= delta
	if _refresh > 0.0:
		return
	_refresh = 0.25
	for key in _bar_labels.keys():
		var label: Label = _bar_labels[key]
		if label.visible:
			label.text = bar_text(str(key))
	_registre_refresh -= 0.25
	if is_open() and current == "registre" and _registre_refresh <= 0.0:
		_registre_refresh = 1.0
		_refresh_registre()

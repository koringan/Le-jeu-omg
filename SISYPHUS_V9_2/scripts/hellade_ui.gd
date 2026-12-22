extends RefCounted

# Interface « figures noires » (DA « Une journée d'Hellade », lot 8).
# Comme sur un vase attique : fond noir chaud translucide, texte couleur lin,
# accents terre cuite et or divin, une fine frise de méandres pour séparer.
# Pas d'ombre portée ni de dégradé vif. Titres en Cinzel, texte en Source Sans 3
# (polices OFL, créditées dans assets/CREDITS.md).
#
# V15.92 : moins générique, plus « vase » : les panneaux ont le cadre d'un panneau
# réservé de céramique (filet noir, bande de terre cuite, filet noir, ligne incisée),
# les titres sont en lettres de terre cuite sur une frise de méandres noirs sur
# fond de terre cuite, les bandeaux des dieux sont des cartouches de terre cuite
# écrits au vernis noir, et un bouton survolé se « réserve » en terre cuite.
#
# build_theme() fournit le thème de tout le HUD. skin() repasse sur les nœuds
# déjà construits (titres, bandeaux, panneaux à style propre) et suit ceux qui
# arrivent ensuite, pour ne presque rien toucher dans main.gd.

const INK := Color(0.118, 0.090, 0.071, 0.80) # #1E1712 à 80 %
const INK_DEEP := Color(0.082, 0.062, 0.048, 0.90)
const LINEN := Color("e6dcc6")
const LINEN_DIM := Color("b9ab92")
const TERRACOTTA := Color("a0472e")
const GOLD := Color("f2c14e")
const TITLE_GOLD := Color("ead09a")
const BRONZE := Color("8c6a3f")
## V15.92 : vernis noir, terre cuite réservée, incision.
const GLAZE := Color("140d09")
const RESERVE := Color("b25a3a")
const RESERVE_DEEP := Color("8f4229")
const RESERVE_LIGHT := Color("dc966a")
const INCISE := Color("d9a86e")

const BODY_FONT_PATH := "res://assets/fonts/SourceSans3-Variable.ttf"
const TITLE_FONT_PATH := "res://assets/fonts/Cinzel-Variable.ttf"

static var _fonts := {}
static var _textures := {}
static var _root: Control

static func body_font(weight: int = 500) -> Font:
	return _font(BODY_FONT_PATH, weight)

static func title_font(weight: int = 600) -> Font:
	return _font(TITLE_FONT_PATH, weight)

static func _font(path: String, weight: int) -> Font:
	var key := "%s:%d" % [path, weight]
	if _fonts.has(key):
		return _fonts[key]
	var result: Font = null
	if ResourceLoader.exists(path):
		var base := load(path) as Font
		if base != null:
			var variation := FontVariation.new()
			variation.base_font = base
			# Axe de graisse des polices variables, par son étiquette OpenType.
			var wght_tag := TextServerManager.get_primary_interface().name_to_tag("wght")
			variation.variation_opentype = {wght_tag: weight}
			result = variation
	_fonts[key] = result
	return result

# --- Frise de méandres -------------------------------------------------------

# Clé grecque courante : une période de 11 px sur 10, trait de 1 px, jours de 2 px.
const MEANDER_W := 11
const MEANDER_H := 10

static func _meander_image(color: Color, top_padding: int, ground: Color = Color(0, 0, 0, 0)) -> Image:
	var image := Image.create(MEANDER_W, MEANDER_H + top_padding, false, Image.FORMAT_RGBA8)
	image.fill(Color(color.r, color.g, color.b, 0.0))
	# V15.92 : bande de terre cuite sous la frise, comme l'épaule d'une amphore.
	if ground.a > 0.0:
		for y in range(top_padding, MEANDER_H + top_padding):
			for x in range(MEANDER_W):
				image.set_pixel(x, y, ground)
	var dots: Array[Vector2i] = []
	for x in range(MEANDER_W):
		dots.append(Vector2i(x, 9)) # ligne de sol
	for y in range(10):
		dots.append(Vector2i(1, y)) # montant
	for x in range(1, 10):
		dots.append(Vector2i(x, 0)) # linteau
	for y in range(7):
		dots.append(Vector2i(9, y)) # retour
	for x in range(4, 10):
		dots.append(Vector2i(x, 6))
	for y in range(3, 7):
		dots.append(Vector2i(4, y)) # crochet intérieur
	for x in range(4, 7):
		dots.append(Vector2i(x, 3))
	for dot in dots:
		image.set_pixel(dot.x, dot.y + top_padding, color)
	return image

static func _meander_texture(color: Color, top_padding: int, ground: Color = Color(0, 0, 0, 0)) -> Texture2D:
	var key := "%s:%d:%s" % [color.to_html(), top_padding, ground.to_html()]
	if not _textures.has(key):
		_textures[key] = ImageTexture.create_from_image(_meander_image(color, top_padding, ground))
	return _textures[key]

# Séparateur : la frise seule, répétée sur la largeur.
static func meander_separator(color: Color = Color(GLAZE, 0.95), ground: Color = Color(RESERVE, 0.78)) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = _meander_texture(color, 0, ground)
	style.texture_margin_top = 5.0
	style.texture_margin_bottom = 5.0
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	return style

# Titre : texte au-dessus, frise sous toute la largeur du titre.
static func title_underline(color: Color = Color(GLAZE, 0.95), ground: Color = Color(RESERVE, 0.86)) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = _meander_texture(color, 1, ground)
	style.texture_margin_bottom = float(MEANDER_H)
	style.texture_margin_top = 0.0
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	style.content_margin_top = 0.0
	style.content_margin_bottom = float(MEANDER_H) + 5.0
	style.content_margin_left = 0.0
	style.content_margin_right = 0.0
	return style

# --- Styles ------------------------------------------------------------------

## V15.92 : cadre de panneau réservé (9 tranches). De l'extérieur vers l'intérieur :
## filet de vernis, bande de terre cuite, filet de vernis, fond, ligne incisée.
const FRAME_SIZE := 24
const FRAME_MARGIN := 8

static func _frame_image(fill: Color) -> Image:
	var image := Image.create(FRAME_SIZE, FRAME_SIZE, false, Image.FORMAT_RGBA8)
	for y in FRAME_SIZE:
		for x in FRAME_SIZE:
			var d := mini(mini(x, y), mini(FRAME_SIZE - 1 - x, FRAME_SIZE - 1 - y))
			var c := fill
			if d == 0 or d == 3:
				c = Color(GLAZE, maxf(fill.a, 0.9))
			elif d <= 2:
				c = Color(RESERVE, 0.92)
			elif d == 5:
				c = Color(fill, 1.0).blend(Color(INCISE, 0.32))
				c.a = fill.a
			image.set_pixel(x, y, c)
	# Points de terre cuite dans les angles, comme les rosettes d'un vase.
	for corner in [Vector2i(6, 6), Vector2i(FRAME_SIZE - 8, 6), Vector2i(6, FRAME_SIZE - 8), Vector2i(FRAME_SIZE - 8, FRAME_SIZE - 8)]:
		for dy in 2:
			for dx in 2:
				image.set_pixel(corner.x + dx, corner.y + dy, Color(RESERVE, 0.85))
	return image

static func frame_style(fill: Color = INK) -> StyleBoxTexture:
	var key := "frame:%s" % fill.to_html()
	if not _textures.has(key):
		_textures[key] = ImageTexture.create_from_image(_frame_image(fill))
	var style := StyleBoxTexture.new()
	style.texture = _textures[key]
	style.set_texture_margin_all(float(FRAME_MARGIN))
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_STRETCH
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 13.0
	style.content_margin_bottom = 14.0
	style.set_meta("hellade", true)
	return style

## Bouton survolé ou carte d'arbre achetable : panneau réservé en terre cuite.
static func reserve_style(fill: Color = RESERVE) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = GLAZE
	style.set_border_width_all(2)
	style.set_corner_radius_all(1)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 7.0
	style.content_margin_bottom = 7.0
	style.anti_aliasing = false
	return style

static func panel_style(fill: Color = INK, border: Color = Color(BRONZE, 0.75)) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 11.0
	style.content_margin_bottom = 12.0
	style.anti_aliasing = false
	return style

# Garde la teinte voulue par l'appelant (bouton de Fatalité rouge, etc.) mais
# l'assombrit vers l'encre et ramène l'angle à celui d'une plaque peinte.
static func button_style(fill: Color, outline: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	var warm_fill := fill.lerp(Color(INK_DEEP, fill.a), 0.35)
	style.bg_color = Color(warm_fill, maxf(0.82, fill.a))
	style.border_color = outline
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 7.0
	style.content_margin_bottom = 7.0
	style.anti_aliasing = false
	return style

static func banner_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(RESERVE, 0.93)
	style.border_color = Color(GLAZE, 0.95)
	style.border_width_top = 3
	style.border_width_bottom = 3
	style.border_width_left = 2
	style.border_width_right = 2
	style.expand_margin_left = 22.0
	style.expand_margin_right = 22.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 9.0
	style.anti_aliasing = false
	return style

static func plaque_style(alpha: float = 0.74) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(INK_DEEP, alpha)
	style.set_corner_radius_all(1)
	style.border_color = Color(RESERVE, minf(1.0, alpha + 0.15))
	style.border_width_left = 3
	style.border_width_right = 3
	style.content_margin_left = 12.0
	style.content_margin_right = 12.0
	style.content_margin_top = 3.0
	style.content_margin_bottom = 4.0
	style.anti_aliasing = false
	return style

static func _bar_style(fill: Color, border: Color = Color(0, 0, 0, 0)) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(1)
	if border.a > 0.0:
		style.border_color = border
		style.set_border_width_all(1)
	style.anti_aliasing = false
	return style

static func build_theme() -> Theme:
	var theme := Theme.new()
	var body := body_font()
	if body != null:
		theme.default_font = body
	theme.default_font_size = 15
	var panel := frame_style()
	theme.set_stylebox("panel", "PanelContainer", panel)
	theme.set_stylebox("panel", "Panel", panel)
	theme.set_stylebox("panel", "PopupPanel", panel_style(INK_DEEP))
	theme.set_stylebox("panel", "TooltipPanel", panel_style(INK_DEEP))
	theme.set_color("font_color", "TooltipLabel", LINEN)

	for type in ["Button", "OptionButton"]:
		theme.set_stylebox("normal", type, button_style(Color("2a1c14"), Color(RESERVE, 0.95)))
		theme.set_stylebox("hover", type, reserve_style())
		theme.set_stylebox("pressed", type, reserve_style(RESERVE_DEEP))
		theme.set_stylebox("disabled", type, button_style(Color("1b130e"), Color("4b3a2e")))
		theme.set_stylebox("focus", type, StyleBoxEmpty.new())
		theme.set_color("font_color", type, LINEN)
		theme.set_color("font_hover_color", type, GLAZE)
		theme.set_color("font_pressed_color", type, Color("f3e3c8"))
		theme.set_color("font_focus_color", type, LINEN)
		theme.set_color("font_disabled_color", type, Color("8f8371"))
		theme.set_constant("outline_size", type, 0)
	theme.set_stylebox("panel", "PopupMenu", panel_style(INK_DEEP))
	theme.set_stylebox("hover", "PopupMenu", _bar_style(Color(TERRACOTTA, 0.55)))
	theme.set_color("font_color", "PopupMenu", LINEN)
	theme.set_color("font_hover_color", "PopupMenu", Color("f6ecd6"))

	theme.set_color("font_color", "Label", LINEN)
	theme.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0))
	theme.set_color("font_outline_color", "Label", Color(INK_DEEP, 1.0))
	theme.set_constant("line_spacing", "Label", 1)

	theme.set_stylebox("background", "ProgressBar", _bar_style(Color(GLAZE, 0.92), Color(RESERVE, 0.7)))
	theme.set_stylebox("fill", "ProgressBar", _bar_style(Color("c9733f")))
	theme.set_color("font_color", "ProgressBar", LINEN)
	theme.set_color("font_outline_color", "ProgressBar", Color(INK_DEEP, 1.0))
	theme.set_constant("outline_size", "ProgressBar", 3)
	theme.set_font_size("font_size", "ProgressBar", 13)

	theme.set_stylebox("separator", "HSeparator", meander_separator())
	theme.set_constant("separation", "HSeparator", 12)

	var grabber := _bar_style(Color(BRONZE, 0.85))
	var grabber_hot := _bar_style(Color(GOLD, 0.85))
	var track := _bar_style(Color(0.05, 0.04, 0.03, 0.55))
	for type in ["VScrollBar", "HScrollBar"]:
		theme.set_stylebox("scroll", type, track)
		theme.set_stylebox("grabber", type, grabber)
		theme.set_stylebox("grabber_highlight", type, grabber_hot)
		theme.set_stylebox("grabber_pressed", type, grabber_hot)

	# Variantes : titre de panneau (Cinzel + frise) et bandeau des dieux.
	theme.set_type_variation("HelladeTitle", "Label")
	var title := title_font()
	if title != null:
		theme.set_font("font", "HelladeTitle", title)
	theme.set_color("font_color", "HelladeTitle", RESERVE_LIGHT)
	theme.set_stylebox("normal", "HelladeTitle", title_underline())
	theme.set_type_variation("HelladeBanner", "Label")
	if title != null:
		theme.set_font("font", "HelladeBanner", title)
	theme.set_color("font_color", "HelladeBanner", GLAZE)
	theme.set_stylebox("normal", "HelladeBanner", banner_style())
	return theme

# --- Habillage des nœuds existants ---------------------------------------------

# Un titre : un Label de 16 px ou plus, déjà écrit au moment où il entre dans
# l'arbre, posé dans un panneau. Les chiffres flottants et les compteurs
# (écrits plus tard) ne sont pas concernés.
static func is_panel_title(label: Label) -> bool:
	if label.theme_type_variation != &"" or label.has_meta("hellade_plain"):
		return false
	if label.text.strip_edges() == "" or "\n" in label.text:
		return false
	if not label.has_theme_font_size_override("font_size"):
		return false
	if label.get_theme_font_size("font_size") < 16:
		return false
	var parent := label.get_parent()
	while parent != null:
		if parent is PanelContainer or parent is Panel:
			return true
		if parent is CanvasLayer:
			return false
		parent = parent.get_parent()
	return false

static func style_title(label: Label) -> void:
	label.theme_type_variation = &"HelladeTitle"
	# Cinzel est haute : on retire 2 px pour garder la même emprise.
	var size := label.get_theme_font_size("font_size")
	label.add_theme_font_size_override("font_size", maxi(15, size - 2))
	label.remove_theme_color_override("font_shadow_color")

static func style_banner(label: Label, size: int = -1) -> void:
	if not is_instance_valid(label):
		return
	label.theme_type_variation = &"HelladeBanner"
	label.remove_theme_color_override("font_shadow_color")
	label.remove_theme_color_override("font_color")
	label.remove_theme_constant_override("shadow_offset_x")
	label.remove_theme_constant_override("shadow_offset_y")
	label.remove_theme_constant_override("outline_size")
	if size > 0:
		label.add_theme_font_size_override("font_size", size)

static func style_plaque(label: Label, alpha: float = 0.74) -> void:
	if not is_instance_valid(label):
		return
	label.add_theme_stylebox_override("normal", plaque_style(alpha))
	label.remove_theme_color_override("font_shadow_color")
	label.remove_theme_constant_override("shadow_offset_x")
	label.remove_theme_constant_override("shadow_offset_y")
	label.remove_theme_constant_override("outline_size")

static func _restyle(node: Node) -> void:
	if node is Label:
		var label := node as Label
		if is_panel_title(label):
			style_title(label)
		else:
			label.remove_theme_color_override("font_shadow_color")
	elif node is PanelContainer:
		# Panneaux qui avaient leur propre fond bleuté ou arrondi : on les ramène
		# à l'encre chaude en gardant leur liseré.
		var panel := node as PanelContainer
		# Grandes fenêtres (tutoriel, arbre, Registre, pause) : encre plus dense
		# pour que les panneaux du HUD ne se lisent pas au travers.
		if not panel.has_theme_stylebox_override("panel") and panel.custom_minimum_size.x >= 560.0:
			var modal := frame_style(Color(INK_DEEP, 0.95))
			modal.content_margin_left = 20.0
			modal.content_margin_right = 20.0
			modal.content_margin_top = 16.0
			modal.content_margin_bottom = 16.0
			panel.add_theme_stylebox_override("panel", modal)
		elif panel.has_theme_stylebox_override("panel"):
			var old := panel.get_theme_stylebox("panel") as StyleBoxFlat
			if old != null and not old.has_meta("hellade"):
				var style := panel_style(Color(INK, maxf(old.bg_color.a, 0.6)), Color(old.border_color, minf(old.border_color.a, 0.85)))
				style.content_margin_left = old.content_margin_left
				style.content_margin_right = old.content_margin_right
				style.content_margin_top = old.content_margin_top
				style.content_margin_bottom = old.content_margin_bottom
				if old.border_width_left == 0 and old.border_width_top == 0:
					style.set_border_width_all(0)
				style.set_meta("hellade", true)
				panel.add_theme_stylebox_override("panel", style)

static func _restyle_tree(node: Node) -> void:
	_restyle(node)
	for child in node.get_children():
		_restyle_tree(child)

# Passe sur tout le HUD construit, puis suit les nœuds ajoutés plus tard
# (arbre de compétences, boutons d'achat reconstruits, panneaux d'événements).
static func skin(ui_root: Control, game: Node) -> void:
	if not is_instance_valid(ui_root):
		return
	_add_stats_title(game)
	_restyle_tree(ui_root)
	_root = ui_root
	var tree := ui_root.get_tree()
	if tree != null and not tree.has_meta("hellade_ui_hook"):
		tree.set_meta("hellade_ui_hook", true)
		tree.node_added.connect(func(node: Node) -> void:
			if (node is Label or node is PanelContainer) and is_instance_valid(_root) and _root.is_ancestor_of(node):
				_restyle(node))
	var event_title = game.get("event_title")
	if event_title is Label:
		event_title.theme_type_variation = &"HelladeTitle"
	style_banner(game.get("guardian_banner_label"), 24)
	var hud = game.get("hud_reveal")
	if hud != null:
		style_banner(hud.get("_banner_label"), 30)
		var objective = hud.get("_objective_label")
		if objective is Label:
			style_plaque(objective, 0.72)
	# Ligne d'état des rites : souvent vide, donc un liseré d'encre plutôt qu'une plaque.
	var rites = game.get("rites")
	if rites != null:
		var status = rites.get("_status_label")
		if status is Label:
			status.remove_theme_color_override("font_shadow_color")
			status.add_theme_constant_override("outline_size", 4)
			status.add_theme_color_override("font_outline_color", Color(INK_DEEP, 0.85))
	_back_cadence_gauge(game)

# La jauge de cadence (centre bas) repose sur une plaque d'encre : plus de
# texte nu sur la 3D. Le fond de la jauge passe à l'encre, l'aiguille au lin.
static func _back_cadence_gauge(game: Node) -> void:
	var gauge = game.get("cadence_gauge")
	if not (gauge is Control) or gauge.has_node("HelladePlaque"):
		return
	var width := float(game.get("cadence_gauge_width")) if game.get("cadence_gauge_width") != null else 320.0
	var plaque := Panel.new()
	plaque.name = "HelladePlaque"
	plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plaque.position = Vector2(-44.0, -5.0)
	plaque.size = Vector2(width + 88.0, 47.0)
	plaque.add_theme_stylebox_override("panel", plaque_style(0.62))
	gauge.add_child(plaque)
	gauge.move_child(plaque, 0)
	for child in gauge.get_children():
		if child is ColorRect and child != game.get("cadence_window_rect"):
			if child == game.get("cadence_needle"):
				child.color = Color(LINEN, 0.95)
			else:
				child.color = Color(0.05, 0.035, 0.028, 0.85)
	var cadence = game.get("cadence_label")
	if cadence is Label:
		cadence.add_theme_constant_override("outline_size", 4)
		cadence.add_theme_color_override("font_outline_color", Color(INK_DEEP, 0.8))

# Le panneau de gauche reçoit son titre « SISYPHE » sur frise, comme sur l'image
# de référence ; le texte des statistiques commence à la ligne suivante.
static func _add_stats_title(game: Node) -> void:
	var stats_label = game.get("ui_label")
	if not (stats_label is Label) or not is_instance_valid(stats_label):
		return
	var box: Node = stats_label.get_parent()
	if box == null or box.has_node("HelladeStatsTitle"):
		return
	var title := Label.new()
	title.name = "HelladeStatsTitle"
	title.text = "SISYPHE"
	title.theme_type_variation = &"HelladeTitle"
	title.add_theme_font_size_override("font_size", 17)
	box.add_child(title)
	box.move_child(title, stats_label.get_index())

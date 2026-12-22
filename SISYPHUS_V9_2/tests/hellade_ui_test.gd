extends SceneTree

# Test headless (V15.92) : l'interface « vase attique » (scripts/hellade_ui.gd).
# Cadres réservés (vernis, terre cuite, incision) en StyleBoxTexture, titres en terre
# cuite sur frise de méandres noirs sur fond de terre cuite, cartouches des dieux en
# terre cuite écrits au vernis, boutons qui se réservent au survol. On vérifie le
# thème, la lisibilité (contraste) et qu'en jeu les grandes fenêtres prennent le cadre.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/hellade_ui_test.gd

const HelladeUI = preload("res://scripts/hellade_ui.gd")
const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]

var failures: Array[String] = []
var game
var f := 0
var stashed := {}

func _process(_delta: float) -> bool:
	f += 1
	if f == 1:
		_check_theme()
		_stash_player_saves()
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
	if f == 20:
		var tutorial := game.tutorial_panel as PanelContainer
		_expect(tutorial != null, "la fenêtre des premiers pas existe")
		if tutorial != null:
			var style := tutorial.get_theme_stylebox("panel")
			_expect(style is StyleBoxTexture and style.has_meta("hellade"), "la grande fenêtre prend le cadre réservé (%s)" % style)
		var title := game.find_child("HelladeStatsTitle", true, false) as Label
		_expect(title != null and title.theme_type_variation == &"HelladeTitle", "le panneau de gauche garde son titre SISYPHE sur frise")
	if f == 24:
		_restore_player_saves()
		if failures.is_empty():
			print("HELLADE_UI_TEST_OK")
			quit(0)
		else:
			for failure in failures:
				printerr("HELLADE_UI_TEST_FAIL: " + failure)
			quit(1)
	return false

func _check_theme() -> void:
	var theme: Theme = HelladeUI.build_theme()
	var panel := theme.get_stylebox("panel", "PanelContainer")
	_expect(panel is StyleBoxTexture, "les panneaux ont un cadre texturé")
	if panel is StyleBoxTexture:
		var image: Image = (panel as StyleBoxTexture).texture.get_image()
		_expect(_near(image.get_pixel(1, 12), Color(HelladeUI.RESERVE, 0.92)), "bande de terre cuite dans le cadre")
		_expect(image.get_pixel(0, 12).r < 0.1, "filet de vernis au bord du cadre")
		_expect((panel as StyleBoxTexture).texture_margin_left == float(HelladeUI.FRAME_MARGIN), "cadre en 9 tranches")
	var title_style := theme.get_stylebox("normal", "HelladeTitle") as StyleBoxTexture
	_expect(title_style != null, "titre sur frise")
	if title_style != null:
		var frieze: Image = title_style.texture.get_image()
		var ground := 0
		var lines := 0
		for y in range(1, frieze.get_height()):
			for x in frieze.get_width():
				var c := frieze.get_pixel(x, y)
				if _near(c, Color(HelladeUI.RESERVE, 0.86)):
					ground += 1
				elif c.r < 0.12 and c.a > 0.9:
					lines += 1
		_expect(ground > 20 and lines > 20, "méandre noir sur fond de terre cuite (%d / %d)" % [lines, ground])
	var ink := Color(HelladeUI.INK_DEEP, 1.0)
	_expect(_contrast(theme.get_color("font_color", "HelladeTitle"), ink) >= 4.5, "titres lisibles sur le vernis")
	var banner := theme.get_stylebox("normal", "HelladeBanner") as StyleBoxFlat
	_expect(banner != null and _contrast(theme.get_color("font_color", "HelladeBanner"), Color(banner.bg_color, 1.0)) >= 3.0, "cartouches des dieux lisibles")
	var hover := theme.get_stylebox("hover", "Button") as StyleBoxFlat
	_expect(hover != null and hover.bg_color.is_equal_approx(HelladeUI.RESERVE), "bouton survolé en terre cuite")
	if hover != null:
		_expect(_contrast(theme.get_color("font_hover_color", "Button"), hover.bg_color) >= 3.0, "texte du bouton survolé lisible")
	var normal := theme.get_stylebox("normal", "Button") as StyleBoxFlat
	_expect(normal != null and _contrast(theme.get_color("font_color", "Button"), Color(normal.bg_color, 1.0)) >= 7.0, "texte des boutons lisible")

# Images en RGBA8 : un écart d'un quantum par canal.
static func _near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) < 0.01 and absf(a.g - b.g) < 0.01 and absf(a.b - b.b) < 0.01 and absf(a.a - b.a) < 0.01

static func _luminance(c: Color) -> float:
	var l := c.srgb_to_linear()
	return 0.2126 * l.r + 0.7152 * l.g + 0.0722 * l.b

static func _contrast(a: Color, b: Color) -> float:
	var la := _luminance(a)
	var lb := _luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)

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

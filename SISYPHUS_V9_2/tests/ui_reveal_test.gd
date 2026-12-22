extends SceneTree

# Test headless de l'apparition progressive de l'interface PC (audit des 30 premières minutes) :
# partie neuve à 10 de Foi = un seul onglet (Arbre), la Foi seule dans le bandeau, aucune case
# vide dans la barre d'outils ; puis chaque élément apparaît quand il sert.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/ui_reveal_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]

var failures: Array[String] = []
var stashed := {}
var game
var frame := 0

func _initialize() -> void:
	for path in SAVE_FILES:
		if FileAccess.file_exists(path):
			stashed[path] = FileAccess.get_file_as_bytes(path)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	if is_instance_valid(game.tutorial_panel):
		game.tutorial_panel.visible = false

func _process(_delta: float) -> bool:
	frame += 1
	match frame:
		40:
			game.effort = 10.0
			game.distance_m = 120.0
			game.stone_fragments = 1
			game.hud_reveal._apply_reveal()
			_check_fresh()
			# Premier sommet : bandeau complet, Forge ; pas encore de gardien annoncé (Atlas au 6e).
			game.summit_count = 1
			game.distance_m = 600.0
			game.hud_reveal._apply_reveal()
			var tablet = game.hud_reveal.tablet
			_expect(_bar("record") and _bar("summit") and _bar("fragments") and _bar("revolt"), "au 1er sommet : record, sommet, éclats et Révolte dans le bandeau")
			_expect(not _bar("next"), "au 1er sommet, Atlas (6e sommet) n'est pas encore annoncé")
			_expect(tablet.tab_buttons.forge.visible and tablet.is_new_tab("forge"), "la Forge apparaît au 1er sommet, marquée « nouveau »")
			_expect(not tablet.tab_buttons.registre.visible, "le Registre attend le 2e sommet")
			tablet.open_tab("forge")
			_expect(not tablet.is_new_tab("forge"), "ouvrir l'onglet retire la marque")
			tablet.open_tab("arbre")
			_expect(not _purchase_modes_visible(), "×10/×100/Max cachés avant le 3e sommet")
			game.revolt = 6
			game.summit_count = 4
			game.hud_reveal._apply_reveal()
			_expect(tablet.tab_buttons.fates.visible, "les Fatalités apparaissent avec la 1re Révolte")
			_expect(tablet.tab_buttons.registre.visible, "le Registre est là au 2e sommet")
			_expect(_purchase_modes_visible(), "×10/×100/Max au 3e sommet")
			_expect(_bar("next"), "Atlas est annoncé deux sommets avant sa porte (4e sommet)")
			_expect(not tablet.tab_buttons.fideles.visible, "pas d'onglet Fidèles avant les Témoins")
			game.upgrade_levels["temoins"] = 1
			game.hud_reveal._apply_reveal()
			_expect(tablet.tab_buttons.fideles.visible, "l'onglet Fidèles apparaît au 1er rang de Témoins")
			# Barre d'outils : une case par outil forgé, rien d'autre.
			game.tools["pieds"] = 1
			var bar = game.find_child("ToolBar", true, false)
			bar._refresh = 0.0
			bar._process(0.0)
			# Chantier libre : les outils se prennent en main au chantier, plus de case 1-4 en montée.
			_expect(_visible_slots(bar).is_empty(), "outil forgé : aucune case de geste 1-4 (%s)" % str(_visible_slots(bar)))
		60:
			_finish()
			return true
	return false

func _check_fresh() -> void:
	var tablet = game.hud_reveal.tablet
	_expect(tablet != null, "la tablette doit exister")
	var shown := []
	for id in tablet.tab_buttons.keys():
		if (tablet.tab_buttons[id] as Control).visible:
			shown.append(str(id))
	_expect(shown == ["arbre"], "partie neuve à 10 de Foi : un seul onglet, l'Arbre (%s)" % str(shown))
	var labels := []
	for key in tablet._bar_labels.keys():
		if (tablet._bar_labels[key] as Control).visible:
			labels.append(str(key))
	_expect(labels == ["faith"], "partie neuve : la Foi seule dans le bandeau (%s)" % str(labels))
	_expect(not _purchase_modes_visible(), "partie neuve : pas d'achat ×10/×100/Max")
	var bar = game.find_child("ToolBar", true, false)
	bar._refresh = 0.0
	bar._process(0.0)
	_expect(not bar.visible and _visible_slots(bar).is_empty(), "partie neuve : aucune case dans la barre d'outils")
	# Touche d'un onglet caché : rien ne s'ouvre.
	var key := InputEventKey.new()
	key.keycode = KEY_F
	key.pressed = true
	tablet._input(key)
	_expect(tablet.current == "arbre", "F ne doit pas ouvrir une Forge encore cachée")

func _bar(key: String) -> bool:
	return (game.hud_reveal.tablet._bar_labels[key] as Control).visible

func _purchase_modes_visible() -> bool:
	var modes = game.hud_reveal.tablet.panel.find_child("PurchaseModes", true, false)
	return modes != null and modes.visible

func _visible_slots(bar) -> Array:
	var out := []
	for id in bar.slots.keys():
		if (bar.slots[id] as Control).visible:
			out.append(str(id))
	return out

func _finish() -> void:
	if is_instance_valid(game):
		game.queue_free()
	for path in SAVE_FILES:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for path in stashed.keys():
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file:
			file.store_buffer(stashed[path])
			file.close()
	if failures.is_empty():
		print("UI_REVEAL_TEST_OK")
		quit(0)
	else:
		for failure in failures:
			printerr("UI_REVEAL_TEST_FAIL: " + failure)
		quit(1)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

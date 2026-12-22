extends SceneTree
# V16.21 — Stabilisation de l'interface PC (tablette, stats_book, achats) : partie neuve puis anciennes
# sauvegardes ; Tab et onglets enchaînés, achats ×100 et Max sur tout l'arbre, fenêtre 1600×900 puis 21:9.
# Le test échoue sur toute erreur de script (relevée par la CI) ou toute incohérence de la tablette.
const Progression = preload("res://scripts/progression.gd")
const SAVE := "user://sisyphus_save.json"
const SAVE_FILES := ["user://sisyphus_save.json", "user://sisyphus_save.json.bak", "user://sisyphus_save.json.tmp"]
var failures: Array[String] = []
var stashed := {}

func _expect(ok: bool, msg: String) -> void:
	if not ok:
		failures.append(msg)

func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _initialize() -> void:
	for p in SAVE_FILES:
		if FileAccess.file_exists(p):
			stashed[p] = FileAccess.get_file_as_bytes(p)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	await _run("partie neuve", "")
	var dir := DirAccess.open("res://tests/fixtures")
	if dir != null:
		for f in dir.get_files():
			if f.ends_with(".json"):
				await _run(f, "res://tests/fixtures/" + f)
	for p in SAVE_FILES:
		if FileAccess.file_exists(p): DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	for p in stashed.keys():
		var fw := FileAccess.open(p, FileAccess.WRITE)
		if fw: fw.store_buffer(stashed[p])
	if failures.is_empty():
		print("UI_STRESS_TEST_OK")
	else:
		for f in failures:
			print("UI_STRESS_TEST_FAIL: ", f)
	quit(0 if failures.is_empty() else 1)

func _run(tag: String, fixture: String) -> void:
	for p in SAVE_FILES:
		if FileAccess.file_exists(p): DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	if fixture != "":
		var fw := FileAccess.open(SAVE, FileAccess.WRITE)
		fw.store_string(FileAccess.get_file_as_string(fixture))
		fw.close()
	root.size = Vector2i(1600, 900)
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await _frames(10)
	game.tutorial_panel.visible = false
	if game.event_panel.visible: game.event_panel.visible = false
	var tablet = game.hud_reveal.tablet
	_expect(tablet != null, tag + " : pas de tablette")
	if tablet == null:
		game.queue_free()
		return
	game.effort = maxf(float(game.effort), 1.0e15)
	game.stone_fragments = maxi(int(game.stone_fragments), 100000)
	game.summit_count = maxi(int(game.summit_count), 20)
	Progression.summits_reached = int(game.summit_count)
	await _frames(20)
	# Onglets, Tab et outils actifs (1-4, E) enchaînés, au clavier.
	var keys := [KEY_K, KEY_F, KEY_C, KEY_T, KEY_I, KEY_TAB, KEY_TAB, KEY_I, KEY_I, KEY_F, KEY_K, KEY_TAB, KEY_C, KEY_T, KEY_1, KEY_2, KEY_3, KEY_4, KEY_E]
	for code in keys:
		_key(code)
		await _frames(2)
	_expect(tablet.panel.visible == tablet.is_open(), tag + " : visibilité de la tablette incohérente")
	_expect(not game.bracing, tag + " : C ne doit pas caler")
	# Achats ×100 puis Max sur tout l'arbre, et clics sur les boutons d'achat de la tablette.
	for mode in ["hundred", "ten", "max", "one"]:
		game._set_upgrade_purchase_mode(mode)
		_expect(game.upgrade_purchase_mode == mode, tag + " : mode %s refusé" % mode)
		for key in Progression.NODES.keys():
			game._buy_upgrade(str(key))
		await _frames(2)
	for b in game.quick_button_refs.values():
		if is_instance_valid(b): (b as Button).emit_signal("pressed")
	for b in game.upgrade_button_refs.values():
		if is_instance_valid(b): (b as Button).emit_signal("pressed")
	for b in game.forge_button_refs.values():
		if is_instance_valid(b): (b as Button).emit_signal("pressed")
	for b in game.construction_button_refs.values():
		if is_instance_valid(b): (b as Button).emit_signal("pressed")
	await _frames(5)
	# Fenêtre 21:9, puis retour, onglets ouverts.
	for size in [Vector2i(3440, 1440), Vector2i(1280, 720), Vector2i(2560, 1080), Vector2i(1600, 900)]:
		root.size = size
		tablet.open_tab(["arbre", "forge", "fideles", "fates", "registre"][size.x % 5])
		await _frames(3)
		var vp := Vector2(root.get_visible_rect().size)
		var r: Rect2 = tablet.panel.get_global_rect()
		_expect(r.end.x <= vp.x + 1.0 and r.position.x >= vp.x * 0.6, tag + " : tablette hors cadre en %s (%s)" % [str(size), str(r)])
		_expect(tablet.bar.get_global_rect().size.x >= vp.x - 1.0, tag + " : bandeau trop court en %s" % str(size))
		var tb := game.find_child("ToolBar", true, false) as Control
		if tb != null and tb.visible:
			var row := tb.get_node_or_null("ToolRow") as Control
			var tr: Rect2 = (row if row != null else tb).get_global_rect()
			_expect(tr.position.x >= -1.0 and tr.end.x <= vp.x + 1.0 and tr.end.y <= vp.y + 1.0, tag + " : barre d'outils hors cadre en %s (%s)" % [str(size), str(tr)])
			if tablet.is_open():
				_expect(tr.end.x <= r.position.x + 1.0, tag + " : barre d'outils sous la tablette en %s" % str(size))
	# Registre : statistiques et format des nombres.
	tablet.open_tab("registre")
	tablet.toggle_number_format()
	tablet._refresh_registre()
	tablet.toggle_number_format()
	_expect(str(tablet._registre_text.text).contains("TOTAUX DE LA PARTIE"), tag + " : Registre sans statistiques")
	# Sauvegarde puis rechargement : la clé stats_book suit, rien ne casse.
	game._save_game()
	var text := FileAccess.get_file_as_string(SAVE)
	var data = JSON.parse_string(text)
	_expect(data is Dictionary and (data as Dictionary).has("stats_book"), tag + " : clé stats_book absente de la sauvegarde")
	game.queue_free()
	await _frames(3)
	var again: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(again)
	await _frames(10)
	_expect(again.hud_reveal.tablet != null, tag + " : rechargement sans tablette")
	again.queue_free()
	await _frames(3)
	print("UI_STRESS ", tag, " OK")

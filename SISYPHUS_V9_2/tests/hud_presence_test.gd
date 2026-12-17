extends SceneTree
# V15.64 : la colonne PROGRESSION est repliée par défaut (onglet + Tab) et l'aide des touches s'efface après 90 s.

func _fail(msg: String) -> void:
	push_error("hud_presence: " + msg)
	quit(1)

func _initialize() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 10:
		await process_frame
	game.effort = 50.0
	await create_timer(0.6).timeout
	var column: Control = game.upgrade_panel.get_parent().get_parent()
	if not game.progression_collapsed or column.visible:
		return _fail("la colonne devrait être repliée au départ")
	if not game.progression_tab.visible:
		return _fail("l'onglet PROGRESSION devrait être visible")
	game._toggle_progression_panel()
	if not column.visible:
		return _fail("Tab devrait ouvrir la colonne")
	game._toggle_progression_panel()
	if column.visible:
		return _fail("Tab devrait replier la colonne")
	game.controls_hint_timer = 200.0
	await create_timer(3.0).timeout
	if game.controls_hint_panel.visible:
		return _fail("l'aide des touches devrait s'être effacée")
	print("HUD_PRESENCE_TEST_OK")
	quit(0)

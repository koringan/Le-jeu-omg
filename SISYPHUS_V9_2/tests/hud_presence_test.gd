extends SceneTree
# V15.64 : l'aide des touches s'efface après 90 s.
# V16.06 (interface PC) : la tablette à droite remplace la colonne PROGRESSION et la fenêtre de l'arbre ;
# ouverte par défaut, Tab la replie, K F C T I ouvrent ses onglets ; le bandeau des ressources est en haut.

func _fail(msg: String) -> void:
	push_error("hud_presence: " + msg)
	quit(1)

func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)

func _initialize() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 10:
		await process_frame
	game.tutorial_panel.visible = false
	game.effort = 50.0
	# Apparition progressive : partie assez avancée pour que tous les onglets aient servi.
	game.summit_count = 4
	game.revolt = 6
	game.upgrade_levels["temoins"] = 1
	await create_timer(0.6).timeout
	var tablet = game.hud_reveal.tablet
	if tablet == null:
		return _fail("pas de tablette")
	if game.progression_collapsed or not tablet.panel.visible:
		return _fail("la tablette devrait être ouverte au départ")
	if game.skill_tree_panel.visible or game.upgrade_panel.get_parent() != tablet.pages["arbre"]:
		return _fail("les achats doivent être dans l'onglet Arbre, la fenêtre de l'arbre fermée")
	if not tablet.bar.visible or not str(tablet._bar_labels["faith"].text).begins_with("FOI"):
		return _fail("bandeau des ressources absent")
	if tablet.panel.anchor_left < 0.7 or tablet.panel.anchor_left > 0.78:
		return _fail("la tablette doit occuper ~26 % de la largeur")
	var forge_button: Button = game.forge_button_refs.values()[0]
	if not tablet.pages["forge"].is_ancestor_of(forge_button):
		return _fail("la Forge doit être dans son onglet")
	for pair in [[KEY_F, "forge"], [KEY_C, "fideles"], [KEY_T, "fates"], [KEY_I, "registre"], [KEY_K, "arbre"]]:
		_key(pair[0])
		await process_frame
		await process_frame
		if tablet.current != pair[1] or not tablet.pages[pair[1]].visible or not tablet.panel.visible:
			return _fail("la touche devrait ouvrir l'onglet %s" % pair[1])
	if game.bracing:
		return _fail("C ne doit plus caler le rocher")
	_key(KEY_TAB)
	await process_frame
	await process_frame
	if tablet.panel.visible or not game.progression_collapsed or not game.progression_tab.visible:
		return _fail("Tab devrait replier la tablette (onglet de rappel visible)")
	_key(KEY_TAB)
	await process_frame
	await process_frame
	if not tablet.panel.visible:
		return _fail("Tab devrait rouvrir la tablette")
	game.controls_hint_timer = 200.0
	await create_timer(3.0).timeout
	if game.controls_hint_panel.visible:
		return _fail("l'aide des touches devrait s'être effacée")
	print("HUD_PRESENCE_TEST_OK")
	quit(0)

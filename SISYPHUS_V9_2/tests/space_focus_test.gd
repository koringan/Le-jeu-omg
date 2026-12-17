extends SceneTree
# Espace ne doit jamais activer un bouton du HUD (ex. ouvrir l'arbre) : aucun bouton ne prend le focus clavier.

func _initialize() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 10:
		await process_frame
	var late := Button.new()
	game.add_child(late)
	var buttons: Array = []
	_collect(root, buttons)
	var bad := 0
	for b in buttons:
		if (b as BaseButton).focus_mode != Control.FOCUS_NONE:
			bad += 1
			print("FOCUS_BAD ", (b as Node).get_path())
	if buttons.size() < 2 or bad > 0:
		push_error("space_focus: %d boutons, %d gardent le focus" % [buttons.size(), bad])
		quit(1)
		return
	print("SPACE_FOCUS_TEST_OK %d boutons" % buttons.size())
	quit(0)

func _collect(n: Node, out: Array) -> void:
	if n is BaseButton:
		out.append(n)
	for c in n.get_children():
		_collect(c, out)

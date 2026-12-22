extends SceneTree
# Joue au vrai jeu avec de vraies touches et prend des photos. Lancé par tools/verify/joue.sh.
#   attendre:<s>  tenir:<touche>:<s>  touche:<touche>  clic:<x>,<y>  photo:<nom>
# Touches d'un clavier français (Z avance, Q et D dirigent), plus ESPACE, ECHAP, TAB, MAJ.
const NAMED := {"ESPACE": KEY_SPACE, "ECHAP": KEY_ESCAPE, "TAB": KEY_TAB, "MAJ": KEY_SHIFT, "ENTREE": KEY_ENTER,
	"HAUT": KEY_UP, "BAS": KEY_DOWN, "GAUCHE": KEY_LEFT, "DROITE": KEY_RIGHT}
# Le jeu lit la position physique des touches de déplacement (nommées en QWERTY).
const PHYSICAL := {KEY_Z: KEY_W, KEY_W: KEY_Z, KEY_Q: KEY_A, KEY_A: KEY_Q}
var game: Node
var steps: PackedStringArray
var out_dir := ""
var index := -1
var remaining := 1.0
var held := KEY_NONE
var photo := ""
var photo_frames := 0
var bad := false

func _initialize() -> void:
	steps = OS.get_cmdline_user_args()
	out_dir = OS.get_environment("VERIFY_OUT")
	for step in steps:
		if not _valid(step):
			printerr("ÉTAPE INCONNUE : ", step)
			bad = true
	if bad: return
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	# Le rendu logiciel est lent : la 3D n'est dessinée que pour les photos.
	root.disable_3d = true

func _valid(step: String) -> bool:
	var p := step.split(":")
	match p[0]:
		"attendre": return p.size() == 2 and p[1].is_valid_float()
		"tenir": return p.size() == 3 and _key(p[1]) != KEY_NONE and p[2].is_valid_float()
		"touche": return p.size() == 2 and _key(p[1]) != KEY_NONE
		"clic": return p.size() == 2 and p[1].split_floats(",").size() == 2
		"photo": return p.size() == 2 and p[1].is_valid_filename()
	return false

func _key(label: String) -> Key:
	return NAMED.get(label.to_upper(), OS.find_keycode_from_string(label.to_upper()))

func _process(delta: float) -> bool:
	if bad:
		quit(2)
		return true
	if photo != "":
		photo_frames += 1
		if photo_frames < 6: return false
		root.get_texture().get_image().save_png(out_dir.path_join(photo + ".png"))
		root.disable_3d = true
		photo = ""
	remaining -= delta
	if remaining > 0.0: return false
	if held != KEY_NONE:
		_send_key(held, false)
		held = KEY_NONE
	index += 1
	if index >= steps.size():
		print("VERIFY_OK")
		quit()
		return true
	var p := steps[index].split(":")
	match p[0]:
		"attendre": remaining = float(p[1])
		"tenir":
			held = _key(p[1])
			_send_key(held, true)
			remaining = float(p[2])
		"touche":
			held = _key(p[1])
			_send_key(held, true)
			remaining = 0.1
		"clic":
			var at := p[1].split_floats(",")
			_click(Vector2(at[0], at[1]))
			remaining = 0.2
		"photo":
			photo = p[1]
			photo_frames = 0
			root.disable_3d = false
			remaining = 0.0
	print("%-22s distance %.1f m, endurance %.0f, phase %s, sommets %d" % [
		steps[index], game.distance_m, game.stamina, game.ascent_phase, game.summit_count])
	return false

func _send_key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = PHYSICAL.get(key, key)
	event.pressed = pressed
	Input.parse_input_event(event)

func _click(at: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = at
		event.global_position = at
		event.pressed = pressed
		Input.parse_input_event(event)

extends Node

# La cinématique de fin : « Le rocher est à lui ».
# Scénario validé par mARIUS (22/12) : https://claude.ai/artifact/1TDio4Yqp3UbhfStxh17qq
# Les Fatalités brisées, au sommet suivant, Sisyphe se protège du coup des dieux. Rien
# ne vient. C'est le JOUEUR qui pousse le rocher (plan 4, sans limite de temps), puis
# l'aube se lève sur le dernier Chant et le bilan de la partie.
#
# Premier enfant de main : à chaque image, main.gd place tout, puis cette scène reprend
# la main sur ce qu'elle filme (caméra, rocher, Fidèles, heure), puis le corps de Sisyphe
# (sisyphus_rig.gd) se pose. Aucun gain ni coût ne change ; rien n'est ajouté à la
# sauvegarde. Rejouée depuis le Registre, elle ne compte aucun sommet et n'écrit rien.

const HelladeUI = preload("res://scripts/hellade_ui.gd")
const AscentCycle = preload("res://scripts/ascent_cycle.gd")
const Lore = preload("res://scripts/lore.gd")

## Durée de chaque plan (s). Le plan 4 attend le joueur ; le 10 aussi, une fois fini.
const SHOTS := [0.0, 5.0, 4.0, 8.2, INF, 3.0, 8.0, 5.0, 8.0, 9.0, INF]
const CHOICE := 4
const SHOVE_SHOT := 5
const LAST := 10
const SUMMARY_AT := 5.0
const CONTINUE_AT := 11.0
## Heure du monde au début et à la fin de chaque plan : or du soir, crépuscule, aube.
const HOURS := [Vector2(18, 18), Vector2(17.9, 17.95), Vector2(17.95, 18.0), Vector2(18.0, 18.05), Vector2(18.05, 18.05),
	Vector2(18.05, 18.1), Vector2(18.1, 18.2), Vector2(18.2, 18.3), Vector2(19.7, 20.4), Vector2(5.9, 6.5), Vector2(6.5, 7.3)]
## Le rocher vacille, puis roule : accélération (m/s²) et instants où il frappe la pente.
const TEETER := 1.1
const ROLL := 2.2
const BOUNCES := [3.6, 4.9, 6.0, 7.0, 7.9, 8.7, 9.4, 10.0, 10.5]
const SKIP_HOLD := 0.8
const RETURN_TIME := 1.6
const STAND_TIME := 2.6 # à l'aube, il regarde la pierre avant d'y poser les mains
const WALK := 1.35
const FACE_AT := 2.6 # plan 1 : la caméra passe devant lui

var game: Node
var active := false
var replaying := false
var shot := 0
var t := 0.0 # temps dans le plan
var hour := 18.0
## Lu par sisyphus_rig.gd : geste imposé ("" = celui de la phase), son temps, et l'allure du corps.
var gesture := ""
var gesture_time := 0.0
var body_phase := ""

var _since_push := 0.0
var _z0 := 0.0 # le rocher au sommet
var _foot_z := 0.0
var _rock_z := 0.0
var _bounce_index := 0
var _breathed := false
var _notes := 0
var _start_view := Transform3D()
var _start_fov := 46.0
var _view := Transform3D()
var _fov := 46.0
var _return := 0.0
var _skip := -1.0
var _hint := 0.0
var _black := 0.0
var _bars := 0.0
var _saved := {}
var _hidden: Array[CanvasLayer] = []
var _suspended := false

var _layer: CanvasLayer
var _catcher: Node
var _veil: ColorRect
var _bar_top: ColorRect
var _bar_bottom: ColorRect
var _caption: Label
var _title: Label
var _summary: Label
var _prompt: Label
var _skip_label: Label


## Prend les touches avant l'interface pendant la scène (dernier enfant de main).
class Catcher extends Node:
	var scene: Node
	func _input(event: InputEvent) -> void:
		if is_instance_valid(scene) and scene.take_input(event):
			get_viewport().set_input_as_handled()


func setup(main_node: Node) -> void:
	game = main_node
	name = "EndingScene"
	game.add_child(self)
	game.move_child(self, 0)


## La vraie fin, au premier sommet après le départ des dieux.
func begin() -> void:
	if active:
		return
	_z0 = game.boulder.global_position.z
	_foot_z = game._fall_floor_z()
	_open()


func can_replay() -> bool:
	return not active and _return <= 0.0 and bool(game.own_fall) and str(game.ascent_phase) == "climb" and game.encounter == null and not bool(game.game_paused)


## « Revoir la fin » : même scène, à l'endroit où se trouve le rocher, puis tout reprend.
func replay() -> void:
	if not can_replay():
		return
	game._save_game()
	replaying = true
	_saved = {"rock": game.boulder.global_transform, "last_z": game.last_boulder_z, "stamina": game.stamina}
	_z0 = game.boulder.global_position.z
	_foot_z = _z0
	game.active_push = false
	game.bracing = false
	game.ascent_phase = "summit_wait"
	game.phase_timer = 0.0
	game.boulder.freeze = true
	_open()


func _open() -> void:
	active = true
	_since_push = -1.0
	_rock_z = _z0
	_bounce_index = 0
	_breathed = false
	_notes = 0
	_skip = -1.0
	_hint = 0.0
	_black = 0.0
	_bars = 0.0
	_return = 0.0
	_start_view = game.follow_camera.global_transform
	_start_fov = game.follow_camera.fov
	_build_layer()
	_catcher = Catcher.new()
	_catcher.scene = self
	game.add_child(_catcher)
	_hide_interface()
	if is_instance_valid(game.sound_node):
		game.sound_node.begin_scene()
	_enter(1)


func _enter(index: int) -> void:
	shot = index
	t = 0.0
	# La poussière ne vole que quand la pierre roule.
	if is_instance_valid(game.dust_particles):
		game.dust_particles.emitting = index == 5 or index == 6
		game.last_dust_emitting = game.dust_particles.emitting
	_caption.text = ""
	var zone = game.zone
	match index:
		1:
			gesture = "ward"
			gesture_time = 0.0
		3:
			gesture = "doubt"
			gesture_time = 0.0
		4:
			if gesture != "rest":
				gesture = "rest"
				gesture_time = 8.0
			zone.reset_landmarks(_z0 + 110.0)
		6:
			zone.reset_landmarks(_z0 + 110.0)
			_scene_music()
		7:
			zone.reset_landmarks(_z0 + 40.0)
		8:
			# Il redescend : la marche ordinaire, sans éclats ni stèles.
			gesture = ""
			body_phase = "descent"
			game.ascent_phase = "descent"
			game.descent_x = -0.6
			game.descent_z = _z0 + 2.2
			zone.reset_landmarks(_z0 + 70.0)
			_black = 1.0
		9:
			gesture = ""
			body_phase = "stand"
			game.ascent_phase = "descent"
			game.descent_x = -0.77
			game.descent_z = _foot_z + 2.2
			_set_rock(_foot_z, 0.0)
			zone.reset_landmarks(_foot_z)
			_black = 1.0


# --- Déroulement ------------------------------------------------------------------

## Appelé par main._physics_ascent_phase : la scène remplace la chute et la redescente.
func step(delta: float) -> void:
	game.physical_speed = 0.0
	if shot == 8:
		game.descent_z += WALK * delta
	if _since_push < 0.0 or shot >= 8:
		return
	_since_push += delta
	var offset := roll_offset(_since_push)
	var z := _z0 + offset
	game.physical_speed = roll_speed(_since_push) / game.WORLD_Z_PER_METER
	_rock_z = z
	_set_rock(z, bounce_height(_since_push))
	var visual: Node3D = game.push_feedback.boulder_visual if is_instance_valid(game.push_feedback) else null
	if is_instance_valid(visual):
		visual.rotation.x = wrapf(visual.rotation.x + roll_speed(_since_push) * delta / 0.95, -TAU, TAU)
	while _bounce_index < BOUNCES.size() and _since_push >= float(BOUNCES[_bounce_index]):
		if is_instance_valid(game.sound_node):
			game.sound_node.scene_sound("fall_thud", -1.0 - 1.2 * _bounce_index, 1.05 - 0.03 * _bounce_index, _bounce_index % 2 == 1)
		_bounce_index += 1


static func roll_offset(since: float) -> float:
	if since < TEETER:
		return 0.35 * pow(maxf(since, 0.0) / TEETER, 2.0)
	return 0.35 + 0.5 * ROLL * pow(since - TEETER, 2.0)


static func roll_speed(since: float) -> float:
	return ROLL * maxf(0.0, since - TEETER)


## Entre deux coups, le rocher quitte la pente ; il la touche à chaque instant de BOUNCES.
static func bounce_height(since: float) -> float:
	for i in range(BOUNCES.size() - 1):
		var from := float(BOUNCES[i])
		var to := float(BOUNCES[i + 1])
		if since >= from and since < to:
			var u := (since - from) / (to - from)
			return 4.0 * u * (1.0 - u) * (0.45 + 0.09 * i)
	return 0.0


func _set_rock(z: float, height: float) -> void:
	game.boulder.freeze = true
	game.boulder.global_position = Vector3(0.15, game._surface_y(z) + 0.95 + height, z)
	game.last_boulder_z = z


func _process(delta: float) -> void:
	if game == null:
		return
	if _return > 0.0:
		_come_back(delta)
		return
	if not active:
		return
	# Pause (perte de focus) : l'interface revient, la scène l'attend.
	if bool(game.game_paused) != _suspended:
		_suspended = bool(game.game_paused)
		_layer.visible = not _suspended
		if _suspended:
			_show_interface()
		else:
			_hide_interface()
		if is_instance_valid(game.sound_node):
			game.sound_node.pause_scene(_suspended)
	if _suspended:
		return
	t += delta
	gesture_time += delta
	_direct()
	if not active:
		return
	var span: Vector2 = HOURS[shot]
	var length := float(SHOTS[shot]) if SHOTS[shot] != INF else CONTINUE_AT
	hour = lerpf(span.x, span.y, clampf(t / length, 0.0, 1.0))
	_place_followers()
	_pose_body()
	_frame()
	game.follow_camera.global_transform = _view
	game.follow_camera.fov = _fov
	_update_layer(delta)
	_update_skip(delta)


## Passe d'un plan à l'autre et joue ce qui tombe à un instant précis.
func _direct() -> void:
	if t >= float(SHOTS[shot]):
		_enter(shot + 1)
	if shot == 3:
		if gesture == "doubt" and gesture_time >= 1.4:
			gesture = "rest"
			gesture_time = 0.0
		if not _breathed and gesture == "rest" and gesture_time >= 2.9:
			_breathed = true
			_scene_sound("breath", -6.0)
		if t >= 7.0:
			_lyre_until(1)
	if shot == CHOICE:
		_lyre_until(1 + int((t + 1.0) / 3.4))


func _scene_sound(stream: String, gain_db: float) -> void:
	if is_instance_valid(game.sound_node):
		game.sound_node.scene_sound(stream, gain_db, 1.0)


func _scene_music() -> void:
	if is_instance_valid(game.sound_node):
		game.sound_node.play_scene_theme("ending_theme")


## La lyre seule, très espacée, pendant que le joueur choisit.
const LONE_NOTES := [146.83, 220.0, 174.61, 146.83, 196.0, 164.81, 146.83, 110.0]

func _lyre_until(count: int) -> void:
	while _notes < count:
		if is_instance_valid(game.sound_node):
			game.sound_node.scene_pluck(LONE_NOTES[_notes % LONE_NOTES.size()], 0.8)
		_notes += 1


## Le coup du joueur (plan 4).
func shove() -> void:
	if not active or shot != CHOICE:
		return
	if replaying:
		game.ascent_phase = "fall"
		game.phase_timer = 0.0
		game.player_fall = true
		game.fall_impacted = false
		game.summit_z = _z0
		game.fall_from_z = _z0
	else:
		game._push_own_fall()
		if is_instance_valid(game.cry):
			game.cry.finish()
	_since_push = 0.0
	gesture = "shove"
	gesture_time = 0.0
	_enter(SHOVE_SHOT)


# --- Touches ----------------------------------------------------------------------

func take_input(event: InputEvent) -> bool:
	if not active or _suspended:
		return false
	var pressed := false
	if event is InputEventKey:
		if event.echo:
			return true
		if event.keycode == KEY_ESCAPE:
			_skip = 0.0 if event.pressed else -1.0
			_hint = 2.5
			return true
		if event.keycode == KEY_F3:
			return false
		pressed = event.pressed
		if shot == CHOICE and pressed and (event.keycode in [KEY_SPACE, KEY_UP] or event.physical_keycode == KEY_W):
			shove()
			return true
	elif event is InputEventMouseButton:
		pressed = event.pressed and event.button_index == MOUSE_BUTTON_LEFT
		if shot == CHOICE and pressed:
			shove()
			return true
	else:
		return event is InputEventMouseMotion
	if pressed and shot == LAST and t >= CONTINUE_AT:
		finish()
	elif pressed:
		_hint = 2.5
	return true


func _update_skip(delta: float) -> void:
	if not active or _skip < 0.0:
		return
	_skip += delta
	if _skip >= SKIP_HOLD:
		_skip = -1.0
		skip()


## Avant la poussée, on arrive au choix ; après, à la fin de la scène.
func skip() -> void:
	if not active:
		return
	_hint = 0.0
	if shot < CHOICE:
		_enter(CHOICE)
		_black = 1.0
	elif shot > CHOICE:
		finish()
		_black = 1.0


# --- Retour au jeu ----------------------------------------------------------------

func finish() -> void:
	if not active:
		return
	active = false
	gesture = ""
	body_phase = ""
	_return = RETURN_TIME
	_start_view = _view
	_start_fov = _fov
	_caption.text = ""
	if shot < 9:
		_black = 1.0
	if replaying:
		game.player_fall = false
		game.ascent_phase = "climb"
		game.phase_timer = 0.0
		game.boulder.global_transform = _saved.rock
		game.boulder.linear_velocity = Vector3.ZERO
		game.boulder.angular_velocity = Vector3.ZERO
		game.boulder.freeze = bool(game.game_paused)
		game.last_boulder_z = _saved.last_z
		game.stamina = _saved.stamina
		game.zone.reset_landmarks(_z0)
		replaying = false
	else:
		# Les éclats de cette redescente sont acquis : la scène ne coûte rien.
		var from_z := _z0 + 2.2
		var world: float = AscentCycle.descent_world_distance(maxf(0.0, (float(game.BOULDER_START_Z) + 2.2) - from_z))
		var count: int = AscentCycle.shard_count(world)
		var gain: int = count * AscentCycle.shards_per_pickup(int(game.summit_count) - 1)
		game.stone_fragments += gain
		game.descent_total = count
		game.descent_collected = count
		game.descent_fragments_gained = gain
		_keep_last_chant()
		game._end_descent()
	game.camera_cut_pending = true
	if is_instance_valid(game.sound_node):
		game.sound_node.end_scene()


## Le Chant XVII vient d'être dit : il est gravé, le bandeau ne le répète pas.
func _keep_last_chant() -> void:
	if not is_instance_valid(game.rites):
		return
	if not game.rites.chants_done.has("a_lui"):
		game.rites.chants_done.append("a_lui")
	game.rites.chants_pending.erase("a_lui")


## La caméra redescend derrière Sisyphe, puis l'interface revient.
func _come_back(delta: float) -> void:
	if bool(game.game_paused):
		_return = 0.0
	else:
		_return = maxf(0.0, _return - delta)
	var u := smoothstep(0.0, 1.0, 1.0 - _return / RETURN_TIME)
	if _black <= 0.0 and _return > 0.0:
		var here: Transform3D = game.follow_camera.global_transform
		game.follow_camera.global_transform = _start_view.interpolate_with(here, u)
		game.follow_camera.fov = lerpf(_start_fov, game.follow_camera.fov, u)
	_update_layer(delta)
	if _return <= 0.0:
		_show_interface()
		if is_instance_valid(_catcher):
			_catcher.queue_free()
		if is_instance_valid(_layer):
			_layer.queue_free()


# --- Images -----------------------------------------------------------------------

## Point du décor : x autour du chemin, hauteur au-dessus du sol, z depuis `from`.
func _at(from: float, x: float, height: float, dz: float) -> Vector3:
	return Vector3(0.15 + x, game._surface_y(from + dz) + height, from + dz)


func _look(from: Vector3, to: Vector3, fov: float) -> void:
	_view = Transform3D(Basis(), from).looking_at(to, Vector3.UP)
	_fov = fov


func _frame() -> void:
	var length := float(SHOTS[shot]) if SHOTS[shot] != INF else 30.0
	var u := clampf(t / length, 0.0, 1.0)
	var e := smoothstep(0.0, 1.0, u)
	match shot:
		1:
			# De la vue de jeu vers le côté, puis de face : les bras levés, il attend le coup.
			if t < FACE_AT:
				_look(_at(_z0, -4.4, 1.5, 4.8), _at(_z0, -1.3, 1.15, 0.9), 42.0)
				var v := smoothstep(0.0, 1.0, t / FACE_AT)
				_view = _start_view.interpolate_with(_view, v)
				_fov = lerpf(_start_fov, _fov, v)
			else:
				_look(_at(_z0, -3.5, 1.45, -1.9 + 0.12 * t), _at(_z0, -1.75, 1.2, 2.0), 38.0)
		2:
			_look(_at(_z0, -2.6, 0.35, 5.2), _at(_z0, -2.4 + 0.8 * u, 14.0 + 2.0 * u, -8.0), 52.0)
		3:
			_look(_at(_z0, -3.0 + 0.2 * e, 1.45, 4.3 - 0.5 * e), _at(_z0, -1.35, 1.08, 0.2), 36.0)
		4:
			_look(_at(_z0, -2.9, 2.5 - 0.15 * e, -5.6 + 1.2 * e), _at(_z0, -1.0, 1.5, 6.0), 46.0)
		5:
			_look(_at(_z0, -3.3 - 0.2 * u, 1.75, -2.7), _at(_z0, -0.9, 1.15, 0.0 + 0.5 * u), 36.0)
		6:
			var rock := roll_offset(SHOTS[5] + t)
			_look(_at(_z0, -15.0 - 3.0 * e, 6.5, 16.0 + rock * 0.72), _at(_z0, 0.0, 1.6, rock + 3.0), 42.0)
		7:
			_look(_at(_z0, 0.35, 0.45, 2.3), _at(_z0, -1.75, 1.45 + 0.08 * u, -0.3), 44.0)
		8:
			var walker: float = float(game.descent_z)
			_look(_at(walker, 1.6, 1.7, -5.2 - 1.6 * u), _at(walker, -0.6, 0.9, 5.0), 42.0)
		9:
			_look(_at(_foot_z, -4.6 + 1.0 * e, 1.6, 6.2 - 1.6 * e), _at(_foot_z, -0.5, 1.05, 1.2), 40.0)
		10:
			var v := smoothstep(0.0, 1.0, t / CONTINUE_AT)
			var from := _at(_foot_z, -3.6, 1.6, 4.6).lerp(_at(_foot_z, -16.0, 9.0, 31.0), v)
			var to := _at(_foot_z, -0.5, 1.05, 1.2).lerp(_at(_foot_z, -8.0, 2.5, -30.0), v)
			_look(from, to, lerpf(40.0, 50.0, v))


## Ce que regarde la caméra : le décor du bord du chemin s'installe autour (main.gd).
func dress_z(focus_z: float) -> float:
	if not active:
		return focus_z
	match shot:
		4, 6: return _z0 + 60.0
		7: return _z0 + 30.0
		8: return float(game.descent_z) + 30.0
		9, 10: return _foot_z
	return focus_z


## Les Fidèles bordent le chemin : ils regardent passer le rocher, puis éclairent la descente.
func _place_followers() -> void:
	if shot == 1 or shot >= 9:
		for follower in game.followers:
			if is_instance_valid(follower) and is_instance_valid(follower.torch):
				follower.torch.visible = true
		if shot == 1:
			return
	for i in range(game.followers.size()):
		var follower: Node3D = game.followers[i]
		if not is_instance_valid(follower):
			continue
		var side := -1.0 if i % 2 == 0 else 1.0
		var z := 0.0
		var x := side * 2.75
		var lit := true
		if shot == 8:
			z = _z0 + 7.0 + 1.9 * i
			# Les torches s'allument l'une après l'autre, devant ses pas.
			lit = float(game.descent_z) > z - 6.0
			x = side * 2.0
			follower.rotation.y = -side * 0.9
		elif shot >= 9:
			z = _foot_z + 5.0 + 1.5 * int(i / 2.0)
			x = 1.6 + 0.9 * (i % 2)
			follower.rotation.y = 0.0
		else:
			z = _z0 + 13.0 + 6.5 * i
			follower.rotation.y = 0.0
		follower.global_position = Vector3(0.15 + x, game._surface_y(z) - 0.42, z)
		if is_instance_valid(follower.torch):
			follower.torch.visible = lit


## Au pied, à l'aube : debout devant la pierre, puis les mains dessus.
func _pose_body() -> void:
	if shot < 9:
		return
	if shot == LAST or t >= STAND_TIME:
		body_phase = "climb"
	game.push_animation_blend = 0.0
	var body: Node3D = game.sisyphus
	body.global_position = game.boulder.global_position + Vector3(-0.92, game.SISYPHUS_GROUND_OFFSET, 2.2)
	body.rotation = Vector3(0.0, -0.38, 0.0)


# --- Textes, bandes noires et interface ---------------------------------------------

func _hide_interface() -> void:
	_hidden.clear()
	for child in game.get_children():
		if child is CanvasLayer and child != _layer and child.visible:
			child.visible = false
			_hidden.append(child)


func _show_interface() -> void:
	for layer in _hidden:
		if is_instance_valid(layer):
			layer.visible = true
	_hidden.clear()


func _build_layer() -> void:
	if is_instance_valid(_layer):
		_layer.queue_free()
	_layer = CanvasLayer.new()
	_layer.name = "EndingLayer"
	_layer.layer = 40
	game.add_child(_layer)
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(root)
	_veil = _rect(root)
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bar_top = _rect(root)
	_bar_bottom = _rect(root)
	_caption = _text(root, HelladeUI.body_font(500), 27, 0.79, 0.895)
	_title = _text(root, HelladeUI.title_font(600), 58, 0.71, 0.88)
	_summary = _text(root, HelladeUI.body_font(500), 23, 0.31, 0.45)
	_prompt = _text(root, HelladeUI.title_font(600), 19, 0.905, 0.985)
	_skip_label = _text(root, HelladeUI.body_font(500), 16, 0.015, 0.075)


func _rect(root: Control) -> ColorRect:
	var rect := ColorRect.new()
	rect.color = Color(0.03, 0.022, 0.016, 1.0)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(rect)
	return rect


func _text(root: Control, font: Font, size: int, top: float, bottom: float) -> Label:
	var label := Label.new()
	if font != null:
		label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color("f6ecd6"))
	label.add_theme_constant_override("outline_size", 0)
	label.add_theme_color_override("font_shadow_color", Color(0.05, 0.035, 0.025, 0.5))
	label.add_theme_constant_override("shadow_outline_size", 9)
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 2)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.anchor_left = 0.16
	label.anchor_right = 0.84
	label.anchor_top = top
	label.anchor_bottom = bottom
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.modulate.a = 0.0
	root.add_child(label)
	return label


static func _fade(now: float, from: float, to: float, ease_time := 0.8) -> float:
	return clampf(minf((now - from) / ease_time, (to - now) / ease_time), 0.0, 1.0)


func _update_layer(delta: float) -> void:
	if not is_instance_valid(_layer):
		return
	_black = maxf(0.0, _black - delta / 0.9)
	var black := _black
	# Fondus avant le crépuscule et avant l'aube.
	if active and (shot == 7 or shot == 8):
		black = maxf(black, smoothstep(float(SHOTS[shot]) - 0.7, float(SHOTS[shot]) - 0.05, t))
	_veil.color.a = black
	_bars = move_toward(_bars, 1.0 if active else 0.0, delta / 1.2)
	var bar := 0.095 * smoothstep(0.0, 1.0, _bars)
	_bar_top.anchor_right = 1.0
	_bar_top.anchor_bottom = bar
	_bar_bottom.anchor_right = 1.0
	_bar_bottom.anchor_top = 1.0 - bar
	_bar_bottom.anchor_bottom = 1.0
	var caption := 0.0
	var title := 0.0
	var summary := 0.0
	var prompt := 0.0
	if active:
		match shot:
			2:
				_caption.text = "Rien ne vient."
				caption = _fade(t, 1.0, 4.0, 0.6)
			CHOICE:
				_caption.text = "Personne ne le poussera plus."
				caption = clampf((t - 0.6) / 1.2, 0.0, 1.0)
				_prompt.text = "ESPACE"
				prompt = clampf((t - 2.2) / 1.0, 0.0, 1.0) * (0.72 + 0.28 * sin(t * 2.2))
			7:
				_title.text = "LE ROCHER EST À LUI"
				title = _fade(t, 0.8, 4.6)
			9:
				_caption.text = str(Lore.info("a_lui").text)
				caption = _fade(t, 0.9, 8.9)
			LAST:
				_title.text = "SISYPHUS"
				_to_sky(_title, 0.13, 0.29)
				_to_sky(_summary, 0.29, 0.44)
				title = clampf((t - 2.6) / 1.6, 0.0, 1.0)
				_summary.text = summary_text()
				summary = clampf((t - SUMMARY_AT) / 1.4, 0.0, 1.0)
				_prompt.text = "Appuie sur une touche pour reprendre"
				prompt = clampf((t - CONTINUE_AT) / 0.8, 0.0, 1.0)
	var gone := 1.0 if active else delta * 3.0
	for pair in [[_caption, caption], [_title, title], [_summary, summary], [_prompt, prompt]]:
		var label: Label = pair[0]
		label.modulate.a = float(pair[1]) if active else maxf(0.0, label.modulate.a - gone)
	_hint = maxf(0.0, _hint - delta)
	_skip_label.text = "Encore un instant…" if _skip >= 0.0 else "Maintiens Échap pour passer"
	_skip_label.modulate.a = clampf(_hint / 0.5, 0.0, 1.0) * 0.85 if active and shot != CHOICE and shot != LAST or _skip >= 0.0 else 0.0


## Dernier plan : l'encre sur le ciel de l'aube, à gauche de la montagne.
func _to_sky(label: Label, top: float, bottom: float) -> void:
	label.anchor_left = 0.03
	label.anchor_right = 0.47
	label.anchor_top = top
	label.anchor_bottom = bottom
	label.add_theme_color_override("font_color", Color("2b1c13"))
	label.add_theme_color_override("font_shadow_color", Color(0.98, 0.93, 0.86, 0.3))
	label.add_theme_constant_override("shadow_offset_y", 0)


## Le bilan : seulement des mesures que le jeu tient déjà.
func summary_text() -> String:
	var summits := int(game.summit_count)
	return "%s   ·   record : %s m\n%s à pousser" % ["%d sommets" % summits if summits > 1 else "%d sommet" % summits,
		_thousands(int(game.distance_m)), _duration(float(game.lifetime_active_push_seconds))]


static func _thousands(value: int) -> String:
	var digits := str(value)
	var out := ""
	for i in range(digits.length()):
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += " "
		out += digits[i]
	return out


static func _duration(seconds: float) -> String:
	var minutes := int(seconds / 60.0)
	if minutes < 1:
		return "%d secondes" % int(seconds)
	if minutes < 60:
		return "%d min" % minutes
	return "%d h %02d" % [minutes / 60, minutes % 60]

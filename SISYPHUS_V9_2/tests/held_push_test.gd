extends SceneTree

# V16.33 — Z gardé enfoncé : une fenêtre d'événement ou une pause coupe la poussée, puis elle
# reprend seule une fois la voie libre, sans relâcher la touche (test PC du 22/12 : bloqué à 562 m).
# Lancement : scripts/check.sh held_push

var failures: Array[String] = []
var game
var step := 0
var timer := 0.0
var mark := 0.0

func _initialize() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)

func _key(pressed: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_Z
	e.physical_keycode = KEY_W
	e.pressed = pressed
	Input.parse_input_event(e)

func _process(delta: float) -> bool:
	timer += delta
	match step:
		0:
			if timer > 0.5:
				if is_instance_valid(game.tutorial_panel):
					game.tutorial_panel.visible = false
				game.stamina = 1e6
				_key(true)
				step = 1; timer = 0.0
		1:
			game.stamina = 1e6
			if timer > 2.0:
				_expect(game.active_push, "Z tenu : la poussée est active")
				game._show_event({"title": "Essai", "text": "", "choices": ["Ok"], "id": 0})
				step = 2; timer = 0.0
		2:
			game.stamina = 1e6
			if timer > 0.5:
				_expect(not game.active_push, "fenêtre ouverte : pas de poussée")
				game.event_panel.visible = false
				mark = float(game.climb_position_m())
				step = 3; timer = 0.0
		3:
			game.stamina = 1e6
			if timer > 2.0:
				_expect(game.active_push, "fenêtre fermée, Z toujours tenu : la poussée reprend")
				_expect(float(game.climb_position_m()) > mark + 0.5, "le rocher repart (%.1f → %.1f m)" % [mark, game.climb_position_m()])
				game._set_pause_state(true)
				step = 4; timer = 0.0
		4:
			if timer > 0.3:
				game._set_pause_state(false)
				step = 5; timer = 0.0
		5:
			if timer > 0.5:
				_expect(game.active_push, "après une pause, Z toujours tenu : la poussée reprend")
				_key(false)
				step = 6; timer = 0.0
		6:
			if timer > 0.3:
				_expect(not game.active_push, "Z relâché : la poussée s'arrête")
				game.queue_free()
				if failures.is_empty():
					print("HELD_PUSH_TEST_OK")
					quit(0)
				else:
					for f in failures:
						printerr("HELD_PUSH_TEST_FAIL: " + f)
					quit(1)
				step = 7
	return false

func _expect(c: bool, m: String) -> void:
	if not c:
		failures.append(m)

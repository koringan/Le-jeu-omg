extends SceneTree

# Gestes 1-4 de la V16.12, remplacés par le chantier libre (outils pris en main au col) :
# une ancienne partie garde ses outils forgés, ses clés tool_cooldowns/tool_auto sont lues
# puis ignorées sans erreur, plus réécrites ; les touches 1-4 ne déclenchent plus rien.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/tool_gestures_test.gd

const ToolGestures = preload("res://scripts/tool_gestures.gd")

var failures: Array[String] = []
var game
var step := 0
var timer := 0.0

func _initialize() -> void:
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)

func _process(delta: float) -> bool:
	timer += delta
	if step == 0 and timer > 0.5:
		var g = game.gestures
		_expect(ToolGestures.REPLACED_BY_CHANTIER, "les gestes 1-4 sont remplacés par le chantier")
		game.tools["mains"] = 4
		game.tools["harnais"] = 4
		g.load_from({"tool_cooldowns": {"mains": 30.0, "pieds": "abîmé"}, "tool_auto": {"harnais": true, "levier": 3}})
		_expect(g.to_save().is_empty(), "les clés tool_cooldowns/tool_auto ne sont plus écrites")
		game.ascent_phase = "climb"
		_expect(not g.trigger("mains") and not g.trigger("harnais"), "aucun geste ne se déclenche")
		_expect(not g.anchored() and is_equal_approx(g.passive_multiplier(), 1.0), "aucun effet de geste sur la poussée")
		var key := InputEventKey.new()
		key.physical_keycode = KEY_1
		key.keycode = KEY_1
		key.pressed = true
		g._input(key)
		_expect(int(g.used["mains"]) == 0, "la touche 1 ne fait rien")
		var bar = game.find_child("ToolBar", true, false)
		_expect(bar != null and not bar.slot_state("mains").shown, "pas de case de geste dans la barre")
		_expect(int(game.tools["mains"]) == 4, "l'outil forgé est gardé")
		var data: Dictionary = {}
		game._save_game()
		var f := FileAccess.open(game.SAVE_PATH, FileAccess.READ)
		if f:
			data = JSON.parse_string(f.get_as_text())
		_expect(not data.has("tool_cooldowns") and not data.has("tool_auto"), "sauvegarde sans clés de gestes")
		step = 1
	elif step == 1:
		game.queue_free()
		if failures.is_empty():
			print("TOOL_GESTURES_TEST_OK")
			quit(0)
		else:
			for f in failures:
				printerr("TOOL_GESTURES_TEST_FAIL: " + f)
			quit(1)
		step = 2
	return false

func _expect(c: bool, m: String) -> void:
	if not c:
		failures.append(m)

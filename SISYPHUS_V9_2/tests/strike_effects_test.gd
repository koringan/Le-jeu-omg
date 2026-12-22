extends SceneTree

# Coups sur la pierre (scripts/strike_effects.gd) : la pioche fait plus d'éclats que la
# main et des étincelles, les fissures s'étendent, les morceaux finissent au sol puis
# disparaissent, et rien ne s'accumule après cent coups.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/strike_effects_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]
const StrikeEffects = preload("res://scripts/strike_effects.gd")

var failures: Array[String] = []
var game
var fx
var frames := 0
var stashed := {}
var nodes_before := 0

func _process(_delta: float) -> bool:
	frames += 1
	if frames == 1:
		_stash_player_saves()
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
	if frames == 30:
		fx = StrikeEffects.new()
		game.add_child(fx)
		fx.setup(game)
		# Muet : un son encore en lecture à la fermeture compterait comme une fuite.
		game.push_feedback.set_volume_db(-80.0)
		nodes_before = fx.find_children("*", "", true, false).size()
		_check_hits()
		_check_break()
	if frames == 150:
		for chunk in fx.flying:
			var ground: float = game._surface_y(chunk.at.z)
			_expect(chunk.at.y >= ground and chunk.at.y < ground + 0.4, "les morceaux reposent au sol")
	if frames == 260:
		_expect(fx.flying.is_empty() and not fx.chunks.visible and not fx.is_processing(), "les morceaux disparaissent et ne coûtent plus rien")
		_restore_player_saves()
		for failure in failures:
			printerr("STRIKE_EFFECTS_TEST_FAIL: " + failure)
		if failures.is_empty():
			print("STRIKE_EFFECTS_TEST_OK")
		quit(0 if failures.is_empty() else 1)
	return false

func _block() -> MeshInstance3D:
	var block := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.material = StandardMaterial3D.new()
	block.mesh = mesh
	game.add_child(block)
	block.scale = Vector3(1.2, 0.9, 1.1)
	block.global_position = Vector3(0.0, float(game._surface_y(-20.0)) + 0.4, -20.0)
	return block

func _check_hits() -> void:
	var block := _block()
	var at: Vector3 = StrikeEffects.contact_point(block, block.global_position + Vector3(0.0, 0.1, 3.0))
	_expect(absf(at.z - block.global_position.z - 0.55) < 0.01, "le coup touche la face du bloc (%.2f)" % (at.z - block.global_position.z))
	var chips: Array[int] = []
	for tool in [StrikeEffects.HANDS, StrikeEffects.PICKAXE]:
		var burst: Node3D = fx.bursts[fx._next_burst]
		fx.hit(at, Vector3.BACK, tool, 0.33, block)
		_expect(burst.global_position.is_equal_approx(at), "%s : au point de contact" % tool)
		_expect(burst.get_node("Dust").emitting and burst.get_node("Chips").emitting, "%s : poussière et éclats" % tool)
		_expect(burst.get_node("Sparks").emitting == (tool == StrikeEffects.PICKAXE), "%s : étincelles pour le fer seulement" % tool)
		chips.append(burst.get_node("Chips").amount)
	_expect(chips[1] > chips[0], "la pioche fait voler plus d'éclats (%s)" % [chips])
	var overlay := block.material_overlay as ShaderMaterial
	_expect(overlay != null, "le bloc frappé se fissure")
	fx.hit(at, Vector3.BACK, StrikeEffects.HANDS, 0.66, block)
	_expect(block.material_overlay == overlay and is_equal_approx(overlay.get_shader_parameter("damage"), 0.66), "les fissures s'étendent au coup suivant")
	block.free()
	fx.hit(at, Vector3.BACK, "outil inconnu", 0.5, null)

func _check_break() -> void:
	for i in range(100):
		var block := _block()
		fx.shatter(block, StrikeEffects.PICKAXE)
		block.free()
	_expect(fx.flying.size() > 0 and fx.flying.size() <= StrikeEffects.CHUNKS, "réserve de morceaux bornée (%d)" % fx.flying.size())
	fx.settle(Vector3.ZERO)
	_expect(fx.find_children("*", "", true, false).size() == nodes_before, "aucun nœud ajouté pendant le jeu")

func _expect(condition: bool, message: String) -> void:
	if not condition and not failures.has(message):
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

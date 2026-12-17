extends SceneTree

# V15.43 — Arbre et Forge par verbes : conversion d'une sauvegarde ancienne.
# Les six nœuds de force automatique fusionnés sont remboursés, le remboursement rachète
# Atelier des Fidèles / Treuil et contrepoids, la force automatique ne baisse pas de plus
# de 10 %, et un outil ancien reçoit sa variante la plus proche sans perdre son palier.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/tree_verbs_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]
const Progression = preload("res://scripts/progression.gd")
const Forge = preload("res://scripts/forge.gd")

var failures: Array[String] = []
var stashed := {}
var game
var frames := 0

func _process(_delta: float) -> bool:
	frames += 1
	if frames == 1:
		_stash_player_saves()
		_check_rules()
		# Sauvegarde « ancienne » : rangs dans les six nœuds retirés, harnais palier 2.
		var legacy := {"method": 12, "assistant": 6, "ruse": 4, "stonework": 8, "winch": 5, "contrepoids": 3}
		var passive := 0.18
		for key in Progression.LEGACY_PASSIVE.keys():
			passive += float(Progression.LEGACY_PASSIVE[key]) * float(legacy.get(key, 0))
		passive += 2.0 * Forge.HARNESS_PASSIVE
		var levels := {"obstination": 20, "arms": 6, "priere": 4}
		for key in legacy.keys():
			levels[key] = legacy[key]
		var old_mult := 1.0 + 0.08 * 4.0
		var data := {"distance_m": 900.0, "summit_count": 1, "effort": 1000.0, "knowledge": 0.0, "stone_fragments": 10,
			"upgrade_levels": levels, "tools": {"mains": 1, "pieds": 2, "levier": 0, "harnais": 2},
			"push_power": 6.9, "passive_power": passive, "stamina_recovery": 7.0, "passive_knowledge": 0.04, "tutorial_seen": true,
			"revolt": 10, "revolt_spent": 0}
		var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		file.store_string(JSON.stringify(data))
		file.close()
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
		for key in legacy.keys():
			_expect(int(game.upgrade_levels[key]) == 0, "%s doit être remis à 0 après conversion" % key)
		_expect(int(game.upgrade_levels["atelier"]) > 0, "Atelier des Fidèles racheté")
		_expect(int(game.upgrade_levels["machinerie"]) > 0, "Treuil et contrepoids racheté")
		_expect(int(game.upgrade_levels["obstination"]) == 20 and int(game.upgrade_levels["arms"]) == 6, "les nœuds gardés ne bougent pas")
		_expect(game.effort >= 1000.0, "la Foi ne doit pas baisser (%.0f)" % game.effort)
		_expect(game.stone_fragments >= 10, "les éclats ne doivent pas baisser (%d)" % game.stone_fragments)
		var before := passive * old_mult
		var after: float = game.passive_power * Progression.passive_force_multiplier(game.upgrade_levels)
		_expect(after >= 0.9 * before, "force automatique : %.2f après, %.2f avant (−10 %% au plus)" % [after, before])
		print("TREE_VERBS passive avant %.2f après %.2f · Foi %.0f · éclats %d · atelier %d · machinerie %d" % [before, after, game.effort, game.stone_fragments, game.upgrade_levels.atelier, game.upgrade_levels.machinerie])
		_expect(int(game.tools["harnais"]) == 2 and game.tool_variants["harnais"] == "b", "harnais : Corde de halage, palier gardé")
		_expect(game.tool_variants["mains"] == "b" and game.tool_variants["pieds"] == "a" and game.tool_variants["levier"] == "a", "variantes par défaut des outils anciens")
		_expect(game.tree_migration_note.begins_with("L'ARBRE A CHANGÉ"), "bandeau de conversion attendu")
		_expect(int(game.upgrade_levels["frappe"]) == 2, "mains palier 1 d'avant V15.45 : deux rangs gratuits de Coup juste")
		# Rechargement : aucune seconde conversion.
		game._save_game()
		var effort_saved: float = game.effort
		var atelier: int = game.upgrade_levels.atelier
		game.queue_free()
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
		_expect(game.tree_migration_note == "", "pas de second remboursement au rechargement")
		_expect(int(game.upgrade_levels.atelier) == atelier and absf(game.effort - effort_saved) < 1.0, "rechargement stable")
		_expect(int(game.upgrade_levels["frappe"]) == 2, "pas de second cadeau de Coup juste au rechargement")
	elif frames == 3:
		if is_instance_valid(game):
			game.queue_free()
		_restore_player_saves()
		if failures.is_empty():
			print("TREE_VERBS_TEST_OK")
			quit(0)
		else:
			for f in failures:
				printerr("TREE_VERBS_TEST_FAIL: " + f)
			quit(1)
	return false

func _check_rules() -> void:
	for key in Progression.NODES.keys():
		var node: Dictionary = Progression.NODES[key]
		for req in node.requires.keys():
			_expect(Progression.NODES.has(req), "%s exige un nœud inconnu : %s" % [key, req])
		_expect(["trunk", "body", "will", "craft"].has(str(node.branch)), "%s : branche inconnue" % key)
	for key in Progression.LEGACY_NODES.keys():
		_expect(not Progression.NODES.has(key), "%s doit avoir quitté l'arbre" % key)
	_expect(is_equal_approx(Progression.legacy_spent("method", 2), 35.0 + 52.5), "remboursement : somme des coûts payés")
	for slot in Forge.SLOTS.keys():
		_expect(Forge.SLOTS[slot].variants.has("a") and Forge.SLOTS[slot].variants.has("b"), "%s : deux variantes" % slot)
		for req in Forge.SLOTS[slot].requires.keys():
			_expect(Progression.NODES.has(req), "%s exige un nœud inconnu : %s" % [slot, req])
	_expect(Forge.heroic_streak({"levier": 3}, {"levier": "b"}, 10) == 8, "Levier de chêne palier 3 : héroïque dès ×8")

func _expect(condition: bool, message: String) -> void:
	if not condition:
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

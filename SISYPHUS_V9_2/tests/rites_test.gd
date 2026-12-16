extends SceneTree

# Test headless des rites de l'ascension (V15.32) : présages, vœux, exploits,
# offre de vœu au pied et sauvegarde des nouvelles clés.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/rites_test.gd

const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]
const Omens = preload("res://scripts/omens.gd")
const Vows = preload("res://scripts/vows.gd")
const Feats = preload("res://scripts/feats.gd")
const Fates = preload("res://scripts/fates.gd")

var failures: Array[String] = []
var stashed := {}
var game
var frame := 0
var stage := 0

func _process(_delta: float) -> bool:
	frame += 1
	if frame == 1:
		_stash_player_saves()
		_check_rules()
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
		game.tutorial_panel.visible = false
		return false
	if stage == 0 and frame >= 3:
		_check_multipliers()
		# Fin de redescente après un premier sommet : l'offre de vœu doit s'ouvrir.
		game.summit_count = 1
		game.distance_m = 600.0
		game.last_zone = 1
		game.rites.on_descent_end()
		stage = 1
		return false
	if stage == 1 and frame >= 6:
		_expect(game.event_panel.visible, "l'offre de vœu doit ouvrir le panneau au pied")
		_expect(game.event_buttons.get_child_count() == 4, "trois vœux et « Aucun vœu » attendus (%d boutons)" % game.event_buttons.get_child_count())
		_expect(not game._push_is_effective(), "on ne pousse pas pendant le choix du vœu")
		var first := str(Vows.offer(1)[0])
		(game.event_buttons.get_child(0) as Button).emit_signal("pressed")
		_expect(game.rites.vow == first, "le premier bouton doit prononcer %s (obtenu %s)" % [first, game.rites.vow])
		_expect(not game.event_panel.visible, "le panneau doit se fermer après le choix")
		_check_save()
		stage = 2
		return false
	if stage == 2:
		_restore_player_saves()
		if failures.is_empty():
			print("RITES_TEST_OK")
			quit(0)
		else:
			for failure in failures:
				printerr("RITES_TEST_FAIL: " + failure)
			quit(1)
		stage = 3
	return false

func _check_rules() -> void:
	# Présage : 6 coups parfaits saisissent l'aigle et donnent la force.
	var omens = Omens.new(1)
	omens.active = "aigle"
	omens.time_left = 9.0
	for i in range(5):
		_expect(omens.on_heave("perfect") == "", "l'aigle ne doit pas céder avant 6 coups")
	_expect(omens.on_heave("perfect") == "success", "6 coups parfaits saisissent l'aigle")
	_expect(is_equal_approx(omens.force_multiplier(), 1.6), "Foudre de Zeus : force ×1,6")
	_expect(omens.caught == 1, "un présage compté")
	omens.update(21.0, true, 500.0)
	_expect(is_equal_approx(omens.force_multiplier(), 1.0), "la faveur s'éteint après 20 s")
	# Chouette : sans faute, un coup trop tôt remet le compte à zéro.
	omens.active = "chouette"
	omens.hits = 0
	omens.time_left = 8.0
	omens.on_heave("perfect")
	omens.on_heave("perfect")
	omens.on_heave("early")
	_expect(omens.hits == 0, "un coup trop tôt annule la chouette")
	# Raté : le sablier s'écoule, rien n'est perdu.
	_expect(omens.update(9.0, true, 500.0) == "fail", "la chouette s'envole quand le temps est écoulé")
	_expect(omens.active == "" and is_equal_approx(omens.faith_multiplier(), 1.0), "un présage raté ne laisse aucun effet")
	# Pas de présage avant 150 m.
	var early = Omens.new(2)
	_expect(early.update(500.0, true, 50.0) == "", "aucun présage sous 150 m")
	_expect(early.update(500.0, true, 400.0) == "appear", "un présage finit par apparaître pendant la montée")
	# Vœux : trois distincts, reproductibles.
	var offer := Vows.offer(3)
	_expect(offer.size() == 3, "trois vœux proposés")
	_expect(offer[0] != offer[1] and offer[1] != offer[2] and offer[0] != offer[2], "vœux distincts")
	_expect(Vows.offer(3) == offer, "offre reproductible pour un même sommet")
	# Exploits.
	var fresh := Feats.newly_done([], {"record": 2500.0, "summits": 1.0})
	var keys: Array[String] = []
	for feat in fresh:
		keys.append(str(feat.key))
	_expect(keys.has("pas") and keys.has("haut2k") and keys.has("sommet1"), "exploits d'altitude et de sommet reconnus")
	_expect(not keys.has("haut10k"), "pas d'exploit à 10 km avec un record de 2,5 km")
	_expect(is_equal_approx(Feats.faith_multiplier(10), 1.3), "10 exploits : Foi ×1,3")
	# V15.34 : Thanatos en part du record, Hermès voile la mémoire du chemin.
	var ranks := Fates.empty_ranks()
	_expect(is_equal_approx(Fates.memory_multiplier(ranks), 2.0), "Hermès intact : mémoire ×2")
	ranks["hermes"] = 5
	ranks["thanatos"] = 5
	_expect(is_equal_approx(Fates.memory_multiplier(ranks), 3.0), "Hermès brisé : mémoire ×3")
	_expect(is_equal_approx(Fates.fall_floor(ranks, 10000.0), 3000.0), "Thanatos brisé : le rocher s'arrête à 30 % du record")

func _check_multipliers() -> void:
	var rites = game.rites
	_expect(rites != null, "les rites doivent exister dans la scène")
	var base_meter: float = game._faith_per_meter(0.0, true)
	var base_stamina: float = game._max_stamina()
	rites.vow = "sueur"
	_expect(is_equal_approx(game._faith_per_meter(0.0, true) / base_meter, 1.4), "Vœu de sueur : Foi ×1,4")
	_expect(is_equal_approx(game._max_stamina() / base_stamina, 0.7), "Vœu de sueur : endurance ×0,7")
	rites.vow = "fardeau"
	_expect(is_equal_approx(rites.force_multiplier(), 0.8), "Fardeau : force ×0,8")
	game.distance_m = 600.0
	var result: Dictionary = rites.on_summit(600.0)
	_expect(is_equal_approx(float(result.revolt), 1.6), "Fardeau : Révolte ×1,6 au sommet")
	_expect(rites.vow == "" and rites.vows_kept == 1, "le vœu est tenu puis prend fin au sommet")
	rites.feats_done.clear()
	rites.check_feats(true)
	_expect(rites.feats_done.has("pas") and rites.feats_done.has("voeu1"), "exploits remplis après un vœu tenu à 600 m")
	_expect(game._faith_per_meter(0.0, true) > base_meter, "les exploits augmentent la Foi")

func _check_save() -> void:
	game.rites.omens.caught = 7
	game.rites.best_regain_pace = 42.5
	game._save_game()
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var data = JSON.parse_string(file.get_as_text())
	file.close()
	_expect(typeof(data) == TYPE_DICTIONARY and data.has("rites"), "la sauvegarde doit contenir les rites")
	var other = load("res://scripts/ascent_rites.gd").new()
	other.load_from(data.get("rites", {}))
	_expect(other.vow == game.rites.vow, "vœu restauré")
	_expect(other.omens.caught == 7, "présages saisis restaurés")
	_expect(is_equal_approx(other.best_regain_pace, 42.5), "meilleure allure restaurée")
	_expect(other.feats_done.size() == game.rites.feats_done.size(), "exploits restaurés")
	# Ancienne sauvegarde sans clé « rites » : rien ne casse.
	other.load_from({})
	other.load_from(null)
	other.free()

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

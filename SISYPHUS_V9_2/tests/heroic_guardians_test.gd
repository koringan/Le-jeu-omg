extends SceneTree
# Poussée héroïque à la demande (charges) et gardiens lisibles (aide d'Athéna).
const HeroicCharges = preload("res://scripts/heroic_charges.gd")
const Guardians = preload("res://scripts/guardians.gd")
var failures: Array[String] = []

func _init() -> void:
	_charges()
	_athena()
	if failures.is_empty():
		print("HEROIC_GUARDIANS_TEST_OK")
	else:
		for f in failures:
			print("HEROIC_GUARDIANS_TEST_FAIL: " + f)
	quit()

func _expect(ok: bool, message: String) -> void:
	if not ok:
		failures.append(message)

func _charges() -> void:
	var h = HeroicCharges.new()
	_expect(HeroicCharges.max_for(0) == 1 and HeroicCharges.max_for(3) == 2 and HeroicCharges.max_for(6) == 3, "1 à 3 charges selon Rage")
	_expect(not h.update(0.1, false, 35.0) and h.charges == 0, "pas de charge sans série")
	_expect(h.update(0.1, true, 35.0) and h.charges == 1, "atteindre le seuil donne une charge")
	_expect(not h.update(10.0, true, 35.0) and h.charges == 1, "au plafond, la charge ne s'accumule pas")
	h.set_max(2)
	var gained := false
	for i in range(40):
		gained = h.update(1.0, true, 35.0) or gained
	_expect(gained and h.charges == 2, "tenir la série au seuil remplit une deuxième charge (%d)" % h.charges)
	_expect(h.release() and h.charges == 1, "lâcher dépense une charge")
	_expect(h.hud_text().contains("E"), "le HUD dit quelle touche lâche la charge")
	h.release()
	_expect(not h.release(), "sans charge, rien ne part")
	h.load_from("x")
	_expect(h.charges == 0, "clé de sauvegarde invalide : aucune charge")
	h.load_from(9)
	_expect(h.charges == h.max_charges, "charges bornées au chargement")

func _athena() -> void:
	var g = Guardians.new()
	g.start("athena")
	# Joueur qui ne lâche jamais Z : 3 coups de lance, puis l'aide s'active.
	var t := 0.0
	while t < 16.0:
		g.update(0.05, true, false, 90.0)
		t += 0.05
	_expect(g.strikes >= 3 and g.assisted(), "après 3 coups de lance, l'épreuve aide (%d)" % g.strikes)
	_expect(g.prompt_text().begins_with("SENTINELLE") or g.prompt_text().begins_with("LANCE"), "consigne centrale d'Athéna")
	# Aidé : lâcher Z (sans S) pendant la lance suffit à parer.
	var before: int = g.successes
	var guard := 0.0
	while guard < 12.0:
		var phase := fmod(g.timer, 5.0)
		g.update(0.05, phase < 2.3, false, 90.0)
		guard += 0.05
	_expect(g.successes > before, "aidé, lâcher Z pare la lance")
	for key in ["atlas", "cerberus", "hades"]:
		g.start(key)
		_expect(g.prompt_text() != "", "consigne centrale pour %s" % key)

extends SceneTree

# V16.31 — Un seul groupe de Fidèles : le même nombre suit Sisyphe en montée et travaille au
# chantier ; l'Atelier accélère leur travail. Règles pures (progression.gd, pass_plan.gd).
# Lancement : godot --headless --path SISYPHUS_V9_2 -s res://tests/fideles_unified_test.gd

const Progression = preload("res://scripts/progression.gd")
const PassPlan = preload("res://scripts/pass_plan.gd")

func _initialize() -> void:
	var failures: Array[String] = []
	var none := {}
	var some := {"temoins": 12, "procession": 2, "atelier": 10}
	var lots := {"temoins": 60, "procession": 10, "atelier": 300}
	if Progression.fideles_count(none) != 0: failures.append("sans Témoins ni Procession : aucun Fidèle")
	if Progression.fideles_count(some) != 5: failures.append("12 Témoins + 2 Procession = 5 Fidèles (%d)" % Progression.fideles_count(some))
	if Progression.fideles_count(lots) != Progression.FIDELES_MAX: failures.append("plafond de Fidèles")
	if PassPlan.crew_size(2, 4) != 0: failures.append("cols 1-2 : Sisyphe seul")
	if PassPlan.crew_size(3, 0) != 1: failures.append("col 3 : Corinthe envoie au moins un Fidèle")
	if PassPlan.crew_size(5, Progression.fideles_count(some)) != 5: failures.append("au chantier : les Fidèles de l'arbre")
	if PassPlan.crew_size(9, 10) != PassPlan.CREW_MAX: failures.append("chantier plafonné")
	if not is_equal_approx(Progression.fideles_pace(none), 1.0) or not is_equal_approx(Progression.fideles_pace(some), 1.2) or not is_equal_approx(Progression.fideles_pace(lots), 2.0):
		failures.append("cadence de l'Atelier : 1 / 1,2 / 2")
	if failures.is_empty():
		print("FIDELES_UNIFIED_TEST_OK")
		quit(0)
	else:
		for f in failures:
			printerr("FIDELES_UNIFIED_TEST_FAIL: " + f)
		quit(1)

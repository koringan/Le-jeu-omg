extends "res://tests/chantier_cols_test.gd"

# Chantier libre (fil gameplay) : les deux derniers cols (21 et 22), joués par le joueur simulé
# à partir d'une partie arrivée au col 21 ; le dernier col ouvert achève la partie (Ennui des dieux).
# Les cols 7 à 20 se jouent à la main : CHANTIER_FROM=7 CHANTIER_COLS=20 avec chantier_cols_test.

func _init() -> void:
	FIRST_COL = PassPlan.LAST_COL - 1
	LAST_COL = PassPlan.LAST_COL
	ok_tag = "CHANTIER_END"

extends SceneTree

# Test headless du Sillon (V15.37) : creusement, multiplicateur de mémoire,
# effacement par Hermès, sauvegarde avec et sans la clé « furrow », borne de taille.
# Lancement : godot --headless --path SISYPHUS_V9_2 -s res://tests/furrow_test.gd

const Furrow = preload("res://scripts/furrow.gd")

var failures: Array[String] = []

func _initialize() -> void:
	var f = Furrow.new(2.0)
	# Sans clé : sillon centré, pleine profondeur jusqu'au record.
	f.load_from(null, 600.0)
	_expect(f.depths.size() == 61, "sans clé : une tranche par 10 m jusqu'au record (%d)" % f.depths.size())
	_expect(is_equal_approx(f.memory_multiplier(300.0, 0.15), 3.0), "dans le sillon plein : ×3")
	_expect(is_equal_approx(f.memory_multiplier(300.0, 0.15 + 1.6), 1.0), "hors du sillon : ×1")
	_expect(is_equal_approx(Furrow.proximity(1.125), 0.5), "proximité à mi-chemin entre 0,75 et 1,5 m")
	# Nouvelle terre au-delà du record : ornière neuve.
	f.pass_over(700.0, 1.2, 600.0)
	_expect(is_equal_approx(f.x_at(700.0), 1.2) and is_equal_approx(f.depth_at(700.0), Furrow.NEW_DEPTH), "au-delà du record, le rocher trace une ornière neuve")
	# Effacement par Hermès, jamais sous 40 %.
	f.erode(1.0)
	_expect(is_equal_approx(f.depth_at(300.0), 0.75), "Hermès intact : −0,25 de profondeur")
	for i in range(5):
		f.erode(1.0)
	_expect(is_equal_approx(f.depth_at(300.0), 0.4), "jamais sous 40 %")
	var before: float = f.depth_at(300.0)
	f.erode(0.0)
	_expect(is_equal_approx(f.depth_at(300.0), before), "Hermès brisé : le sillon ne s'efface plus")
	# Creusement sous le record : la trace se rapproche du rocher et s'approfondit.
	f.reset_pass()
	f.pass_over(305.0, 1.0, 800.0)
	_expect(f.x_at(305.0) > 0.15 and f.x_at(305.0) < 1.0, "le sillon glisse vers le rocher")
	_expect(is_equal_approx(f.depth_at(305.0), 0.6), "chaque passage creuse de 0,2")
	# Aller-retour de sauvegarde.
	var data: Dictionary = f.to_save(800.0)
	var g = Furrow.new(2.0)
	g.load_from(JSON.parse_string(JSON.stringify(data)), 800.0)
	_expect(absf(g.depth_at(305.0) - f.depth_at(305.0)) < 0.01, "profondeur restaurée")
	_expect(absf(g.x_at(305.0) - f.x_at(305.0)) < 0.02, "position restaurée")
	# Borne de taille : record énorme, sauvegarde plafonnée.
	var big = Furrow.new(2.0)
	big.load_from(null, 500000.0)
	_expect(big.depths.size() == Furrow.MAX_SLICES, "tranches plafonnées à %d" % Furrow.MAX_SLICES)
	var big_save: Dictionary = big.to_save(500000.0)
	_expect(str(big_save.x).length() < 20000, "clé furrow bornée (%d caractères)" % str(big_save.x).length())
	# Partie neuve : rien à sauver.
	var empty = Furrow.new(2.0)
	empty.load_from(null, 0.0)
	_expect(empty.depths.is_empty(), "partie neuve : pas de sillon")
	var empty_save: Dictionary = empty.to_save(0.0)
	empty.load_from(empty_save, 0.0)
	# Texture du terrain : 256 × 1 en RG8.
	var window: Dictionary = f.texture_for(300.0)
	_expect(window.texture is ImageTexture and window.texture.get_width() == Furrow.WINDOW, "texture 256 × 1")
	if failures.is_empty():
		print("FURROW_TEST_OK")
		quit(0)
	else:
		for failure in failures:
			printerr("FURROW_TEST_FAIL: " + failure)
		quit(1)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

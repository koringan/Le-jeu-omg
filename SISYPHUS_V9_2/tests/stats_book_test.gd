extends SceneTree
# V16.14 : Registre en page de statistiques (stats_book.gd) : sources de Foi, historique des sommets,
# totaux, format des nombres ; clé de sauvegarde optionnelle "stats_book".
const Progression = preload("res://scripts/progression.gd")
var failures: Array[String] = []

func _expect(ok: bool, msg: String) -> void:
	if not ok:
		failures.append(msg)

func _initialize() -> void:
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 10:
		await process_frame
	game.tutorial_panel.visible = false
	var book = game.hud_reveal.tablet.stats
	_expect(book != null, "pas de StatsBook")
	# Une ancienne sauvegarde sans la clé : compteurs à zéro, rien ne casse.
	book.load_from(null)
	book.load_from({})
	_expect(book.history.is_empty() and book.total_faith == 0.0, "clé absente : compteurs à zéro")
	# Gains : attribués et comptés.
	for i in 30:
		game.effort += 10.0
		await process_frame
	_expect(book.total_faith >= 250.0, "Foi gagnée comptée (%.0f)" % book.total_faith)
	var total := 0.0
	for v in book.rates().values():
		total += float(v)
	_expect(total > 0.0, "Foi/s par source mesurée")
	# Sommet : une ligne d'historique, au plus 10.
	for n in range(1, 13):
		game.summit_reached.emit(n, 600.0 * n)
	_expect(book.history.size() == 10 and int(book.history[9].n) == 12, "historique des 10 derniers sommets")
	_expect(book.falls == 12, "chutes comptées")
	var text := "\n".join(book.lines())
	_expect(text.contains("DERNIER SOMMET") and text.contains("TOTAUX DE LA PARTIE") and text.contains("PAR SOURCE"), "sections du Registre")
	# Aller-retour de sauvegarde.
	var saved: Dictionary = book.to_save()
	book.load_from(JSON.parse_string(JSON.stringify(saved)))
	_expect(book.history.size() == 10 and book.falls == 12, "aller-retour de la clé stats_book")
	# Format des nombres.
	Progression.scientific_numbers = false
	_expect(Progression.format_amount(1170000.0) == "1.17 M", "format 1.17 M (%s)" % Progression.format_amount(1170000.0))
	game.hud_reveal.tablet.toggle_number_format()
	_expect(Progression.format_amount(1170000.0) == "1.17e6", "format 1.17e6 (%s)" % Progression.format_amount(1170000.0))
	game.hud_reveal.tablet.toggle_number_format()
	# Le Registre de la tablette garde la Chronique en bas.
	game.chronicle_entries.append("TEST CHRONIQUE")
	game.hud_reveal.tablet.open_tab("registre")
	game.hud_reveal.tablet._refresh_registre()
	var page: String = game.hud_reveal.tablet._registre_text.text
	_expect(page.find("TOTAUX DE LA PARTIE") >= 0 and page.find("CHRONIQUE") > page.find("TOTAUX DE LA PARTIE"), "Chronique en bas du Registre")
	if failures.is_empty():
		print("STATS_BOOK_TEST_OK")
	else:
		for f in failures:
			print("STATS_BOOK_TEST_FAIL: ", f)
	quit(0 if failures.is_empty() else 1)

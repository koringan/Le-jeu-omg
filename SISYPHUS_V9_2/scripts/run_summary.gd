extends Control

# V16.33 — Le bilan de la chute. Une montée est une « run » : quand le rocher touche le
# pied et que la redescente commence, un cartouche dit ce que la montée a rapporté
# (hauteur, temps, Foi, Révolte, éclats, record) et combien d'achats sont prêts.
# S'il y en a, l'Arbre s'ouvre pendant la redescente : on dépense en marchant, puis
# on relance. À la reprise, la tablette revient comme elle était (refermée, ou sur
# l'onglet d'avant).
# Aucune clé de sauvegarde, rien dans main.gd hormis la création (ui_builder.gd).

const HelladeUI = preload("res://scripts/hellade_ui.gd")
const Progression = preload("res://scripts/progression.gd")

const CENTER_ANCHOR := 0.37
const WIDTH := 520.0
const TOP := 150.0

var game: Node
var panel: PanelContainer
var title_label: Label
var body_label: Label
var last_phase := ""
var start_revolt := 0
var start_fragments := 0
var start_record := 0.0
var opened_tablet := false
var previous_tab := ""
var shown := false
var ready_count := 0
var last_text := ""
var _refresh := 0.0

func setup(main_node: Node, ui_root: Control) -> void:
	game = main_node
	name = "RunSummary"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_left = CENTER_ANCHOR
	anchor_right = CENTER_ANCHOR
	offset_left = -WIDTH * 0.5
	offset_right = WIDTH * 0.5
	offset_top = TOP
	panel = PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.custom_minimum_size = Vector2(WIDTH, 0.0)
	panel.add_theme_stylebox_override("panel", HelladeUI.panel_style())
	add_child(panel)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)
	title_label = Label.new()
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_override("font", HelladeUI.title_font())
	title_label.add_theme_font_size_override("font_size", 22)
	title_label.add_theme_color_override("font_color", Color("f6dfaa"))
	box.add_child(title_label)
	body_label = Label.new()
	body_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_label.add_theme_font_override("font", HelladeUI.body_font())
	body_label.add_theme_font_size_override("font_size", 17)
	box.add_child(body_label)
	visible = false
	ui_root.add_child(self)
	_snapshot()
	last_phase = str(game.ascent_phase)

func _snapshot() -> void:
	start_revolt = int(game.revolt)
	start_fragments = int(game.stone_fragments)
	start_record = float(game.distance_m)

func _process(delta: float) -> void:
	if game == null:
		return
	var phase := str(game.ascent_phase)
	if phase != last_phase:
		var previous := last_phase
		last_phase = phase
		if phase == "descent":
			_on_descent()
		elif phase == "climb" and previous != "":
			_on_climb()
	if shown:
		_refresh += delta
		if _refresh >= 0.5:
			_refresh = 0.0
			ready_count = affordable_count()
			_fill()

func _on_descent() -> void:
	ready_count = affordable_count()
	_fill()
	shown = true
	visible = true
	var tablet = _tablet()
	if ready_count > 0 and tablet != null:
		if not tablet.is_open():
			opened_tablet = true
		elif str(tablet.current) != "arbre":
			previous_tab = str(tablet.current)
		tablet.open_tab("arbre")

func _on_climb() -> void:
	shown = false
	visible = false
	var tablet = _tablet()
	if tablet != null:
		if opened_tablet and tablet.is_open():
			tablet.toggle()
		elif previous_tab != "" and tablet.is_open() and str(tablet.current) == "arbre":
			tablet.open_tab(previous_tab)
	opened_tablet = false
	previous_tab = ""
	_snapshot()

func _tablet():
	var hud = game.get("hud_reveal")
	if hud == null or not is_instance_valid(hud):
		return null
	var tablet = hud.get("tablet")
	return tablet if tablet != null and is_instance_valid(tablet) else null

func _history() -> Array:
	var tablet = _tablet()
	if tablet == null or tablet.get("stats") == null:
		return []
	return tablet.stats.history

# Achats de l'Arbre payables maintenant (nœuds ouverts, non plafonnés).
func affordable_count() -> int:
	var count := 0
	for key in Progression.NODES.keys():
		if game._upgrade_lock_reason(key) != "" or Progression.is_maxed(game.upgrade_levels, key):
			continue
		var price := Progression.cost(key, int(game.upgrade_levels.get(key, 0)))
		if game._currency_amount(str(Progression.NODES[key].currency)) >= price:
			count += 1
	return count

func summary_lines() -> Array[String]:
	var lines: Array[String] = []
	var history := _history()
	var cur: Dictionary = history[history.size() - 1] if history.size() > 0 else {}
	var height := float(cur.get("height", game.distance_m))
	var seconds := float(cur.get("seconds", 0.0))
	var faith := float(cur.get("faith", 0.0))
	var head := "%s m" % Progression.format_amount(height)
	if seconds > 0.0:
		head += " en %d min %02d" % [int(seconds) / 60, int(seconds) % 60]
	lines.append(head)
	var faith_line := "Foi gagnée : +%s" % Progression.format_amount(faith)
	if history.size() >= 2 and seconds > 0.0:
		var prev: Dictionary = history[history.size() - 2]
		var prev_rate := float(prev.get("faith", 0.0)) / maxf(1.0, float(prev.get("seconds", 0.0)))
		var rate := faith / maxf(1.0, seconds)
		if prev_rate > 0.0:
			var change := (rate / prev_rate - 1.0) * 100.0
			faith_line += "  ·  %s%d %% de Foi/s" % ["+" if change >= 0.0 else "", roundi(change)]
	lines.append(faith_line)
	var gains: Array[String] = []
	var revolt_gain := int(game.revolt) - start_revolt
	if revolt_gain > 0:
		gains.append("Révolte +%d" % revolt_gain)
	var shard_gain := int(game.stone_fragments) - start_fragments
	if shard_gain > 0:
		gains.append("Éclats +%d" % shard_gain)
	if float(game.distance_m) > start_record + 0.5:
		gains.append("Record +%s m" % Progression.format_amount(float(game.distance_m) - start_record))
	if not gains.is_empty():
		lines.append("  ·  ".join(gains))
	if ready_count > 0:
		lines.append("%d ACHAT%s PRÊT%s — l'Arbre est ouvert (K)" % [ready_count, "S" if ready_count > 1 else "", "S" if ready_count > 1 else ""])
	else:
		lines.append("Rien à acheter encore : remonte, la Foi suit.")
	return lines

func _fill() -> void:
	var history := _history()
	var n := int(history[history.size() - 1].get("n", game.summit_count)) if history.size() > 0 else int(game.summit_count)
	title_label.text = "BILAN DE LA MONTÉE N°%d" % n
	last_text = "\n".join(summary_lines())
	body_label.text = last_text

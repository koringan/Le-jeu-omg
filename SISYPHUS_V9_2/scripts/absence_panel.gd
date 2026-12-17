extends Node

# V15.61 — « Pendant ton absence ». Au retour (au moins une minute hors ligne), un
# panneau lisible en 5 s dit ce qui s'est passé : durée, mètres poussés par la force
# automatique, Foi et éclats gagnés, état du sillon et des constructions.
# Aucune nouvelle monnaie : ce panneau ne fait que raconter le calcul de _load_game.
# ESPACE, un clic ou une touche le referment (sans donner de coup d'épaule) ; il se
# referme seul au bout de AUTO_CLOSE secondes.

const Progression = preload("res://scripts/progression.gd")

const AUTO_CLOSE := 15.0
const MIN_SECONDS := 60.0

var game: Node
var panel: PanelContainer
var body: Label
var timer := 0.0
var report: Dictionary = {}
var pending := false

func setup(main_node: Node, ui_root: Control) -> void:
	game = main_node
	panel = PanelContainer.new()
	panel.z_index = 23
	panel.name = "AbsencePanel"
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(560, 0)
	panel.position = Vector2(-280, -150)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.05, 0.04, 0.9)
	style.border_color = Color(0.86, 0.66, 0.32, 0.95)
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.content_margin_left = 22
	style.content_margin_right = 22
	style.content_margin_top = 16
	style.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", style)
	ui_root.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	var title := Label.new()
	title.text = "PENDANT TON ABSENCE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color("e8a25c"))
	column.add_child(title)
	body = Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_theme_font_size_override("font_size", 16)
	body.add_theme_color_override("font_color", Color("f2e6cc"))
	column.add_child(body)
	var hint := Label.new()
	hint.text = "ESPACE, clic ou une touche pour reprendre"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color("b49a74"))
	column.add_child(hint)
	panel.visible = false

static func duration_text(seconds: float) -> String:
	var minutes := int(seconds / 60.0)
	if minutes < 60:
		return "%d min" % maxi(1, minutes)
	var hours := minutes / 60
	var rest := minutes % 60
	return "%d h" % hours if rest == 0 else "%d h %02d" % [hours, rest]

static func meters_text(meters: float) -> String:
	if meters >= 10000.0:
		return "%.1f km" % (meters / 1000.0)
	return "%d m" % int(round(meters))

# Lignes du panneau (au plus cinq), d'après le bilan rempli par main.gd au chargement.
static func lines_for(r: Dictionary) -> Array[String]:
	var lines: Array[String] = []
	var away := "Tu es parti %s." % duration_text(float(r.get("elapsed", 0.0)))
	if bool(r.get("capped", false)):
		away += " Les dieux n'en comptent que 8 h."
	lines.append(away)
	var climbed := float(r.get("climbed", 0.0))
	if climbed < 1.0:
		lines.append("Le rocher n'a pas bougé : sans toi, la force automatique ne suffit pas encore.")
	else:
		var text := "Les Fidèles ont poussé le rocher de %s" % meters_text(climbed)
		var gain := float(r.get("record_gain", 0.0))
		if gain >= 1.0:
			text += ", dont %s au-delà de ton record" % meters_text(gain)
		if bool(r.get("stopped_at_summit", false)):
			text += ". Il t'attend là où il faut ta main (sommet ou gardien)"
		lines.append(text + ".")
	var gains := "+%s Foi" % Progression.format_amount(float(r.get("faith", 0.0)))
	if int(r.get("fragments", 0)) > 0:
		gains += " · +%d éclat%s" % [int(r.get("fragments", 0)), "s" if int(r.get("fragments", 0)) > 1 else ""]
	lines.append(gains)
	var memory := float(r.get("memory", 1.0))
	if bool(r.get("below_record", false)):
		if memory > 1.05:
			lines.append("Ton sillon n'a pas bougé : sous ton record, il te porte encore (×%.1f)." % memory)
		else:
			lines.append("Le rocher est hors de ton sillon : rejoins l'ornière pour remonter vite.")
	var works: Array[String] = []
	if bool(r.get("altar_full", false)):
		works.append("l'autel est plein")
	if bool(r.get("reserve_full", false)):
		works.append("le treuil de réserve est plein")
	if not works.is_empty():
		var joined := " et ".join(works)
		lines.append(joined.substr(0, 1).to_upper() + joined.substr(1) + (" : va le recueillir (K)." if works.size() == 1 else " : va les recueillir (K)."))
	return lines

func show_report(r: Dictionary) -> void:
	report = r
	if float(r.get("elapsed", 0.0)) < MIN_SECONDS or not is_instance_valid(panel):
		return
	body.text = "\n".join(lines_for(r))
	pending = true
	timer = AUTO_CLOSE

func close() -> void:
	if is_instance_valid(panel):
		panel.visible = false

func is_open() -> bool:
	return is_instance_valid(panel) and panel.visible

func _process(delta: float) -> void:
	# Le tutoriel passe d'abord : le panneau attend qu'il soit fermé.
	if pending and not (is_instance_valid(game.tutorial_panel) and game.tutorial_panel.visible):
		pending = false
		panel.visible = true
	if not is_open():
		return
	timer -= delta
	if timer <= 0.0:
		close()

func _input(event: InputEvent) -> void:
	if not is_open():
		return
	var pressed: bool = (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	if pressed:
		close()
		get_viewport().set_input_as_handled()

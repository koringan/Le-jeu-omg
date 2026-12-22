extends Control
# Barre d'outils (maquette de l'interface PC) : en bas, au centre de l'espace laissé par la
# tablette, entre le HUD de montée (bas gauche) et la tablette (droite).
# Cinq cases : les gestes des outils de la Forge (1 à 4, tool_gestures.gd) et la poussée
# héroïque (E). Une case se remplit pendant la recharge ; elle brille quand le geste est prêt.
# Un clic vaut la touche. La barre n'apparaît qu'une fois un outil forgé ou une charge héroïque gagnée.

const HelladeUI = preload("res://scripts/hellade_ui.gd")
const Forge = preload("res://scripts/forge.gd")
const ToolGestures = preload("res://scripts/tool_gestures.gd")

const SLOT_SIZE := Vector2(74.0, 62.0)
const GAP := 6.0
const BOTTOM_MARGIN := 14.0
# Centre horizontal de l'espace hors tablette (tablet.gd : 26 % à droite).
const CENTER_ANCHOR := 0.37

var game: Node
var row: HBoxContainer
var slots := {}
# Cases « confier aux Fidèles » ajoutées sous chaque outil de l'onglet Forge.
var auto_boxes := {}
var _refresh := 0.0
# La case E apparaît à la 1re charge héroïque et reste ensuite.
var _heroic_seen := false
var row_width := 0.0

func setup(main_node: Node, ui_root: Control) -> void:
	game = main_node
	name = "ToolBar"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var count := ToolGestures.ORDER.size() + 1
	var width := SLOT_SIZE.x * count + GAP * (count - 1)
	row_width = width
	anchor_left = CENTER_ANCHOR
	anchor_right = CENTER_ANCHOR
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = -width * 0.5
	offset_right = width * 0.5
	offset_top = -SLOT_SIZE.y - BOTTOM_MARGIN
	offset_bottom = -BOTTOM_MARGIN
	row = HBoxContainer.new()
	row.name = "ToolRow"
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(GAP))
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(row)
	for slot in ToolGestures.ORDER:
		_add_slot(slot, str(ToolGestures.GESTURES[slot].key - KEY_0), str(Forge.SLOTS[slot].icon))
	_add_slot("heroic", "E", "✦")
	ui_root.add_child(self)
	visible = false
	_add_auto_boxes()

# Sous les deux boutons de forge de chaque outil (onglet Forge de la tablette), une case
# « Confier aux Fidèles », visible à partir du palier 4 (ToolGestures.AUTO_TIER).
func _add_auto_boxes() -> void:
	var refs = game.get("forge_button_refs")
	if typeof(refs) != TYPE_DICTIONARY:
		return
	for slot in ToolGestures.ORDER:
		var forge_button = refs.get("%s:a" % slot)
		if forge_button == null or not is_instance_valid(forge_button):
			continue
		var box := CheckBox.new()
		box.name = "AutoBox_" + slot
		box.text = "Confier aux Fidèles (%s)" % str(ToolGestures.GESTURES[slot].name)
		box.focus_mode = Control.FOCUS_NONE
		box.add_theme_font_size_override("font_size", 10)
		box.tooltip_text = "Au palier 4, les Fidèles lancent ce geste seuls, dès qu'il est prêt, sur son terrain."
		box.toggled.connect(_on_auto_toggled.bind(slot))
		box.visible = false
		forge_button.get_parent().add_child(box)
		auto_boxes[slot] = box

func _on_auto_toggled(enabled: bool, slot: String) -> void:
	if game.gestures != null:
		game.gestures.set_auto(slot, enabled)

func _refresh_auto_boxes() -> void:
	var g = game.gestures
	for slot in auto_boxes.keys():
		var box: CheckBox = auto_boxes[slot]
		if not is_instance_valid(box):
			continue
		box.visible = not ToolGestures.REPLACED_BY_CHANTIER and g != null and ToolGestures.can_auto(game.tools, str(slot))
		if box.visible:
			box.set_pressed_no_signal(bool(g.auto[slot]))

func _add_slot(id: String, key_label: String, glyph: String) -> void:
	var button := Button.new()
	button.name = "Slot_" + id
	button.custom_minimum_size = SLOT_SIZE
	button.focus_mode = Control.FOCUS_NONE
	button.clip_contents = true
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := HelladeUI.button_style(HelladeUI.INK_DEEP, Color(HelladeUI.BRONZE, 0.8))
		style.content_margin_top = 2.0
		style.content_margin_bottom = 2.0
		style.content_margin_left = 4.0
		style.content_margin_right = 4.0
		if state == "hover":
			style.border_color = HelladeUI.GOLD
		button.add_theme_stylebox_override(state, style)
	button.pressed.connect(_on_pressed.bind(id))
	# Voile de recharge : descend du haut à mesure que le geste revient.
	var veil := ColorRect.new()
	veil.name = "Veil"
	veil.color = Color(HelladeUI.GLAZE, 0.72)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.set_anchors_preset(Control.PRESET_TOP_WIDE)
	button.add_child(veil)
	var key := Label.new()
	key.name = "Key"
	key.text = key_label
	key.position = Vector2(6.0, 2.0)
	key.add_theme_font_size_override("font_size", 13)
	key.add_theme_color_override("font_color", HelladeUI.INCISE)
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(key)
	var icon := Label.new()
	icon.name = "Glyph"
	icon.text = glyph
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.offset_bottom = -16.0
	icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	icon.add_theme_font_size_override("font_size", 22)
	icon.add_theme_color_override("font_color", HelladeUI.LINEN)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(icon)
	var caption := Label.new()
	caption.name = "Caption"
	caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	caption.offset_top = -17.0
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 10)
	caption.add_theme_color_override("font_color", HelladeUI.LINEN_DIM)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.clip_text = true
	button.add_child(caption)
	button.visible = false
	row.add_child(button)
	slots[id] = button

func _on_pressed(id: String) -> void:
	if game == null:
		return
	if id == "heroic":
		if game.has_method("_release_heroic"):
			game._release_heroic()
	elif game.gestures != null:
		game.gestures.trigger(id)

# État d'une case pour l'affichage : {shown, ready, ratio, caption, tip}.
func slot_state(id: String) -> Dictionary:
	if id == "heroic":
		var heroic = game.heroic
		var charges := int(heroic.charges)
		if charges > 0:
			_heroic_seen = true
		return {"shown": _heroic_seen, "unlocked": _heroic_seen, "ready": charges > 0, "ratio": 0.0 if charges > 0 else 1.0,
			"caption": "Héroïque ×%d" % charges, "tip": "E — Poussée héroïque (%d charge%s)" % [charges, "s" if charges > 1 else ""]}
	var g = game.gestures
	if ToolGestures.REPLACED_BY_CHANTIER:
		return {"shown": false, "unlocked": false, "ready": false, "ratio": 1.0, "caption": "", "tip": ""}
	var spec: Dictionary = ToolGestures.GESTURES[id]
	var unlocked: bool = g != null and g.unlocked(id)
	var ratio: float = g.cooldown_ratio(id) if unlocked else 1.0
	var auto_on: bool = unlocked and bool(g.auto[id])
	var caption := str(spec.name) if unlocked else "—"
	if auto_on:
		caption = "Fidèles"
	var tip := "%d — %s : %s" % [int(spec.key) - KEY_0, spec.name, spec.detail]
	if not unlocked:
		tip += "\nForge d'abord : %s" % str(Forge.SLOTS[id].title).capitalize()
	elif auto_on:
		tip += "\nConfié aux Fidèles : part seul sur son terrain."
	if unlocked and ratio > 0.0:
		tip += "\nDe retour dans %d s" % int(ceil(float(g.cooldowns[id])))
	return {"shown": unlocked, "unlocked": unlocked, "ready": unlocked and ratio <= 0.0, "ratio": ratio, "caption": caption, "tip": tip}

func should_show() -> bool:
	if game == null or str(game.ascent_phase) != "climb":
		return false
	if int(game.heroic.charges) > 0:
		return true
	if ToolGestures.REPLACED_BY_CHANTIER:
		return false
	for slot in ToolGestures.ORDER:
		if Forge.tier_of(game.tools, slot) > 0:
			return true
	return false

func _process(delta: float) -> void:
	if game == null:
		return
	_refresh -= delta
	if _refresh > 0.0:
		return
	_refresh = 0.1
	_refresh_auto_boxes()
	visible = should_show()
	if not visible:
		return
	for id in slots.keys():
		var state := slot_state(str(id))
		var button: Button = slots[id]
		# Seulement les cases utilisables : pas de case vide ni grisée.
		button.visible = bool(state.shown)
		if not button.visible:
			continue
		button.tooltip_text = str(state.tip)
		button.disabled = not bool(state.ready)
		var veil := button.get_node("Veil") as ColorRect
		veil.size = Vector2(button.size.x, button.size.y * float(state.ratio))
		(button.get_node("Caption") as Label).text = str(state.caption)
		var glyph := button.get_node("Glyph") as Label
		glyph.add_theme_color_override("font_color", HelladeUI.GOLD if bool(state.ready) else HelladeUI.LINEN)

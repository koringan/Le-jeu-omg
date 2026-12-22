extends Node

# V15.46 — Les Stèles des vœux. À la redescente, les vœux offerts par les dieux se
# dressent sur les bords du chemin, par paires : la première vers 50 % de la
# redescente, la seconde vers 70 %. Toucher une stèle (Q/D) prononce son vœu ; le
# centre reste libre et vaut « aucun vœu » (c'est là que tombent les éclats du Cri).
# Si la redescente est trop courte, ou si la partie est chargée en pleine redescente,
# le panneau modal d'ascent_rites.gd sert de repli.

const Vows = preload("res://scripts/vows.gd")
const RuinsKit = preload("res://scripts/ruins_kit.gd")
const TerrainSurface = preload("res://scripts/terrain_surface.gd")
const HelladeUI = preload("res://scripts/hellade_ui.gd")

# V15.51 (DA) : chaque stèle porte, gravés et dorés sur la face tournée vers le
# joueur, le signe et le nom grec du dieu qui offre le vœu.
const VOW_GODS := {
	"fardeau": ["ϟ", "ΖΕΥΣ"], "silence": ["☾", "ΑΙΔΗΣ"], "sueur": ["⚖", "ΗΡΑ"],
	"augure": ["☀", "ΑΠΟΛΛΩΝ"], "pierre": ["◆", "ΓΑΙΑ"], "hate": ["☿", "ΕΡΜΗΣ"], "orgueil": ["⚔", "ΑΡΗΣ"],
}

const PAIR_AT := [0.5, 0.7]
# Au-dessus de chaque stèle : le nom du vœu et une ligne de 4 à 6 mots ; le détail
# est dans le bandeau d'annonce et le Registre.
const SHORT := {
	"fardeau": "Moins de force, plus de Révolte",
	"silence": "Foi seulement en poussant",
	"sueur": "Moins de souffle, plus de Foi",
	"augure": "Deux fois plus d'offrandes",
	"pierre": "Des éclats à chaque sommet",
	"hate": "La mémoire porte plus vite",
	"orgueil": "Plus de force, faux pas coûteux",
}
const HITBOX := 0.8
const MIN_SPAN_WORLD := 20.0
const SIDE_INSET := 0.55

var game: Node
var active := false
var used := false
var chosen := ""
var steles: Array[Dictionary] = []
var _mesh: Mesh
var _material: StandardMaterial3D

func setup(main_node: Node) -> void:
	game = main_node

# Position (fraction de la redescente, côté) de la i-ème stèle : 0/1 = première paire.
static func slot(i: int) -> Dictionary:
	return {"t": float(PAIR_AT[mini(i / 2, PAIR_AT.size() - 1)]), "side": -1.0 if i % 2 == 0 else 1.0}

static func lane_x(side: float, lane_min: float, lane_max: float) -> float:
	return lane_min + SIDE_INSET if side < 0.0 else lane_max - SIDE_INSET

# V15.93 — Les stèles se taillent pendant la chute (prepare, puis prepare_step : une par image),
# cachées ; begin() les montre. Dresser d'un coup leurs gravures (Label3D, police 96 px) coûtait
# jusqu'à 35 ms à la première image de la redescente (tests/frame_cost_test.gd).
var _prep_args: Array = []
var _prep_nodes: Array[Dictionary] = []

func prepare(keys: Array, from_z: float, to_z: float, lane_min: float, lane_max: float) -> void:
	_discard_prepared()
	_prep_args = [keys.duplicate(), from_z, to_z, lane_min, lane_max]

func prepare_step() -> void:
	if _prep_args.is_empty() or _prep_nodes.size() >= _stele_total(_prep_args[0], _prep_args[1], _prep_args[2]):
		return
	var stele := _build(_prep_nodes.size(), _prep_args[0], _prep_args[1], _prep_args[2], _prep_args[3], _prep_args[4])
	(stele.node as Node3D).visible = false
	_prep_nodes.append(stele)

func _stele_total(keys: Array, from_z: float, to_z: float) -> int:
	if keys.is_empty() or absf(to_z - from_z) < MIN_SPAN_WORLD:
		return 0
	return mini(keys.size(), PAIR_AT.size() * 2)

func _discard_prepared() -> void:
	for stele in _prep_nodes:
		if is_instance_valid(stele.node):
			stele.node.queue_free()
	_prep_nodes.clear()
	_prep_args = []

# Dresse les stèles. Rend false (repli sur le panneau) si la redescente est trop courte.
func begin(keys: Array, from_z: float, to_z: float, lane_min: float, lane_max: float) -> bool:
	# Stèles taillées pendant la chute pour exactement cette redescente : on les garde.
	var reuse: bool = _prep_args == [keys, from_z, to_z, lane_min, lane_max]
	# Tableau typé dans les deux cas (un [] nu, non typé, levait une erreur de script).
	var ready_nodes: Array[Dictionary] = []
	if reuse:
		ready_nodes = _prep_nodes.duplicate()
	if reuse:
		_prep_nodes.clear()
		_prep_args = []
	clear()
	used = false
	chosen = ""
	var total := _stele_total(keys, from_z, to_z)
	if total == 0:
		for stele in ready_nodes:
			stele.node.queue_free()
		return false
	for i in range(total):
		var stele: Dictionary = ready_nodes[i] if i < ready_nodes.size() else _build(i, keys, from_z, to_z, lane_min, lane_max)
		(stele.node as Node3D).visible = true
		steles.append(stele)
	active = true
	return true

func _build(i: int, keys: Array, from_z: float, to_z: float, lane_min: float, lane_max: float) -> Dictionary:
	if _mesh == null:
		_mesh = RuinsKit.stele(0.62, 1.7, 0.24)
		# Calcaire usé (même pierre photo et même teinte que les marches antiques),
		# plus un prisme blanc lisse.
		_material = StandardMaterial3D.new()
		_material.albedo_texture = TerrainSurface.ROCK_ALBEDO
		_material.normal_enabled = true
		_material.normal_texture = TerrainSurface.ROCK_NORMAL
		_material.albedo_color = Color("f5ecdf")
		_material.uv1_triplanar = true
		_material.uv1_scale = Vector3(0.9, 0.9, 0.9)
		_material.roughness = 0.9
	var s := slot(i)
	var z := lerpf(from_z, to_z, float(s.t))
	var x := lane_x(float(s.side), lane_min, lane_max)
	var root := Node3D.new()
	root.name = "VowStele%d" % i
	game.add_child(root)
	root.global_position = Vector3(x, game._surface_y(z) + 0.85, z)
	var body := MeshInstance3D.new()
	body.mesh = _mesh
	var material := _material.duplicate() as StandardMaterial3D
	body.material_override = material
	root.add_child(body)
	_engrave(root, str(keys[i]))
	var label := Label3D.new()
	label.text = "%s\n%s" % [Vows.title(str(keys[i])), str(SHORT.get(str(keys[i]), ""))]
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 40
	label.pixel_size = 0.006
	label.outline_size = 10
	label.modulate = Color("f6dfaa")
	label.position = Vector3(0.0, 1.45, 0.0)
	root.add_child(label)
	# La deuxième paire reste muette tant que la première n'est pas dépassée.
	label.visible = i < 2
	return {"key": str(keys[i]), "x": x, "z": z, "node": root, "material": material, "label": label}

# Redescente : la stèle touchée prononce son vœu ; les autres s'éteignent.
func update(descent_z: float, descent_x: float) -> void:
	if not active:
		return
	# Première paire dépassée : les libellés de la seconde paire apparaissent.
	if steles.size() > 2 and descent_z > float(steles[0].z) + HITBOX:
		for i in range(2, steles.size()):
			(steles[i].label as Label3D).visible = true
	if chosen != "":
		return
	for stele in steles:
		if absf(descent_z - float(stele.z)) <= HITBOX and absf(descent_x - float(stele.x)) <= HITBOX:
			chosen = str(stele.key)
			for other in steles:
				var material: StandardMaterial3D = other.material
				var label: Label3D = other.label
				if other == stele:
					material.emission_enabled = true
					material.emission = Color("ffcf6a")
					material.emission_energy_multiplier = 0.9
					label.modulate = Color("ffd77a")
				else:
					material.albedo_color = Color("7d7466")
					label.modulate = Color(0.6, 0.55, 0.48, 0.5)
			if game.has_method("_show_banner"):
				game._show_banner("VŒU PRONONCÉ — %s" % Vows.title(chosen), 2.4)
			if game.has_method("_play_sfx"):
				game._play_sfx(game.event_sfx)
			return

# Le joueur simulé vise une stèle (ou le centre) : x à suivre.
func autopilot_x(descent_z: float, fallback_x: float, wanted: int) -> float:
	if not active or chosen != "" or wanted < 0 or wanted >= steles.size():
		return fallback_x
	return float(steles[wanted].x)

# Fin de la redescente : rend le vœu touché ("" = centre, aucun vœu) et retire les stèles.
func finish() -> String:
	if not active:
		return ""
	used = true
	active = false
	clear()
	return chosen

func clear() -> void:
	_discard_prepared()
	for stele in steles:
		if is_instance_valid(stele.node):
			stele.node.queue_free()
	steles.clear()
	active = false

# HUD allégé : les libellés sont gravés sur les stèles ; l'annonce en bandeau ne
# sert qu'aux premières redescentes (et à la partie libre, où le texte change).
const ANNOUNCE_DESCENTS := 3

func announce_text() -> String:
	if is_instance_valid(game) and int(game.get("summit_count")) > ANNOUNCE_DESCENTS and not bool(game.get("gods_bored")):
		return ""
	var names: Array[String] = []
	for stele in steles:
		names.append(("◀ " if float(stele.x) < 0.0 else "") + Vows.title(str(stele.key)) + (" ▶" if float(stele.x) > 0.0 else ""))
	var lead := "TU TE PROMETS : " if is_instance_valid(game) and bool(game.get("gods_bored")) else "LES DIEUX PROPOSENT : "
	return lead + " · ".join(names) + " — le centre : aucun vœu"

# Signe et nom du dieu, dorés, sur la face de la stèle tournée vers la montée
# (le joueur redescend vers +z : il voit la face -z).
func _engrave(root: Node3D, key: String) -> void:
	var god: Array = VOW_GODS.get(key, ["", ""])
	if str(god[1]) == "":
		return
	var font := HelladeUI.body_font(700)
	var lines := [[str(god[0]), 0.42, 96], [str(god[1]), 0.08, 44]]
	for line in lines:
		var mark := Label3D.new()
		mark.name = "Engraving"
		mark.text = str(line[0])
		if font != null:
			mark.font = font
		mark.font_size = int(line[2])
		mark.pixel_size = 0.004
		mark.outline_size = 3
		mark.outline_modulate = Color(0.25, 0.17, 0.08, 0.8)
		mark.modulate = Color("d9a63c")
		mark.double_sided = false
		mark.rotation.y = PI
		mark.position = Vector3(0.0, float(line[1]), -0.128)
		root.add_child(mark)

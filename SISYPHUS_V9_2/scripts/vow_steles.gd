extends Node

# V15.46 — Les Stèles des vœux. À la redescente, les vœux offerts par les dieux se
# dressent sur les bords du chemin, par paires : la première vers 50 % de la
# redescente, la seconde vers 70 %. Toucher une stèle (Q/D) prononce son vœu ; le
# centre reste libre et vaut « aucun vœu » (c'est là que tombent les éclats du Cri).
# Si la redescente est trop courte, ou si la partie est chargée en pleine redescente,
# le panneau modal d'ascent_rites.gd sert de repli.

const Vows = preload("res://scripts/vows.gd")
const RuinsKit = preload("res://scripts/ruins_kit.gd")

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
	"orgueil": "Plus de force, coups ratés coûteux",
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

# Dresse les stèles. Rend false (repli sur le panneau) si la redescente est trop courte.
func begin(keys: Array, from_z: float, to_z: float, lane_min: float, lane_max: float) -> bool:
	clear()
	used = false
	chosen = ""
	if keys.is_empty() or absf(to_z - from_z) < MIN_SPAN_WORLD:
		return false
	if _mesh == null:
		_mesh = RuinsKit.stele(0.62, 1.7, 0.24)
		_material = StandardMaterial3D.new()
		_material.albedo_color = Color("d8c9a6")
		_material.roughness = 0.88
	for i in range(mini(keys.size(), PAIR_AT.size() * 2)):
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
		steles.append({"key": str(keys[i]), "x": x, "z": z, "node": root, "material": material, "label": label})
	active = true
	return true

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
	for stele in steles:
		if is_instance_valid(stele.node):
			stele.node.queue_free()
	steles.clear()
	active = false

func announce_text() -> String:
	var names: Array[String] = []
	for stele in steles:
		names.append(("◀ " if float(stele.x) < 0.0 else "") + Vows.title(str(stele.key)) + (" ▶" if float(stele.x) > 0.0 else ""))
	return "LES DIEUX PROPOSENT : " + " · ".join(names) + " — le centre : aucun vœu"

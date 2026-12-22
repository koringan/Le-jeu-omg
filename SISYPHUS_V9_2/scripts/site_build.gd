extends Node3D
## Chantier libre (prototype, fil gameplay) : bâtir le chemin (cols 7 à 12).
## Une fois le muret des Fidèles plein, les pierres vont au soutènement (cols 7-8) puis au
## tronçon bâti (cols 9-12) : un mur de pierres sèches posé au bord du ravin, plus bas sur le
## chemin. Chaque col bâti adoucit la pente : +6 % de Foi par mètre en montée
## (PassPlan.built_faith_multiplier, lu par main._faith_per_meter).

const PassPlan = preload("res://scripts/pass_plan.gd")

const RADIUS := 1.9
const PER_ROW := 8

var site: Node
var laid := 0
var needed := 0
var _anchor: Node3D

func setup(pass_site: Node) -> void:
	site = pass_site
	name = "SiteBuild"

func clear() -> void:
	if is_instance_valid(_anchor):
		_anchor.queue_free()
	_anchor = null
	laid = 0
	needed = 0

func begin(col: int, col_z: float) -> void:
	clear()
	needed = PassPlan.build_needed(col)
	if needed <= 0:
		return
	_anchor = Node3D.new()
	_anchor.name = "Soutenement" if col < PassPlan.HEAVY_FROM else "TronconBati"
	add_child(_anchor)
	# Au bord du ravin (x < 0), plus bas que le muret des Fidèles : on porte plus loin.
	var z := col_z + PassPlan.depot_offset(col) + 4.5
	_anchor.global_position = Vector3(-float(site.LANE) + 0.7, float(site.game._surface_y(z)), z)

func active() -> bool:
	return needed > 0 and laid < needed

func drop_position() -> Vector3:
	return _anchor.global_position if is_instance_valid(_anchor) else Vector3.INF

func near(p: Vector3) -> bool:
	if not is_instance_valid(_anchor):
		return false
	var a := _anchor.global_position
	return Vector2(a.x - p.x, a.z - p.z).length() <= RADIUS

func lay(count: int) -> int:
	var n := mini(count, needed - laid)
	for k in range(n):
		var node: Node3D = site._rock_node(0.46, laid)
		var row := laid / PER_ROW
		var col := laid % PER_ROW
		# Le mur suit le chemin vers le bas (z+), assise après assise.
		node.position = Vector3(0.0, 0.22 + 0.3 * float(row), -1.6 + 0.42 * float(col))
		node.rotation.y = 0.4 * float(laid % 3)
		_anchor.add_child(node)
		laid += 1
		site.economy.on_deposit(1)
	return n

func status_text() -> String:
	if needed <= 0:
		return ""
	return " · %s : %d/%d" % ["Soutènement" if needed < 30 else "Tronçon bâti", laid, needed]

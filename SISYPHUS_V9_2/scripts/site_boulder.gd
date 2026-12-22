extends Node3D
## Chantier libre (prototype, fil gameplay) : les gros rochers du col, trop lourds pour la
## pioche. Sisyphe glisse le levier dessous et pèse (E ou clic MAINTENU, sans rythme à tenir) ;
## le rocher se soulève peu à peu, bascule dans le ravin et éclate en pierres à porter.
## Le levier de la Forge raccourcit la pesée ; au palier 3, c'est la grue.
## Les Fidèles ne touchent pas aux gros rochers : c'est l'ouvrage de Sisyphe.

const PassPlan = preload("res://scripts/pass_plan.gd")

const REACH := 2.1
const SIZE := 2.0
## La pesée retombe doucement si on lâche (jamais d'un coup).
const RELAX_PER_SECOND := 0.12
const TOPPLE_SECONDS := 1.1

var site: Node
var rocks: Array[Dictionary] = []
var auto_hold := false
var holding := false

func setup(pass_site: Node) -> void:
	site = pass_site
	name = "SiteBoulders"

func clear() -> void:
	for r in rocks:
		if is_instance_valid(r.node):
			(r.node as Node3D).queue_free()
	rocks.clear()
	holding = false

## Les gros rochers se dressent avec les blocs du col (aperçu pendant la montée compris).
func build(col: int, col_z: float, lane: float) -> void:
	clear()
	var n := PassPlan.boulders(col)
	for i in range(n):
		var x := (-lane * 0.45) if i % 2 == 0 else (lane * 0.45)
		var z := col_z - 3.4 - 1.2 * float(i / 2)
		var heavy := PassPlan.heavy_boulder(col, i)
		var node: Node3D = site._rock_node(SIZE * (1.35 if heavy else 1.0), i + 7)
		node.name = "GrosRocher%d" % i
		add_child(node)
		var y := float(site.game._surface_y(z)) + SIZE * 0.4
		node.global_position = Vector3(x, y, z)
		node.rotation.y = 0.7 * float(i)
		rocks.append({"node": node, "base": node.global_position, "pry": 0.0, "done": false, "falling": -1.0, "heavy": heavy})

func left() -> int:
	var n := 0
	for r in rocks:
		if not bool(r.done):
			n += 1
	return n

func nearest(walker: Vector3, radius: float) -> int:
	var best := -1
	var best_d := radius
	for i in range(rocks.size()):
		var r: Dictionary = rocks[i]
		if bool(r.done) or float(r.falling) >= 0.0:
			continue
		var b: Vector3 = r.base
		var d := Vector2(b.x - walker.x, b.z - walker.z).length()
		if d < best_d:
			best_d = d
			best = i
	return best

## Cible du joueur simulé : le gros rocher restant le plus proche (INF s'il n'y en a plus).
func target(walker: Vector3) -> Vector3:
	var i := nearest(walker, INF)
	return Vector3.INF if i < 0 else (rocks[i].base as Vector3)

func heavy_left() -> bool:
	for r in rocks:
		if bool(r.heavy) and not bool(r.done):
			return true
	return false

func _lever_tier() -> int:
	var game = site.game
	return int(game.tools.get("levier", 0)) if game != null else 0

func _held() -> bool:
	if auto_hold:
		return true
	return Input.is_physical_key_pressed(KEY_E) or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)

func _process(delta: float) -> void:
	if site == null or not bool(site.active) or bool(site.game.game_paused):
		holding = false
		_animate_falls(delta)
		return
	var walker: Vector3 = site.walker
	var i := nearest(walker, REACH)
	holding = i >= 0 and int(site.carried) == 0 and _held()
	if holding:
		# Les Fidèles tendent un bâton d'olivier à qui n'a pas encore de levier.
		if _lever_tier() < 1:
			site.game.tools["levier"] = 1
			if site.game.has_method("_apply_tool_visuals"):
				site.game._apply_tool_visuals()
			site._banner("LES FIDÈLES TE TENDENT UN BÂTON D'OLIVIER — garde E enfoncé pour peser", 4.0)
		var r: Dictionary = rocks[i]
		var seconds := PassPlan.heavy_pry_seconds(_lever_tier()) if bool(r.heavy) else PassPlan.pry_seconds(_lever_tier())
		r.pry = minf(1.0, float(r.pry) + delta / seconds)
		site.heading = atan2(-((r.base as Vector3).x - walker.x), -((r.base as Vector3).z - walker.z))
		if float(r.pry) >= 1.0:
			r.falling = 0.0
			site.game.guardian_impact_timer = maxf(float(site.game.guardian_impact_timer), 0.35)
	for k in range(rocks.size()):
		var r: Dictionary = rocks[k]
		if not bool(r.done) and float(r.falling) < 0.0:
			if not holding or k != i:
				r.pry = maxf(0.0, float(r.pry) - RELAX_PER_SECOND * delta)
			var node := r.node as Node3D
			if is_instance_valid(node):
				# Le rocher se soulève côté levier à mesure de la pesée.
				node.global_position = (r.base as Vector3) + Vector3(0.0, 0.35 * float(r.pry), 0.0)
				node.rotation.z = -0.45 * float(r.pry) * signf((r.base as Vector3).x + 0.001)
	_animate_falls(delta)

## Bascule puis éclat : il roule vers le bord et laisse ses pierres sur le chemin.
func _animate_falls(delta: float) -> void:
	for r in rocks:
		if bool(r.done) or float(r.falling) < 0.0:
			continue
		r.falling = float(r.falling) + delta
		var t := clampf(float(r.falling) / TOPPLE_SECONDS, 0.0, 1.0)
		var node := r.node as Node3D
		var base: Vector3 = r.base
		var away := signf(base.x + 0.001)
		if is_instance_valid(node):
			node.global_position = base + Vector3(away * 1.6 * t, 0.35 - 0.6 * t * t, 0.0)
			node.rotation.z = -away * (0.45 + 1.6 * t)
		if t >= 1.0:
			r.done = true
			if is_instance_valid(node):
				node.queue_free()
			for k in range(PassPlan.STONES_PER_BOULDER):
				site._spawn_stone(base + Vector3(0.5 * (float(k % 2) - 0.5) - away * 0.4, 0.0, 0.5 * float(k / 2)))
			site.game.guardian_impact_timer = maxf(float(site.game.guardian_impact_timer), 0.3)
			site.boulders_toppled += 1

func status_text() -> String:
	if rocks.is_empty():
		return ""
	var s := " · Gros rochers : %d/%d" % [rocks.size() - left(), rocks.size()]
	if holding:
		var i := nearest(site.walker, REACH)
		if i >= 0:
			s += " (pesée %d %%)" % int(round(float(rocks[i].pry) * 100.0))
			if bool(rocks[i].heavy) and _lever_tier() < PassPlan.CRANE_TIER:
				s += " — trop lourd pour le levier : la grue (Forge) le lèverait en 2 s"
	return s

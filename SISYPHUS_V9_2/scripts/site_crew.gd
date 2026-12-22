extends Node3D
## Chantier libre (prototype, fil gameplay) : les Fidèles au travail, visibles.
## À partir du 3e col, des Fidèles montent au col avec Sisyphe : casseurs (frappent les blocs)
## et porteurs (portent les pierres au chantier), à tour de rôle. Plus lents que lui : il garde
## le gros de l'ouvrage, et seul il bascule les gros rochers (site_boulder.gd).
## Pendant la montée, ils dégagent déjà une part du col suivant (PassPlan.prework_blocks) :
## le chantier s'ouvre avec ces blocs cassés et leurs pierres posées au muret.

const PassPlan = preload("res://scripts/pass_plan.gd")
const Progression = preload("res://scripts/progression.gd")
const FollowerFigure = preload("res://scripts/follower_figure.gd")

const HIT_SECONDS := 1.5
const WALK := 1.4
const REACH := 1.3

var site: Node
var workers: Array[Dictionary] = []
## Secondes de montée depuis le dernier chantier (travail préparé au col suivant).
var climb_seconds := 0.0
var prework_done := 0
var crew_hits := 0
var crew_deposits := 0

func setup(pass_site: Node) -> void:
	site = pass_site
	name = "SiteCrew"

func crew_size(col: int) -> int:
	var game = site.game
	var count := 0
	if game != null and "upgrade_levels" in game:
		count = Progression.fideles_count(game.upgrade_levels)
	return PassPlan.crew_size(col, count)

## Cadence des Fidèles : l'Atelier les fait frapper plus vite.
func hit_seconds() -> float:
	var game = site.game
	if game != null and "upgrade_levels" in game:
		return HIT_SECONDS / Progression.fideles_pace(game.upgrade_levels)
	return HIT_SECONDS

## Appelé pendant la montée (pass_site.tick_climb) : le travail s'accumule.
func tick_climb(delta: float) -> void:
	climb_seconds += delta

## Début du chantier : blocs déjà dégagés pendant la montée, puis les Fidèles prennent place.
func begin(col: int) -> void:
	clear()
	var n := crew_size(col)
	prework_done = PassPlan.prework_blocks(col, n, climb_seconds)
	climb_seconds = 0.0
	var pre := prework_done
	for b in site.blocks:
		if pre <= 0:
			break
		if bool(b.broken):
			continue
		b.broken = true
		if is_instance_valid(b.node):
			(b.node as Node3D).queue_free()
		# Le muret d'abord, puis le mur bâti : pas une pierre de trop au muret.
		for k in range(PassPlan.STONES_PER_BLOCK):
			if site.deposited < PassPlan.depot_needed(col) or not site.build.active():
				site._deposit_one(true)
			else:
				site.build.lay(1)
		pre -= 1
	for i in range(n):
		var fig: Node3D = FollowerFigure.new(20 + i)
		add_child(fig)
		if is_instance_valid(fig.get("torch")):
			(fig.torch as Node3D).visible = false
		var start := Vector3(site.walker.x + 0.9 * float(i + 1), 0.0, site.walker.z + 1.2)
		fig.global_position = Vector3(start.x, float(site.game._surface_y(start.z)), start.z)
		var carry: Node3D = site._rock_node(0.34, i)
		carry.visible = false
		add_child(carry)
		workers.append({"fig": fig, "role": "casseur" if i % 2 == 0 else "porteur", "cool": HIT_SECONDS, "carry": 0, "carry_node": carry})
	if prework_done > 0:
		site._banner("LES FIDÈLES ONT DÉJÀ DÉGAGÉ %d BLOCS PENDANT TA MONTÉE" % prework_done, 4.0)
	elif n > 0:
		site._banner("%d FIDÈLE%s MONTE%s TRAVAILLER AVEC TOI" % [n, "S" if n > 1 else "", "NT" if n > 1 else ""], 4.0)

func clear() -> void:
	for w in workers:
		if is_instance_valid(w.fig):
			(w.fig as Node3D).queue_free()
		if is_instance_valid(w.carry_node):
			(w.carry_node as Node3D).queue_free()
	workers.clear()

func _process(delta: float) -> void:
	if site == null or not bool(site.active) or bool(site.game.game_paused):
		return
	for w in workers:
		var fig := w.fig as Node3D
		if not is_instance_valid(fig):
			continue
		var target := Vector3.INF
		var role: String = w.role
		# Un casseur sans bloc devient porteur, et inversement.
		if role == "casseur" and site.blocks_left() == 0:
			role = "porteur"
		if role == "porteur" and int(w.carry) == 0 and site.stones.is_empty() and site.blocks_left() > 0:
			role = "casseur"
		if role == "casseur":
			var i := _nearest_block(fig.global_position)
			if i >= 0:
				target = site.blocks[i].base
				if _flat(fig.global_position, target) <= REACH:
					target = Vector3.INF
					_face(fig, site.blocks[i].base)
					w.cool = float(w.cool) - delta
					if float(w.cool) <= 0.0:
						w.cool = hit_seconds()
						crew_hits += 1
						# Le Fidèle frappe à la masse : mêmes éclats qu'un coup de pioche, côté Fidèle.
						site._damage_block(i, "pick", (site.blocks[i].base as Vector3).lerp(fig.global_position, 0.3) + Vector3(0.0, 0.3, 0.0))
		else:
			if int(w.carry) > 0:
				target = site.drop_target()
				var to_build: bool = site.depot_full()
				if _flat(fig.global_position, target) <= (float(site.build.RADIUS) if to_build else float(site.DEPOT_RADIUS)):
					w.carry = 0
					crew_deposits += 1
					if to_build:
						site.build.lay(1)
					else:
						site._deposit_one(true)
					target = Vector3.INF
			else:
				var s := _nearest_stone(fig.global_position)
				if s >= 0:
					var node := site.stones[s].node as Node3D
					target = node.global_position
					if _flat(fig.global_position, target) <= 0.8:
						node.queue_free()
						site.stones.remove_at(s)
						w.carry = 1
						target = Vector3.INF
		if target != Vector3.INF:
			var d := Vector2(target.x - fig.global_position.x, target.z - fig.global_position.z)
			if d.length() > 0.05:
				var step := d.normalized() * minf(d.length(), WALK * delta * hit_pace())
				var p := fig.global_position + Vector3(step.x, 0.0, step.y)
				p.y = float(site.game._surface_y(p.z))
				fig.global_position = p
				_face(fig, target)
		var cn := w.carry_node as Node3D
		if is_instance_valid(cn):
			cn.visible = int(w.carry) > 0
			cn.global_position = fig.global_position + Vector3(0.0, 1.85, 0.0)

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _face(fig: Node3D, at: Vector3) -> void:
	fig.rotation.y = atan2(-(at.x - fig.global_position.x), -(at.z - fig.global_position.z)) + PI

## Le bloc libre le plus proche, en laissant à Sisyphe celui qu'il frappe.
func _nearest_block(from: Vector3) -> int:
	var mine: int = site._nearest_block(float(site.REACH))
	var best := -1
	var best_d := INF
	for i in range(site.blocks.size()):
		if bool(site.blocks[i].broken) or i == mine:
			continue
		var d := _flat(from, site.blocks[i].base)
		if d < best_d:
			best_d = d
			best = i
	return best

func _nearest_stone(from: Vector3) -> int:
	var best := -1
	var best_d := INF
	for i in range(site.stones.size()):
		var node := site.stones[i].node as Node3D
		if not is_instance_valid(node):
			continue
		var d := _flat(from, node.global_position)
		if d < best_d:
			best_d = d
			best = i
	return best

func carrying() -> int:
	var n := 0
	for w in workers:
		n += int(w.carry)
	return n

func status_text() -> String:
	if workers.is_empty():
		return ""
	return " · Fidèles : %d" % workers.size()

## Allure des Fidèles qui portent : la même que leur cadence de frappe.
func hit_pace() -> float:
	return HIT_SECONDS / hit_seconds()

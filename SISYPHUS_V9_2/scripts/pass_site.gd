extends Node3D

# PROTOTYPE « chantier libre » (branche claude/chantier-proto, hors main).
# Chaque sommet est un col éboulé : le rocher bute dessus, les dieux le font choir,
# puis Sisyphe reste au col, marche librement (ZQSD, caméra au clic droit), casse les
# blocs (clic gauche ou E), ramasse les pierres en marchant dessus et les porte au
# chantier des Fidèles. À 3 pierres déposées, les Fidèles lui remettent la pioche.
# Quand tous les blocs sont cassés et les pierres posées, le col s'ouvre : Sisyphe
# redescend et la montée suivante va jusqu'au col d'après.
# Sauvegarde : clé optionnelle "chantier" {"open": n}. Absente (ancienne partie),
# tous les cols jusqu'au nombre de sommets atteints sont ouverts.

const StrikeEffects = preload("res://scripts/strike_effects.gd")
# Décor du col (fil terrain) : éboulis, blocs, muret à bâtir, dépôt, marche hors du chemin.
const PassScenery = preload("res://scripts/pass_scenery.gd")
const PROTO_PASSES := 2          # cols jouables dans le prototype (les suivants s'ouvrent seuls)
const BLOCKS_PER_PASS := 5
const STONES_PER_BLOCK := 2
const STONES_NEEDED := 6
const PICKAXE_AT := 3
const HAND_HITS := 3
const PICKAXE_HITS := 1
const WALK_SPEED := 3.2          # unités monde par seconde
const RUN_FACTOR := 1.6
const REACH := 1.5
const PICK_RADIUS := 0.85
const DEPOT_RADIUS := 1.7
const STRIKE_COOLDOWN := 0.35
const LANE := 3.6
const BLOCK_RADIUS := 0.8        # Sisyphe contourne les blocs
const CARRY_CAPACITY := 1

var game: Node
var open_passes := 0
var has_pickaxe := false
var active := false
var done_timer := -1.0
var pass_index := 0
var col_z := 0.0
var walker := Vector3.ZERO
var heading := PI
var moving := false
var carried := 0
var deposited := 0
var blocks: Array[Dictionary] = []
var stones: Array[Dictionary] = []
var _strike_cooldown := 0.0
var _depot: Node3D
var _wall: Node3D
var _carry_node: MeshInstance3D
var _label: Label
var _layer: CanvasLayer
var _preview_index := -1
var _block_mesh: BoxMesh
var _stone_mesh: BoxMesh
var _rock_material: StandardMaterial3D
var _stone_material: StandardMaterial3D
var strikes := 0
# Éclats, poussière, fissures et sons des coups (strike_effects.gd, fil effets).
var strike_effects: Node3D
var autopilot := false
# Gestes de Sisyphe (sisyphus_worker.gd, fil Sisyphe) : coups, pierre soulevée et posée.
var _worker: RefCounted
# Clic ou E gardé enfoncé : les coups s'enchaînent.
var _holding := false
var _lifting: Node3D
var _laid: Array[Node3D] = []
var _scenery: Node3D

# Fil gameplay : contenu des cols 1 à 6 (pass_plan.gd), gros rochers au levier
# (site_boulder.gd), Fidèles au travail (site_crew.gd), Forge liée aux cols.
const PassPlan = preload("res://scripts/pass_plan.gd")
const SiteBoulder = preload("res://scripts/site_boulder.gd")
const SiteCrew = preload("res://scripts/site_crew.gd")
const ChantierEconomy = preload("res://scripts/chantier_economy.gd")
const SiteBuild = preload("res://scripts/site_build.gd")
var build: Node3D
var economy: Node
const Forge = preload("res://scripts/forge.gd")
const PavedRoad = preload("res://scripts/paved_road.gd")
# V16.29 : la route pavée par les pierres du chantier (paved_road.gd).
var road: Node3D
var paved_announced := false
var boulders: Node3D
var crew: Node3D
var boulders_toppled := 0

func setup(main_node: Node) -> void:
	game = main_node
	name = "PassSite"
	strike_effects = StrikeEffects.new()
	add_child(strike_effects)
	strike_effects.setup(game)
	road = PavedRoad.new()
	road.setup(game)
	add_child(road)
	boulders = SiteBoulder.new()
	boulders.setup(self)
	add_child(boulders)
	crew = SiteCrew.new()
	crew.setup(self)
	add_child(crew)
	economy = ChantierEconomy.new()
	economy.setup(self)
	add_child(economy)
	_scenery = PassScenery.new()
	add_child(_scenery)
	build = SiteBuild.new()
	build.setup(self)
	add_child(build)
	_block_mesh = BoxMesh.new()
	_block_mesh.size = Vector3(1.0, 0.85, 0.9)
	_stone_mesh = BoxMesh.new()
	_stone_mesh.size = Vector3(0.38, 0.26, 0.32)
	_rock_material = StandardMaterial3D.new()
	_rock_material.albedo_color = Color("8a7d69")
	_rock_material.roughness = 0.95
	_stone_material = StandardMaterial3D.new()
	_stone_material.albedo_color = Color("b5a586")
	_stone_material.roughness = 0.9
	_layer = CanvasLayer.new()
	_layer.layer = 5
	add_child(_layer)
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_label.offset_left = -360.0
	_label.offset_right = 360.0
	_label.offset_top = 96.0
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_size_override("font_size", 17)
	_label.add_theme_color_override("font_color", Color("f3e6c8"))
	_label.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.05, 0.9))
	_label.add_theme_constant_override("outline_size", 6)
	_label.visible = false
	_layer.add_child(_label)

# --- Règles --------------------------------------------------------------------------

# Sommet n°n atteint (summit_count après la chute) : son col est-il encore fermé ?
func needs_work(summit_number: int) -> bool:
	return not veteran and summit_number > open_passes and PassPlan.playable(summit_number)

# Partie commencée avant le chantier (V16.28) : elle garde sa montée d'avant, sans chantier imposé
# ni fin au dernier col (la fin reste celle des Fatalités). Clé optionnelle "veteran".
var veteran := false

func _tier(slot: String) -> int:
	return int(game.tools.get(slot, 0)) if game != null and "tools" in game else 0

# Col en cours (chantier) ou prochain col (montée) ; au-delà des cols jouables, le sommet atteint.
func current_col() -> int:
	if active:
		return pass_index
	if open_passes < PassPlan.PLAYABLE:
		return open_passes + 1
	return int(game.summit_count) + 1 if game != null else open_passes + 1

func hits_needed() -> int:
	return PassPlan.block_hits(current_col(), has_pickaxe, _tier("mains"))

func carry_capacity() -> int:
	return PassPlan.carry_capacity(_tier("harnais"))

func blocks_left() -> int:
	var n := 0
	for b in blocks:
		if not bool(b.broken):
			n += 1
	return n

func is_complete() -> bool:
	return blocks_left() == 0 and boulders.left() == 0 and deposited >= PassPlan.depot_needed(pass_index) and not build.active()

# Muret des Fidèles plein : les pierres vont au soutènement / tronçon bâti (site_build.gd).
# Garde-fou : plus rien à casser, porter ni bâtir (pierre perdue en route) → le col s'ouvre quand même.
func _nothing_left() -> bool:
	return blocks_left() == 0 and boulders.left() == 0 and stones.is_empty() and carried == 0 and _lifting == null and crew.carrying() == 0

func depot_full() -> bool:
	return build.active() and deposited >= PassPlan.depot_needed(pass_index)

func drop_target() -> Vector3:
	return build.drop_position() if depot_full() else _depot.global_position

# --- Col éboulé visible pendant la montée ------------------------------------------------

# Appelé au début de chaque montée et au chargement : si le col du prochain sommet est
# fermé, l'éboulis se dresse juste au-delà du sommet, et le rocher y butera.
func on_climb_start() -> void:
	if active:
		return
	var ahead: float = road.paved_ahead(float(game.climb_position_m())) if road != null else 0.0
	if ahead > 1.0 and not paved_announced:
		paved_announced = true
		_banner("LA ROUTE QUE TU AS BÂTIE : %d m PAVÉS — le rocher y roule mieux" % int(ahead), 4.0)
	var next_summit: int = int(game.summit_count) + 1
	if needs_work(next_summit):
		if _preview_index != next_summit:
			_clear()
			var z: float = float(game.BOULDER_START_Z) - float(game.current_summit_m()) * float(game.WORLD_Z_PER_METER)
			_build_blocks(z, next_summit)
			_preview_index = next_summit
	elif _preview_index >= 0:
		_clear()
		_preview_index = -1

func _build_blocks(z0: float, col: int) -> void:
	col_z = z0
	# Le décor du col (pass_scenery.gd) pose les blocs en rangées, l'éboulis, le muret et le dépôt.
	_scenery.build(game.zone, z0, 4243 + int(game.summit_count) * 97, PassPlan.blocks(col), PassPlan.depot_offset(col))
	for i in range(_scenery.block_count()):
		blocks.append({"node": _scenery.block_node(i), "hp": PassPlan.block_hits(col, false, 0), "broken": false, "base": _scenery.block_position(i)})
	boulders.build(col, z0, LANE)
	_scenery.walk_back_extra = 5.5 if PassPlan.build_needed(col) > 0 else 0.0

# --- Chantier -----------------------------------------------------------------------------

func begin(summit_number: int) -> void:
	active = true
	done_timer = -1.0
	pass_index = summit_number
	carried = 0
	deposited = 0
	if _preview_index != summit_number or blocks.is_empty():
		_clear()
		var z: float = float(game.summit_z)
		_build_blocks(z, summit_number)
	_preview_index = summit_number
	for b in blocks:
		b.hp = hits_needed()
	walker = Vector3(-0.8, 0.0, col_z + 3.0)
	heading = 0.0
	_build_depot()
	game.ascent_phase = "chantier"
	game.phase_timer = 0.0
	game.camera_cut_pending = true
	_label.visible = true
	_worker = _get_worker()
	_lifting = null
	boulders_toppled = 0
	boulders.auto_hold = autopilot
	economy.auto_buy = autopilot
	_banner("LE COL EST ÉBOULÉ — casse les blocs (clic ou E), porte les pierres au chantier", 5.0)
	build.begin(summit_number, col_z)
	crew.begin(summit_number)
	_update_label()

func _get_worker() -> RefCounted:
	var body = game.sisyphus if game != null else null
	if body == null or not is_instance_valid(body) or not body.has_method("worker"):
		return null
	var w = body.worker()
	if not w.hit.is_connected(_on_hit):
		w.hit.connect(_on_hit)
	return w

func _build_depot() -> void:
	# Dépôt et muret : posés par pass_scenery.gd avec le col (poteaux pour les torches).
	_depot = _scenery.depot_node()
	_wall = null

func _process(delta: float) -> void:
	if game == null:
		return
	Forge.col_gate = 0 if veteran else current_col()
	Forge.gate_tools = game.tools
	if not active:
		if str(game.ascent_phase) == "climb" and not bool(game.game_paused):
			crew.tick_climb(delta)
		return
	if bool(game.game_paused):
		return
	_strike_cooldown = maxf(0.0, _strike_cooldown - delta)
	var move := _input_move() if not autopilot else _autopilot_move()
	moving = move.length() > 0.05
	# Le temps que le coup porte, il reste planté devant la pierre.
	if _worker != null and _worker.striking():
		moving = false
	if moving:
		var speed := WALK_SPEED * (RUN_FACTOR if Input.is_key_pressed(KEY_SHIFT) else 1.0)
		speed *= PassPlan.walk_multiplier(_tier("pieds")) * PassPlan.carry_speed(_tier("harnais"), carried)
		walker += Vector3(move.x, 0.0, move.y) * speed * delta
		heading = atan2(-move.x, -move.y)
		_walk_around_blocks()
	# Marche libre autour du chemin : talus compris, blocs et gros éboulis contournés.
	var ground: Vector3 = _scenery.clamp_walk(walker)
	walker.x = ground.x
	walker.z = ground.z
	walker.y = ground.y + 0.95
	if _worker != null:
		_worker.has_pickaxe = has_pickaxe
		_worker.stand(Vector3(walker.x, ground.y, walker.z), heading)
	if (autopilot or _holding) and _strike_cooldown <= 0.0 and carried == 0 and _lifting == null and _nearest_block(REACH) >= 0:
		strike()
	_pick_and_drop()
	_check_complete()
	_animate_blocks(delta)
	if _worker == null and is_instance_valid(_carry_node):
		_carry_node.visible = carried > 0
		_carry_node.global_position = walker + Vector3(0.0, 0.75, 0.0) + Vector3(-sin(heading), 0.0, -cos(heading)) * 0.35
	if done_timer >= 0.0:
		done_timer -= delta
		if done_timer < 0.0:
			_finish()
	_update_label()

func _walk_around_blocks() -> void:
	for b in blocks:
		if bool(b.broken):
			continue
		var away := Vector2(walker.x - b.base.x, walker.z - b.base.z)
		if away.length() < BLOCK_RADIUS and away.length() > 0.001:
			away = away.normalized() * BLOCK_RADIUS
			walker.x = b.base.x + away.x
			walker.z = b.base.z + away.y

func _input_move() -> Vector2:
	var fwd := 0.0
	var side := 0.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP): fwd += 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): fwd -= 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): side -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): side += 1.0
	if fwd == 0.0 and side == 0.0:
		return Vector2.ZERO
	var yaw: float = float(game.camera_orbit_yaw)
	var forward := Vector2(-sin(yaw), -cos(yaw))
	var right := Vector2(cos(yaw), -sin(yaw))
	return (forward * fwd + right * side).normalized()

# Joueur simulé (tests, bot) : pierre à porter → chantier ; sinon pierre au sol → la ramasser ;
# sinon bloc le plus proche → s'en approcher et frapper.
func _autopilot_move() -> Vector2:
	var target := Vector3.INF
	# Mains pleines, il ne peut plus frapper : il va poser dès qu'il n'y a plus de pierre à ramasser.
	if carried >= carry_capacity() or (carried > 0 and _free_stone() < 0):
		target = drop_target()
	else:
		var s := _free_stone()
		if s >= 0:
			target = (stones[s].node as Node3D).global_position
		else:
			var best := -1
			var best_d := INF
			for i in range(blocks.size()):
				if bool(blocks[i].broken):
					continue
				var d := walker.distance_to(blocks[i].base)
				if d < best_d:
					best_d = d
					best = i
			if best >= 0:
				target = blocks[best].base
				if best_d < REACH * 0.8:
					return Vector2.ZERO
			elif carried > 0:
				target = drop_target()
			else:
				# Plus de bloc ni de pierre : le gros rocher restant, levier tenu (site_boulder.gd).
				target = boulders.target(walker)
				if target != Vector3.INF and Vector2(target.x - walker.x, target.z - walker.z).length() < SiteBoulder.REACH * 0.8:
					return Vector2.ZERO
	if target == Vector3.INF:
		return Vector2.ZERO
	var d2 := Vector2(target.x - walker.x, target.z - walker.z)
	return d2.normalized() if d2.length() > 0.3 else Vector2.ZERO

func _free_stone() -> int:
	var best := -1
	var best_d := INF
	for i in range(stones.size()):
		var d := walker.distance_to((stones[i].node as Node3D).global_position)
		if d < best_d:
			best_d = d
			best = i
	return best

func _unhandled_input(event: InputEvent) -> void:
	if not active or game == null or bool(game.game_paused):
		return
	var ours := false
	if event is InputEventMouseButton:
		ours = event.button_index == MOUSE_BUTTON_LEFT
	elif event is InputEventKey:
		ours = not event.echo and (event.physical_keycode == KEY_E or event.keycode == KEY_E)
	if ours and event.pressed:
		_holding = true
		strike()
		get_viewport().set_input_as_handled()

# Relâché n'importe où, même sur l'interface, il cesse de frapper.
func _input(event: InputEvent) -> void:
	if _holding and (event is InputEventMouseButton or event is InputEventKey) and not event.pressed:
		_holding = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_physical_key_pressed(KEY_E)

func _nearest_block(radius: float) -> int:
	var best := -1
	var best_d := radius
	for i in range(blocks.size()):
		if bool(blocks[i].broken):
			continue
		var b: Vector3 = blocks[i].base
		var d := Vector2(b.x - walker.x, b.z - walker.z).length()
		if d < best_d:
			best_d = d
			best = i
	return best

func strike() -> bool:
	if not active or _strike_cooldown > 0.0:
		return false
	_strike_cooldown = STRIKE_COOLDOWN
	var i := _nearest_block(REACH)
	if i < 0:
		return false
	var target_point: Vector3 = blocks[i].base
	heading = atan2(-(target_point.x - walker.x), -(target_point.z - walker.z))
	if _worker != null:
		# Le coup part avec le geste ; le bloc encaisse à l'instant du contact (_on_hit).
		var toward := Vector3(walker.x - target_point.x, 0.0, walker.z - target_point.z).normalized()
		var point := target_point + toward * 0.3 + Vector3(0.0, 0.3, 0.0)
		return _worker.act("pick" if has_pickaxe else "fists", point)
	var kind := StrikeEffects.PICKAXE if has_pickaxe else StrikeEffects.HANDS
	_damage_block(i, kind, StrikeEffects.contact_point(blocks[i].node, walker + Vector3(0.0, 0.2, 0.0)))
	return true

func _on_hit(kind: String, point: Vector3) -> void:
	if not active:
		return
	match kind:
		"fists", "pick":
			var best := -1
			var best_d := REACH + 0.6
			for j in range(blocks.size()):
				if bool(blocks[j].broken):
					continue
				var d := (blocks[j].base as Vector3).distance_to(point)
				if d < best_d:
					best_d = d
					best = j
			if best >= 0:
				_damage_block(best, kind, point)
		"lift":
			if _lifting != null:
				carried += 1
				_laid.append(_lifting)
				_lifting = null
		"drop":
			if carried > 0:
				# Le muret ne prend que sa part ; le reste reste porté, pour bâtir.
				var room := carried
				if build.active():
					room = mini(carried, maxi(0, PassPlan.depot_needed(pass_index) - deposited))
				for k in range(room):
					_deposit_one(false)
				carried -= room
				strike_effects.settle(point)

# Le poing ou le fer touche la pierre : le bloc s'use, puis cède (effets de strike_effects.gd).
func _damage_block(i: int, kind: String, point: Vector3) -> void:
	var b: Dictionary = blocks[i]
	if bool(b.broken):
		return
	strikes += 1
	b.hp = int(b.hp) - 1
	b["shake"] = 0.18
	var target: Vector3 = b.base
	if int(b.hp) > 0:
		var normal := (Vector3(walker.x, target.y, walker.z) - target).normalized()
		strike_effects.hit(point, normal, kind, 1.0 - float(b.hp) / float(hits_needed()), b.node)
		return
	strike_effects.shatter(b.node, kind)
	b.broken = true
	_scenery.break_block(i)   # éclats au sol, passage libéré
	(b.node as Node3D).queue_free()
	for k in range(STONES_PER_BLOCK):
		_spawn_stone(target + Vector3(0.45 * (float(k) - 0.5), 0.0, 0.35))
	game.guardian_impact_timer = maxf(float(game.guardian_impact_timer), 0.25)

# Pierre brute du col (pass_scenery.gd), d'environ `size` mètres.
func _rock_node(size: float, _variant: int) -> MeshInstance3D:
	# Pierres à porter et à bâtir : moellons taillés du décor du col.
	if size <= 0.6 or game == null or game.zone == null or not game.zone.has_method("_scanned_rock_mesh"):
		return _scenery.stone_node(minf(size, 0.6))
	# Gros rochers (levier) : roche scannée d'un seul bloc (l'autre scan fait tas de cailloux).
	var node := MeshInstance3D.new()
	var model := "namaqualand_boulder_04"
	node.mesh = game.zone._scanned_rock_mesh(model)
	node.material_override = game.zone._scanned_rock_material(model)
	var longest := maxf(0.001, node.mesh.get_aabb().get_longest_axis_size())
	node.scale = Vector3.ONE * (size / longest)
	return node

func _spawn_stone(at: Vector3) -> void:
	var node := _rock_node(0.4, stones.size())
	add_child(node)
	# Toujours là où l'on peut marcher (hors des gros éboulis du col).
	var spot: Vector3 = _scenery.clamp_walk(at)
	node.global_position = Vector3(spot.x, spot.y + 0.15, spot.z)
	node.rotation.y = randf() * TAU
	stones.append({"node": node})

func _pick_and_drop() -> void:
	if carried < carry_capacity() and _lifting == null:
		for i in range(stones.size() - 1, -1, -1):
			var node: Node3D = stones[i].node
			var p := node.global_position
			if Vector2(p.x - walker.x, p.z - walker.z).length() <= PICK_RADIUS:
				if _worker != null:
					# Sisyphe se penche et la prend (en marchant aussi) ; portée dès le contact.
					if _worker.act("lift", p, node):
						stones.remove_at(i)
						_lifting = node
				else:
					node.queue_free()
					stones.remove_at(i)
					carried += 1
					_ensure_carry_node()
				break
	if carried > 0 and (_worker == null or not _worker.busy()) and build.near(walker) and build.active():
		var laid := int(build.lay(carried))
		carried -= laid
		if laid > 0:
			strike_effects.settle(walker + Vector3(0.0, 0.3, 0.0))
	if carried > 0 and is_instance_valid(_depot) and not depot_full() and (_worker == null or not _worker.busy()):
		var dp := _depot.global_position
		if Vector2(dp.x - walker.x, dp.z - walker.z).length() <= DEPOT_RADIUS:
			if _worker != null:
				_worker.act("drop", _wall_slot(deposited))
			else:
				var room := carried
				if build.active():
					room = mini(carried, maxi(0, PassPlan.depot_needed(pass_index) - deposited))
				for k in range(room):
					_deposit_one(true)
				carried -= room
				strike_effects.settle(dp + Vector3(0.0, 0.3, 0.0))

func _deposit_one(build_mesh: bool) -> void:
	if build_mesh:
		_lay_stone(deposited)
	deposited += 1
	economy.on_deposit(1)
	if not has_pickaxe and deposited >= PICKAXE_AT:
		has_pickaxe = true
		for b in blocks:
			if not bool(b.broken):
				b.hp = mini(int(b.hp), hits_needed())
		_banner("LES FIDÈLES TE REMETTENT UNE PIOCHE — un coup suffit", 4.0)
	_check_complete()

# Le col s'ouvre dès que tout est fait, quel que soit le dernier geste (muret, mur bâti, rocher).
func _check_complete() -> void:
	if active and (is_complete() or _nothing_left()) and done_timer < 0.0:
		done_timer = 2.5
		_banner("LE COL EST OUVERT — la prochaine montée ira plus haut", 3.0)

# Place de la n-ième pierre du muret de soutènement (monde), par assises.
func _wall_slot(n: int) -> Vector3:
	return _scenery.wall_slot(n)

func _lay_stone(n: int) -> void:
	_laid.append(_scenery.lay_stone(n))

func _ensure_carry_node() -> void:
	if is_instance_valid(_carry_node):
		return
	_carry_node = _rock_node(0.4, 1)
	add_child(_carry_node)

func _animate_blocks(delta: float) -> void:
	for b in blocks:
		if bool(b.broken) or not b.has("shake"):
			continue
		var t := float(b.shake)
		if t <= 0.0:
			continue
		t = maxf(0.0, t - delta)
		b.shake = t
		var node := b.node as Node3D
		if is_instance_valid(node):
			node.global_position = (b.base as Vector3) + Vector3(sin(t * 90.0) * 0.06, 0.0, 0.0)

func _finish() -> void:
	active = false
	_holding = false
	if _worker != null:
		_worker.stop()
	open_passes = maxi(open_passes, pass_index)
	road.add_col(pass_index, deposited + int(build.laid))
	paved_announced = false
	if pass_index >= PassPlan.LAST_COL:
		_last_col_opened()
	_label.visible = false
	_clear()
	_preview_index = -1
	if game.has_method("_begin_descent"):
		game._begin_descent()
	if game.has_method("_save_game"):
		game._save_game()

# Le dernier col est ouvert : le chemin est bâti jusqu'en haut, les dieux se lassent.
# Même fin que les Fatalités brisées (main._break_fate) ; la suite « le rocher est à lui » ne change pas.
func _last_col_opened() -> void:
	if bool(game.gods_bored):
		return
	game.gods_bored = true
	game.chronicle_entries.append("%.0f m — Le dernier col est ouvert. Les dieux se sont lassés. Le rocher n’appartient plus qu’à Sisyphe." % float(game.distance_m))
	_banner("LE CHEMIN EST BÂTI JUSQU’AU SOMMET — l’Olympe se lasse. Personne ne fera plus choir le rocher. Monte.", 8.0)

func _clear() -> void:
	for b in blocks:
		if is_instance_valid(b.node):
			(b.node as Node3D).queue_free()
	blocks.clear()
	for s in stones:
		if is_instance_valid(s.node):
			(s.node as Node3D).queue_free()
	stones.clear()
	if is_instance_valid(_depot):
		_depot.queue_free()
	if is_instance_valid(_carry_node):
		_carry_node.queue_free()
	for node in _laid:
		if is_instance_valid(node):
			node.queue_free()
	_laid.clear()
	boulders.clear()
	crew.clear()
	build.clear()
	if is_instance_valid(_lifting):
		_lifting.queue_free()
	_lifting = null
	carried = 0
	if is_instance_valid(_scenery):
		_scenery.clear()

func _update_label() -> void:
	if not active:
		return
	var hits := hits_needed()
	var tool := ("Pioche" if has_pickaxe else "Mains nues") + (" : 1 coup" if hits == 1 else " : %d coups" % hits)
	var cap := carry_capacity()
	var carry := ""
	if carried > 0:
		carry = " · tu portes %d/%d pierre%s" % [carried, cap, "s" if cap > 1 else ""]
	var total := PassPlan.blocks(pass_index)
	var need := PassPlan.depot_needed(pass_index)
	_label.text = "COL N°%d — Blocs : %d/%d%s · Pierres au chantier : %d/%d · %s%s%s" % [pass_index, total - blocks_left(), total, boulders.status_text() + build.status_text(), mini(deposited, need), need, tool, carry, crew.status_text() + economy.status_text()]

func _banner(text: String, seconds: float) -> void:
	if game.has_method("_show_banner"):
		game._show_banner(text, seconds)

# --- Sauvegarde ---------------------------------------------------------------------------

func to_save() -> Dictionary:
	return {"open": open_passes, "pickaxe": has_pickaxe, "paved": road.to_save() if road != null else [], "veteran": veteran}

func load_from(parsed: Dictionary) -> void:
	# Clé "chantier" (main) ; "pass_state" = parties du prototype.
	var data = parsed.get("chantier", parsed.get("pass_state", null))
	if road != null:
		road.load_from(data.get("paved", []) if typeof(data) == TYPE_DICTIONARY else [])
	if typeof(data) == TYPE_DICTIONARY:
		# Un chantier quitté en cours est compté comme ouvert (prototype).
		var open_v = data.get("open", 0)
		var opened := int(open_v) if typeof(open_v) in [TYPE_INT, TYPE_FLOAT] else 0
		open_passes = maxi(maxi(0, opened), _summits_of(parsed))
		var pick_v = data.get("pickaxe", false)
		has_pickaxe = (typeof(pick_v) == TYPE_BOOL and pick_v) or open_passes > 0
		# Vétéran : marqué comme tel, ou des cols comptés ouverts sans qu'aucun n'ait été pavé
		# (partie d'avant le chantier, réenregistrée en V16.28-V16.31).
		var paved_v = data.get("paved", [])
		var vet_v = data.get("veteran", null)
		if typeof(vet_v) == TYPE_BOOL:
			veteran = vet_v
		else:
			veteran = open_passes > 0 and (typeof(paved_v) != TYPE_ARRAY or (paved_v as Array).is_empty())
	else:
		# Ancienne partie : tous les cols déjà franchis sont ouverts.
		open_passes = _summits_of(parsed)
		has_pickaxe = open_passes > 0
		veteran = open_passes > 0

# Sommets de la partie chargée : la valeur déjà restaurée par save_io (anciennes saves
# sans summit_count comprises), sinon celle du fichier.
func _summits_of(parsed: Dictionary) -> int:
	var v = parsed.get("summit_count", 0)
	var from_file := maxi(0, int(v)) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else 0
	if game != null:
		return maxi(from_file, int(game.summit_count))
	return from_file

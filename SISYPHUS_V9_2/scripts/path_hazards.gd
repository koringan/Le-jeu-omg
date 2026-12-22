extends Node

const Progression = preload("res://scripts/progression.gd")
const Forge = preload("res://scripts/forge.gd")

# V15.33 — Diriger le rocher. Pendant la montée, Q/D (ou ←/→) déplacent le rocher
# entre le bord de la vallée et la paroi. Des éboulis tombent sur le chemin devant
# lui : les heurter brise la série et casse l'élan ; une poussée héroïque les
# pulvérise. Des offrandes posées sur les côtés rendent souffle et Foi.
# Les objets apparaissent à ~2,6 s devant le rocher quelle que soit sa vitesse :
# le temps de réaction reste le même du premier mètre au dernier sommet.

const RuinsKit = preload("res://scripts/ruins_kit.gd")
const MountainZone = preload("res://scripts/mountain_zone.gd")
const SlopeDevers = preload("res://scripts/slope_devers.gd")

# Bande du rocher dérivée du sentier visible (MountainZone.PATH_EDGE) : le rocher
# (rayon visuel 1,28) reste entièrement sur la terre, même si le sentier s'élargit.
const BOULDER_VISUAL_RADIUS := 1.28
const LANE_MAX := MountainZone.PATH_EDGE - BOULDER_VISUAL_RADIUS - 0.05
const LANE_MIN := -LANE_MAX
const STEER_SPEED := 3.4
const FIRST_AT_M := 40.0
const LEAD_SECONDS := 2.6
const LEAD_MIN := 9.0
const SPAWN_MIN := 3.2
const SPAWN_MAX := 6.0
const MAX_ITEMS := 5
const HIT_RADIUS := 1.25
const DODGE_RADIUS := 2.4
const PICK_RADIUS := 1.05
const OFFERING_SHARE := 0.3
const DESPAWN_BEHIND := 4.0
# V15.xx — Les dons de l'aval : sur un tronçon qui penche, les offrandes tombent
# plutôt du côté aval (où le rocher glisse) et les éboulis du côté amont (ils
# poussent vers l'aval). 0,5 = côté au hasard (effet coupé).
const SIDE_BIAS := 0.7

var game: Node
var enabled := true
var rng := RandomNumberGenerator.new()
var spawn_timer := 2.5
var items: Array[Dictionary] = []
var steer_axis := 0.0
var last_z := 0.0
var hits_this_climb := 0
var spawned_this_climb := 0
# Offrandes posées (non sauvegardé) : taux de prise du joueur simulé.
var offerings_spawned := 0
# Compteurs gardés dans la sauvegarde (clé « path »), lus par les exploits.
var dodges := 0
var offerings := 0
var smashed := 0
var clean_summits := 0
# Le Dévers : dérive du moment (m/s, signée), dérapages, aide affichée une fois.
var devers_drift := 0.0
var slip_cooldown := 0.0
var slips_this_climb := 0
var slips_total := 0
# Dérapage en cours : le rocher glisse en arrière pendant SLIP_SLIDE_TIME (visible
# même Z tenu), puis la Foi du bord est perdue pendant SLIP_EDGE_LOCK.
var slip_slide_left := 0.0
var slip_slide_speed := 0.0
var edge_lock := 0.0
var devers_hint_shown := false
# Côté retenu du dévers et temps depuis la dernière bascule (12 s mini, montée douce).
var devers_side := 0.0
var devers_side_since := 999.0
# Joueur simulé : corrige-t-il le dévers ? (comparaison avec/sans correction)
var autopilot_corrects_devers := true
# Joueur simulé passif : ne touche jamais Q/D (mesure du pire cas).
var autopilot_passive := false

var _rock_material: Material
var _offering_mesh: Mesh
var _offering_material: StandardMaterial3D
const Amphora = preload("res://scripts/amphora.gd")
const DeversMarks = preload("res://scripts/devers_marks.gd")
# V15.90 : rigoles du Dévers peintes sur le chemin (scripts/devers_marks.gd).
var devers_marks = DeversMarks.new()

func setup(main_node: Node) -> void:
	game = main_node
	rng.seed = 2713

# --- Direction -----------------------------------------------------------------

func _input_axis() -> float:
	var axis := 0.0
	# Touches physiques (V15.63) : Q en AZERTY = A en QWERTY, même place sur le clavier.
	if Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		axis -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		axis += 1.0
	return axis

# Appelé depuis _physics_process de main.gd pendant la montée.
func physics_step(delta: float, can_steer: bool) -> void:
	if game == null or not is_instance_valid(game.boulder):
		return
	var boulder: RigidBody3D = game.boulder
	var axis := _autopilot_axis() if bool(game.cadence_autoplay) else _input_axis()
	steer_axis = move_toward(steer_axis, axis if can_steer else 0.0, delta * 8.0)
	var pos := boulder.global_position
	var x := clampf(pos.x + steer_axis * STEER_SPEED * delta, LANE_MIN, LANE_MAX)
	var position_m: float = float(game.climb_position_m())
	# V15.37 : dans le sillon, sous le record, un recentrage doux guide le rocher.
	var furrow_hold := 0.0
	if bool(game.memory_active) and game.furrow != null:
		var fx: float = game.furrow.x_at(position_m)
		furrow_hold = game.furrow.proximity(pos.x - fx) * game.furrow.depth_at(position_m)
		if absf(steer_axis) < 0.1 and furrow_hold > 0.0:
			x = move_toward(x, fx, 0.9 * furrow_hold * delta)
	x = _apply_devers(delta, can_steer, x, position_m, furrow_hold)
	var zone = game.get("zone")
	if zone != null and is_instance_valid(zone):
		devers_marks.update(zone.get("terrain_material") as ShaderMaterial, position_m, int(game.summit_count), float(game.current_summit_m()))
	if not is_equal_approx(x, pos.x):
		boulder.global_position = Vector3(x, pos.y, pos.z)
	boulder.linear_velocity.x = 0.0
	_check_items(boulder.global_position)
	last_z = boulder.global_position.z

# --- Le Dévers ------------------------------------------------------------------

# Fait dériver le rocher vers l'aval du tronçon ; au bord, il dérape et recule.
func _apply_devers(delta: float, can_steer: bool, x: float, position_m: float, furrow_hold: float) -> float:
	slip_cooldown = maxf(0.0, slip_cooldown - delta)
	devers_drift = 0.0
	edge_lock = maxf(0.0, edge_lock - delta)
	if slip_slide_left > 0.0:
		_slide_back(delta)
	devers_side_since += delta
	if not can_steer or game.get("encounter") != null:
		return x
	var raw := SlopeDevers.drift(position_m, float(game.physical_speed), int(game.summit_count), furrow_hold, float(game.current_summit_m()))
	var wanted := signf(raw)
	if wanted != 0.0 and wanted != devers_side and (devers_side == 0.0 or devers_side_since >= SlopeDevers.MIN_SWITCH_SECONDS):
		devers_side = wanted
		devers_side_since = 0.0
	var settle := smoothstep(0.0, 1.0, clampf(devers_side_since / SlopeDevers.SWITCH_RAMP_SECONDS, 0.0, 1.0))
	devers_drift = devers_side * absf(raw) * settle
	# L'héroïque tient la ligne : ni dérive ni dérapage pendant la poussée héroïque.
	if heroic_holds_line():
		devers_drift = 0.0
	if is_zero_approx(devers_drift):
		return x
	if not devers_hint_shown and game.has_method("_show_banner"):
		devers_hint_shown = true
		game._show_banner("LE CHEMIN PENCHE — Q/D TIENNENT LE ROCHER SUR SA LIGNE", 3.0)
	var drifted := x + devers_drift * delta
	var bound := LANE_MAX if devers_drift > 0.0 else LANE_MIN
	var pressed := (devers_drift > 0.0 and drifted >= LANE_MAX) or (devers_drift < 0.0 and drifted <= LANE_MIN)
	x = clampf(drifted, LANE_MIN, LANE_MAX)
	# Le joueur qui tire déjà vers l'intérieur ne dérape pas.
	var countering := signf(steer_axis) == -signf(devers_drift) and absf(steer_axis) > 0.3
	if pressed and not countering and slip_cooldown <= 0.0:
		_slip(SlopeDevers.slip_meters(devers_drift))
		x = bound - signf(devers_drift) * SlopeDevers.SLIP_RECENTER
	return x

func _slip(meters: float) -> void:
	slip_cooldown = SlopeDevers.SLIP_COOLDOWN
	slips_this_climb += 1
	slips_total += 1
	var boulder: RigidBody3D = game.boulder
	# Le recul se joue en glissade (et non en impulsion, que Z tenu annulait) :
	# le rocher redescend de « meters » en SLIP_SLIDE_TIME, quoi que fasse le joueur.
	slip_slide_left = SlopeDevers.SLIP_SLIDE_TIME
	slip_slide_speed = minf(meters, SlopeDevers.SLIP_MAX_M) * float(game.WORLD_Z_PER_METER) / SlopeDevers.SLIP_SLIDE_TIME
	edge_lock = SlopeDevers.SLIP_EDGE_LOCK
	game.push_momentum = float(game.push_momentum) * SlopeDevers.SLIP_MOMENTUM
	if game.has_method("_show_banner"):
		game._show_banner("LE ROCHER DÉRAPE AU BORD", 1.2)

# Glissade du dérapage : le rocher recule le long de la pente, posé sur le sol.
func _slide_back(delta: float) -> void:
	slip_slide_left = maxf(0.0, slip_slide_left - delta)
	var boulder: RigidBody3D = game.boulder
	if float(game.climb_position_m()) <= 0.5:
		slip_slide_left = 0.0
		return
	# Vitesse imposée vers l'aval chaque pas : la poussée tenue ne la compense pas.
	var uphill := Vector3(0.0, float(game.CLIMB_SLOPE), -1.0).normalized()
	boulder.linear_velocity = -uphill * slip_slide_speed

func heroic_holds_line() -> bool:
	# Outils actifs : « Prendre appui » (Pieds) tient aussi la ligne.
	var gestures = game.get("gestures")
	if gestures != null and is_instance_valid(gestures) and gestures.anchored():
		return true
	return float(game.get("heroic_burst_timer")) > 0.0

# Pour l'affichage (fil graphismes) : dérive signée du moment, en m/s.
func devers_now() -> float:
	return devers_drift

# --- Apparition et passage -----------------------------------------------------

func process_step(delta: float, climbing: bool) -> void:
	if game == null or not is_instance_valid(game.boulder):
		return
	if not climbing or not enabled:
		return
	var position_m: float = float(game.climb_position_m())
	var speed_world: float = float(game.physical_speed) * float(game.WORLD_Z_PER_METER)
	if position_m < FIRST_AT_M or speed_world < 0.02:
		return
	spawn_timer -= delta
	if spawn_timer > 0.0 or items.size() >= MAX_ITEMS:
		return
	spawn_timer = rng.randf_range(SPAWN_MIN, SPAWN_MAX) * (1.0 - 0.45 * edge_factor()) * Progression.hazard_interval_multiplier(game.upgrade_levels)
	var ahead := maxf(LEAD_MIN, speed_world * LEAD_SECONDS)
	var z: float = game.boulder.global_position.z - ahead
	# Pas d'objet au-delà du sommet ni sur une porte de gardien.
	var target_m: float = position_m + ahead / float(game.WORLD_Z_PER_METER)
	if target_m >= float(game.current_summit_m()) - 2.0:
		return
	var rock_x: float = game.boulder.global_position.x
	var share: float = OFFERING_SHARE * (game.rites.offering_share_multiplier() if is_instance_valid(game.rites) else 1.0)
	# Dévers du tronçon où tombera l'objet (0 sur un replat ou avant le 1er sommet).
	var downhill := signf(SlopeDevers.drift_at(target_m, float(game.current_summit_m())) * SlopeDevers.ramp(int(game.summit_count)))
	if rng.randf() < minf(0.6, share):
		# L'offrande est posée loin du rocher : il faut aller la chercher.
		var side := LANE_MAX if rock_x < 0.15 else LANE_MIN
		if downhill != 0.0:
			# Dons de l'aval : plutôt du côté où le rocher glisse, sans toucher le bord
			# (prise possible sans dérapage).
			side = (LANE_MAX if downhill > 0.0 else LANE_MIN) * biased_side(rng.randf())
			_spawn("offering", lerpf(side, 0.0, rng.randf_range(0.15, 0.45)), z)
		else:
			_spawn("offering", lerpf(side, 0.15, rng.randf_range(0.0, 0.35)), z)
		offerings_spawned += 1
	else:
		# L'éboulis tombe sur la trajectoire du rocher : il faut l'éviter.
		var offset := rng.randf_range(-0.7, 0.7)
		if downhill != 0.0:
			# Plutôt du côté amont : l'esquive pousse vers l'aval.
			offset = -downhill * absf(offset) * biased_side(rng.randf())
		var x := clampf(rock_x + offset, LANE_MIN + 0.3, LANE_MAX - 0.3)
		_spawn("rubble", x, z)
		# Plus haut dans la partie, deux éboulis ne laissent qu'un passage.
		if int(game.summit_count) >= 3 and rng.randf() < 0.35:
			var other := x + (2.3 if x < 0.15 else -2.3)
			_spawn("rubble", clampf(other, LANE_MIN, LANE_MAX), z - 0.4)

# +1 (côté favorisé) avec la probabilité SIDE_BIAS, sinon -1 (l'autre côté).
static func biased_side(roll: float, bias: float = SIDE_BIAS) -> float:
	return 1.0 if roll < bias else -1.0

func _spawn(kind: String, x: float, z: float) -> void:
	var node := Node3D.new()
	game.add_child(node)
	var y: float = game._surface_y(z)
	node.global_position = Vector3(x, y, z)
	if kind == "rubble":
		_build_rubble(node)
	else:
		_build_offering(node)
	items.append({"kind": kind, "node": node, "x": x, "z": z, "done": false})
	if kind == "rubble":
		spawned_this_climb += 1

func _check_items(pos: Vector3) -> void:
	var keep: Array[Dictionary] = []
	for item in items:
		var node: Node3D = item.node
		if not is_instance_valid(node):
			continue
		var z := float(item.z)
		# Le rocher monte vers les z négatifs : l'objet est franchi quand z passe entre last_z et pos.z.
		if not bool(item.done) and z <= last_z + 0.2 and z >= pos.z - 0.2:
			var dx := absf(float(item.x) - pos.x)
			if str(item.kind) == "rubble":
				if dx < HIT_RADIUS:
					_hit(node)
				elif dx < DODGE_RADIUS:
					dodges += 1
					game.push_momentum = minf(100.0, float(game.push_momentum) + 4.0)
				item.done = true
			elif dx < PICK_RADIUS:
				_pick(node)
				item.done = true
		if z > pos.z + DESPAWN_BEHIND:
			node.queue_free()
			continue
		if str(item.kind) == "offering" and node.visible:
			node.rotation.y += 0.03
		keep.append(item)
	items = keep

func _hit(node: Node3D) -> void:
	node.visible = false
	# Gantelets de bronze (Forge, V15.43) : un coup parfait juste avant l'impact brise l'éboulis.
	var gauntlet := Forge.smash_window(game.tools, game.tool_variants)
	var gauntlet_smash: bool = gauntlet > 0.0 and str(game.cadence.last_grade) == "perfect" and float(game.cadence.since) <= gauntlet
	if float(game.heroic_burst_timer) > 0.0 or gauntlet_smash:
		smashed += 1
		game.push_momentum = minf(100.0, float(game.push_momentum) + 8.0)
		_banner("LE ROCHER PULVÉRISE L'ÉBOULIS")
		game.guardian_impact_timer = maxf(float(game.guardian_impact_timer), 0.35)
		return
	hits_this_climb += 1
	if game.has_signal("hazard_hit"):
		game.hazard_hit.emit()
	game.cadence.streak = 0
	game.push_momentum = float(game.push_momentum) * 0.35
	var boulder: RigidBody3D = game.boulder
	boulder.linear_velocity *= 0.25
	var uphill := Vector3(0.0, float(game.CLIMB_SLOPE), -1.0).normalized()
	boulder.apply_central_impulse(-uphill * 1.6)
	game.guardian_impact_timer = maxf(float(game.guardian_impact_timer), 0.55)
	if is_instance_valid(game.push_feedback):
		game.push_feedback.on_boulder_slip()
	_banner("ÉBOULIS — la série est brisée")

# V15.36 : chaque offrande porte le don d'un dieu (rites : force, Foi, souffle ou éclats),
# et rend un peu de souffle.
func _pick(node: Node3D) -> void:
	node.visible = false
	offerings += 1
	var stamina_gain: float = game._max_stamina() * 0.2
	game.stamina = minf(game._max_stamina(), float(game.stamina) + stamina_gain)
	game.exhausted = false
	var god := ""
	if is_instance_valid(game.rites) and game.rites.has_method("grant_offering"):
		god = game.rites.grant_offering()
	else:
		var faith: float = game._faith_per_meter(game.push_momentum, true) * maxf(40.0, float(game.distance_m) * 0.02)
		game.effort += faith
		_banner("OFFRANDE — souffle repris, +%s Foi" % _amount(faith))
	if game.has_signal("offering_taken"):
		game.offering_taken.emit(god)

# --- Bord du ravin (V15.36) ----------------------------------------------------
# Côté vallée (x < 0), au-delà de EDGE_START : plus de Foi par mètre, plus d'éboulis.
# Fonction de la seule position latérale (le Sillon s'y branchera).
const EDGE_START := -0.8
const EDGE_FAITH_BONUS := 0.5

func edge_factor(x: float = NAN) -> float:
	if is_nan(x):
		if game == null or not is_instance_valid(game.boulder):
			return 0.0
		x = game.boulder.global_position.x
	return clampf((EDGE_START - x) / (EDGE_START - LANE_MIN), 0.0, 1.0)

func edge_faith_multiplier() -> float:
	# Après un dérapage, le bord du ravin ne rapporte plus rien quelques secondes.
	if edge_lock > 0.0 and not heroic_holds_line():
		return 1.0
	return 1.0 + EDGE_FAITH_BONUS * edge_factor()

# --- Cycle ---------------------------------------------------------------------

# Au sommet : les objets restants disparaissent, la montée sans heurt est comptée.
func on_summit() -> void:
	if hits_this_climb == 0 and spawned_this_climb >= 3:
		clean_summits += 1
	clear()

func on_climb_start() -> void:
	hits_this_climb = 0
	slips_this_climb = 0
	slip_slide_left = 0.0
	devers_side = 0.0
	devers_side_since = 999.0
	edge_lock = 0.0
	spawned_this_climb = 0
	spawn_timer = 3.0
	steer_axis = 0.0
	if is_instance_valid(game.boulder):
		last_z = game.boulder.global_position.z

func clear() -> void:
	for item in items:
		if is_instance_valid(item.node):
			item.node.queue_free()
	items.clear()

# Joueur simulé (tests, bot) : évite l'éboulis le plus proche, va chercher l'offrande.
func _autopilot_axis() -> float:
	if autopilot_passive:
		return 0.0
	var pos: Vector3 = game.boulder.global_position
	var best := {}
	var best_dist := 1e9
	for item in items:
		if bool(item.done) or float(item.z) > pos.z:
			continue
		var dist := pos.z - float(item.z)
		if dist < best_dist:
			best_dist = dist
			best = item
	# Le joueur simulé tient le rocher contre le dévers (petites corrections).
	if autopilot_corrects_devers and not is_zero_approx(devers_drift):
		var line_x := 0.0
		if bool(game.memory_active) and game.furrow != null:
			line_x = game.furrow.x_at(float(game.climb_position_m()))
		if best.is_empty() or str(best.kind) != "offering":
			var off := pos.x - line_x
			if absf(off) > 0.6 and signf(off) == signf(devers_drift):
				return -signf(off)
	if best.is_empty():
		# Sous le record, le joueur simulé suit son sillon.
		if bool(game.memory_active) and game.furrow != null:
			var fdx: float = game.furrow.x_at(float(game.climb_position_m())) - pos.x
			return signf(fdx) if absf(fdx) > 0.4 else 0.0
		return 0.0
	var dx := float(best.x) - pos.x
	if str(best.kind) == "offering":
		return signf(dx) if absf(dx) > 0.3 else 0.0
	if absf(dx) >= HIT_RADIUS + 0.2:
		return 0.0
	var away := -signf(dx) if absf(dx) > 0.05 else 1.0
	if pos.x + away * 1.5 > LANE_MAX or pos.x + away * 1.5 < LANE_MIN:
		away = -away
	return away

# --- Sauvegarde ----------------------------------------------------------------

func to_save() -> Dictionary:
	return {"dodges": dodges, "offerings": offerings, "smashed": smashed, "clean_summits": clean_summits}

func load_from(data) -> void:
	if typeof(data) != TYPE_DICTIONARY:
		return
	dodges = maxi(0, int(data.get("dodges", 0)))
	offerings = maxi(0, int(data.get("offerings", 0)))
	smashed = maxi(0, int(data.get("smashed", 0)))
	clean_summits = maxi(0, int(data.get("clean_summits", 0)))

# --- Visuels (aucune primitive nue : roches scannées, amphore tournée) -------------

func _build_rubble(node: Node3D) -> void:
	# V16.00 : blocs ronds seulement ; le scan de paroi (rock_face_01), coque mince,
	# se lisait posé sur le chemin comme un papier froissé.
	var models := ["namaqualand_boulder_02", "namaqualand_boulder_04"]
	var zone = game.zone
	for i in range(3):
		var model: String = models[rng.randi_range(0, models.size() - 1)]
		var rock := MeshInstance3D.new()
		if is_instance_valid(zone) and zone.has_method("_scanned_rock_mesh"):
			rock.mesh = zone._scanned_rock_mesh(model)
			# V15.34 (DA) : liseré chaud, pour que l'éboulis se lise sur la terre.
			rock.material_override = zone.hazard_rock_material(model) if zone.has_method("hazard_rock_material") else zone._scanned_rock_material(model)
		else:
			rock.mesh = RuinsKit.block(Vector3(0.8, 0.6, 0.7), 0.9, i)
		var s := rng.randf_range(0.45, 0.7)
		rock.scale = Vector3(s, s * 0.8, s)
		rock.position = Vector3(rng.randf_range(-0.55, 0.55), -0.05, rng.randf_range(-0.4, 0.4))
		rock.rotation.y = rng.randf_range(0.0, TAU)
		node.add_child(rock)
	if is_instance_valid(zone) and zone.has_method("add_contact_shadow"):
		zone.add_contact_shadow(node, 1.45)

func _build_offering(node: Node3D) -> void:
	# V15.84 : amphore attique à figures noires (scripts/amphora.gd) au lieu de la
	# terre cuite orange unie et lumineuse (« plastique orange » vu sur le PC).
	if _offering_mesh == null:
		_offering_mesh = Amphora.mesh()
		_offering_material = Amphora.bronze_material()
	var amphora := MeshInstance3D.new()
	amphora.name = "Amphora"
	amphora.mesh = _offering_mesh
	amphora.scale = Vector3.ONE * 1.1
	amphora.rotation.y = rng.randf_range(0.0, TAU)
	node.add_child(amphora)
	# Coupe de bronze posée au pied.
	var laurel := MeshInstance3D.new()
	laurel.mesh = RuinsKit.bowl(0.42, 0.3, 0.14)
	laurel.material_override = _offering_material
	laurel.position = Vector3(0.0, 0.05, 0.0)
	node.add_child(laurel)
	var zone = game.zone
	if is_instance_valid(zone) and zone.has_method("add_contact_shadow"):
		zone.add_contact_shadow(node, 0.62, 0.55)

func _banner(text: String) -> void:
	if is_instance_valid(game.hud_reveal) and game.hud_reveal.has_method("show_banner"):
		game.hud_reveal.show_banner(text)

static func _amount(value: float) -> String:
	if value >= 1000000.0:
		return "%.1f M" % (value / 1000000.0)
	if value >= 10000.0:
		return "%.0f k" % (value / 1000.0)
	return "%.0f" % value

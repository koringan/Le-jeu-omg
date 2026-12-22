extends Node

# V15.40 — Le Cri de Révolte.
# Pendant la dégringolade, chaque rebond du rocher devient un temps : ESPACE à
# l'impact (fenêtre ±0,12 s) et Sisyphe répond aux dieux. Chaque cri réussi
# rapporte une part de la Révolte du sommet (série parfaite : ×1,3), laisse un
# anneau doré au sol et un éclat de Révolte à ramasser à la redescente.
# Un cri manqué ne coûte rien ; ne rien faire laisse la chute telle quelle.
# Les rebonds sont espacés en distance (z ∝ r²) : les temps se resserrent.

const WINDOW := 0.12
# Un appui jusqu’à EARLY_LOCK avant une fenêtre compte comme une tentative
# manquée pour ce temps : marteler la touche ne réussit pas tous les cris.
const EARLY_LOCK := 0.2
const MAX_BEATS := 8
const MIN_GAP := 0.35
const PERFECT_BONUS := 0.3
const CRY_SHARD_VALUE := 2
const HINT := "Si tu veux : ESPACE à un rebond = bonus de Révolte"
const RING_LIFE := 0.7

const PENDING := -1
const MISSED := 0
const HIT := 1

var game: Node
var rng := RandomNumberGenerator.new()
# Joueur simulé : probabilité de réussir chaque cri (0 = n'appuie jamais).
var autoplay_rate := 0.0
# Arbre, Volonté (V15.43) : Clameur élargit la fenêtre, Colère des damnés relève la part.
var window_bonus := 0.0
var extra_share := 0.0

var active := false
var beat_times: Array[float] = []
var results: Array[int] = []
var impacts: Array[Dictionary] = []   # {k, frac, x} des cris réussis
var base_revolt := 0
var bonus_granted := 0
var successes := 0

# Sauvegardés (clé « cry ») : compteurs pour les exploits et le Registre.
var cries := 0
var perfect_falls := 0
var best_bonus := 0

var _rings: Array[Dictionary] = []
var _ring_mesh: ArrayMesh
var _ring_material: StandardMaterial3D

func setup(main_node: Node) -> void:
	game = main_node
	rng.seed = 40417

# Nombre de temps d'une chute : au plus 8, et au moins MIN_GAP entre les deux derniers
# (les plus rapprochés, puisque l'impact k tombe à r = √(k/n)).
static func beat_count(roll_time: float, bounces: float) -> int:
	var n := clampi(int(round(bounces)), 1, MAX_BEATS)
	while n > 1 and roll_time * (1.0 - sqrt(float(n - 1) / float(n))) < MIN_GAP:
		n -= 1
	return n

# Instant (depuis le début de la phase de chute) du k-ième impact, k = 1..n.
static func beat_time(k: int, n: int, teeter: float, roll_time: float) -> float:
	return teeter + roll_time * sqrt(float(k) / float(maxi(1, n)))

# Hauteur de rebond pour une avance r² de la chute : nulle à chaque impact.
static func bounce_shape(r: float, n: int) -> float:
	return absf(sin(r * r * PI * float(maxi(1, n))))

# Révolte en plus pour s cris réussis sur n : jusqu'à +30 % de celle du sommet.
static func bonus_for(base: int, s: int, n: int, share: float = PERFECT_BONUS) -> int:
	if base <= 0 or n <= 0 or s <= 0:
		return 0
	if s >= n:
		return maxi(1, int(ceil(float(base) * share - 0.0001)))
	return int(floor(float(base) * share * float(s) / float(n) + 0.0001))

func beats() -> int:
	return beat_times.size()

func begin(revolt_base: int, teeter: float, roll_time: float, bounces: float) -> void:
	var n := beat_count(roll_time, bounces)
	beat_times.clear()
	results.clear()
	impacts.clear()
	for k in range(1, n + 1):
		beat_times.append(beat_time(k, n, teeter, roll_time))
		results.append(PENDING)
	base_revolt = revolt_base
	bonus_granted = 0
	successes = 0
	active = true

# Appui sur ESPACE pendant la chute. Rend true si l'appui a été pris par le cri.
func press(t: float) -> bool:
	if not active:
		return false
	for k in range(beat_times.size()):
		if results[k] != PENDING:
			continue
		var bt: float = beat_times[k]
		if absf(t - bt) <= WINDOW + window_bonus:
			_resolve(k, true)
			return true
		# Marteler ESPACE ne marche pas : un appui juste trop tôt fait passer ce rebond, sans rien afficher (V15.76).
		if t < bt - WINDOW - window_bonus:
			if t >= bt - WINDOW - window_bonus - EARLY_LOCK:
				_resolve(k, false)
			return true
	return true

# Avance du temps de chute : temps manqués, joueur simulé.
func update(t: float, delta: float) -> void:
	if not active:
		_update_rings(delta)
		return
	for k in range(beat_times.size()):
		if results[k] != PENDING:
			continue
		var bt: float = beat_times[k]
		if autoplay_rate > 0.0 and t >= bt:
			_resolve(k, rng.randf() < autoplay_rate)
		elif t > bt + WINDOW + window_bonus:
			_resolve(k, false)
	_update_rings(delta)

func _resolve(k: int, success: bool) -> void:
	results[k] = HIT if success else MISSED
	if success:
		successes += 1
		cries += 1
		var frac := float(k + 1) / float(beat_times.size())
		var x := 0.15
		if is_instance_valid(game) and is_instance_valid(game.boulder):
			x = game.boulder.global_position.x
			_spawn_ring(game.boulder.global_position)
		impacts.append({"k": k, "frac": frac, "x": x})
		var bonus := bonus_for(base_revolt, successes, beat_times.size(), PERFECT_BONUS + extra_share)
		if bonus > bonus_granted and is_instance_valid(game):
			game.revolt += bonus - bonus_granted
			bonus_granted = bonus
	if is_instance_valid(game):
		game.revolt_cry.emit(k, success)

# Fin de la dégringolade : bilan, une seule ligne de chronique.
func finish() -> void:
	if not active:
		return
	active = false
	for k in range(results.size()):
		if results[k] == PENDING:
			_resolve(k, false)
	best_bonus = maxi(best_bonus, bonus_granted)
	if not is_instance_valid(game):
		return
	var n := beat_times.size()
	if n > 0 and successes >= n:
		perfect_falls += 1
		# Après l'Ennui des dieux (V15.59), la Révolte n'est plus une monnaie : on ne l'annonce plus.
		if bool(game.get("gods_bored")):
			game.chronicle_entries.append("%.0f m — Chute parfaite : %d cris sur %d." % [game.distance_m, successes, n])
			if is_instance_valid(game.guardian_banner_label):
				game.guardian_banner_label.text = "CHUTE PARFAITE"
			return
		game.chronicle_entries.append("%.0f m — Chute parfaite : %d cris sur %d. +%d Révolte." % [game.distance_m, successes, n, bonus_granted])
		if is_instance_valid(game.guardian_banner_label):
			game.guardian_banner_label.text = "CHUTE PARFAITE — +%d RÉVOLTE" % bonus_granted
	elif successes > 0 and bool(game.get("gods_bored")):
		game.chronicle_entries.append("%.0f m — Cris : %d rebond(s) sur %d." % [game.distance_m, successes, n])
	elif successes > 0:
		game.chronicle_entries.append("%.0f m — Cri de Révolte : %d rebond(s) sur %d. +%d Révolte." % [game.distance_m, successes, n, bonus_granted])

func cancel() -> void:
	active = false
	impacts.clear()

func status_text() -> String:
	if beat_times.is_empty():
		return ""
	# Seuls les cris réussis se comptent (aucun échec affiché).
	return "CRIS : %d" % successes if successes > 0 else ""

# --- Anneau doré au point d'impact ------------------------------------------------

func _build_ring() -> void:
	# Couronne plate construite à la main (pas de primitive Godot nue près du rocher).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 48
	for i in range(segs):
		var a0 := TAU * float(i) / float(segs)
		var a1 := TAU * float(i + 1) / float(segs)
		var o0 := Vector3(cos(a0), 0.0, sin(a0))
		var o1 := Vector3(cos(a1), 0.0, sin(a1))
		var i0 := o0 * 0.78
		var i1 := o1 * 0.78
		st.set_normal(Vector3.UP)
		for v in [i0, o0, o1, i0, o1, i1]:
			st.add_vertex(v)
	_ring_mesh = st.commit()
	_ring_material = StandardMaterial3D.new()
	_ring_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_ring_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ring_material.albedo_color = Color(1.0, 0.78, 0.36, 0.9)

func _spawn_ring(at: Vector3) -> void:
	if _ring_mesh == null:
		_build_ring()
	var ring := MeshInstance3D.new()
	ring.mesh = _ring_mesh
	var material := _ring_material.duplicate() as StandardMaterial3D
	ring.material_override = material
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	game.add_child(ring)
	var ground_y: float = game._surface_y(at.z) + 0.04
	ring.global_position = Vector3(at.x, ground_y, at.z)
	ring.rotation.x = atan(float(game.CLIMB_SLOPE))
	ring.scale = Vector3.ONE * 0.6
	_rings.append({"node": ring, "material": material, "age": 0.0})

func _update_rings(delta: float) -> void:
	for i in range(_rings.size() - 1, -1, -1):
		var ring: Dictionary = _rings[i]
		var node: MeshInstance3D = ring.node
		ring.age = float(ring.age) + delta
		var u := clampf(float(ring.age) / RING_LIFE, 0.0, 1.0)
		if not is_instance_valid(node) or u >= 1.0:
			if is_instance_valid(node):
				node.queue_free()
			_rings.remove_at(i)
			continue
		node.scale = Vector3.ONE * lerpf(0.6, 2.4, 1.0 - pow(1.0 - u, 2.0))
		(ring.material as StandardMaterial3D).albedo_color.a = 0.9 * (1.0 - u)

# --- Sauvegarde ---------------------------------------------------------------

func to_save() -> Dictionary:
	return {"cries": cries, "perfect": perfect_falls, "best": best_bonus}

func load_from(data) -> void:
	if typeof(data) != TYPE_DICTIONARY:
		return
	cries = maxi(0, int(data.get("cries", 0)))
	perfect_falls = maxi(0, int(data.get("perfect", 0)))
	best_bonus = maxi(0, int(data.get("best", 0)))

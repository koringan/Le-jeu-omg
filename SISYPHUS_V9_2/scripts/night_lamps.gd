extends Node3D

# V16.11 — La nuit, les flammes éclairent vraiment. Toute flamme du jeu (braseros,
# torches des Fidèles, autel) entre dans le groupe FLAMES (RuinsKit.flame). Un petit
# nombre fixe de lumières se pose sur les flammes les plus proches de ce que regarde
# la caméra : le coût reste le même avec trois flammes ou cinquante.
# Une lumière ne change de flamme qu'une fois éteinte : rien ne saute à l'écran.

const FLAMES := preload("res://scripts/ruins_kit.gd").FLAMES
const LAMPS := 4
# Budget GPU : lumières de flammes par préréglage (Faible, Équilibrée, Élevée), sans ombre.
const LAMPS_BY_QUALITY := [2, 3, 4]
const ENERGY := 2.1
const RANGE := 8.5
const REACH := 34.0 # au-delà, une flamme n'est plus éclairante à l'écran
const LOOK_AHEAD := 9.0
const PICK_EVERY := 0.25
const FADE := 2.5 # par seconde

var lamps: Array[OmniLight3D] = []
var _hosts: Array = [] # flamme éclairée par chaque lumière (ou null)
var _levels: Array[float] = []
var _wanted: Array = []
var _pick_timer := 0.0
var _time := 0.0

func _init() -> void:
	name = "NightLamps"
	for i in range(LAMPS):
		var lamp := OmniLight3D.new()
		lamp.light_color = Color("ffa458")
		lamp.omni_range = RANGE
		lamp.omni_attenuation = 1.2
		lamp.light_specular = 0.3
		lamp.shadow_enabled = false
		lamp.visible = false
		add_child(lamp)
		lamps.append(lamp)
		_hosts.append(null)
		_levels.append(0.0)

# `night` : 0 le jour, 1 en pleine nuit. `quality` : préréglage graphique (0 à 2).
func update(delta: float, night: float, camera: Camera3D, quality: int) -> void:
	_time += delta
	if night <= 0.01:
		_pick_timer = 0.0
		for i in range(LAMPS):
			lamps[i].visible = false
			_hosts[i] = null
			_levels[i] = 0.0
		return
	_pick_timer -= delta
	if _pick_timer <= 0.0 and is_instance_valid(camera) and camera.is_inside_tree():
		_pick_timer = PICK_EVERY
		_wanted = nearest_flames(camera.global_position - camera.global_basis.z * LOOK_AHEAD, LAMPS_BY_QUALITY[clampi(quality, 0, 2)])
	for i in range(LAMPS):
		var alive := _burning(_hosts[i])
		var kept: bool = alive and _wanted.has(_hosts[i])
		_levels[i] = move_toward(_levels[i], 1.0 if kept else 0.0, delta * FADE)
		if not alive:
			_levels[i] = 0.0
		if not kept and _levels[i] <= 0.0:
			_hosts[i] = _free_flame()
		var lamp := lamps[i]
		lamp.visible = _burning(_hosts[i]) and _levels[i] > 0.0
		if lamp.visible:
			lamp.global_position = (_hosts[i] as Node3D).global_position + Vector3(0.0, 0.35, 0.0)
			var flicker := 0.9 + 0.07 * sin(_time * 9.0 + i * 2.1) + 0.05 * sin(_time * 23.0 + i * 4.7)
			lamp.light_energy = ENERGY * night * _levels[i] * flicker

# Le décor recyclé retire ses flammes de la scène avant de les libérer.
func _burning(flame) -> bool:
	return is_instance_valid(flame) and (flame as Node3D).is_inside_tree()

func _free_flame():
	for flame in _wanted:
		if _burning(flame) and not _hosts.has(flame):
			return flame
	return null

func nearest_flames(focus: Vector3, count: int) -> Array:
	var found: Array = []
	for flame in get_tree().get_nodes_in_group(FLAMES):
		var node := flame as Node3D
		if node == null or not node.is_visible_in_tree():
			continue
		var d := node.global_position.distance_squared_to(focus)
		if d < REACH * REACH:
			found.append([d, node])
	found.sort_custom(func(a, b): return a[0] < b[0])
	return found.slice(0, count).map(func(entry): return entry[1])

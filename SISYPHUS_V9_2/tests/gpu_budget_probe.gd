extends SceneTree

# Sonde de coût GPU par zone, heure et préréglage graphique. À lancer dans une
# FENÊTRE, sur une vraie carte graphique ; elle n'est pas en CI (pas de GPU).
# Elle refuse de tourner si une sauvegarde existe dans user:// : lancer avec un
# dossier de données vide, pour ne jamais toucher à la partie du joueur.
#   Windows (PowerShell) : $env:APPDATA="$env:TEMP\sisyphus-sonde"; mkdir $env:APPDATA -Force
#   godot --path SISYPHUS_V9_2 --resolution 1920x1080 -s res://tests/gpu_budget_probe.gd
# Affiche une ligne par cas : temps GPU médian et 95e centile, appels, triangles.
# PROBE_FRAMES=<n> : images mesurées par cas (240 par défaut).

const QUALITIES := ["Faible", "Équilibrée", "Élevée"]
const WARMUP := 90
# Changer de zone reconstruit le décor par tranches : délai maximal, en images.
const REBUILD_LIMIT := 3000

var measured := int(OS.get_environment("PROBE_FRAMES")) if OS.get_environment("PROBE_FRAMES") != "" else 240
var game
var frames := 0
var cases: Array = []
var current := -1
var waited := 0
var samples: Array[float] = []

func _process(_delta: float) -> bool:
	frames += 1
	if frames == 1:
		if DisplayServer.get_name() == "headless":
			return _stop("GPU_PROBE : une fenêtre est nécessaire.")
		if FileAccess.file_exists("user://sisyphus_save.json"):
			return _stop("GPU_PROBE : sauvegarde présente dans %s, rien n'est lancé." % OS.get_user_data_dir())
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
		for zone in range(4):
			for night in [false, true]:
				for quality in range(3):
					cases.append([zone, night, quality])
		return false
	if frames < 30:
		return false
	if frames == 30:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		print("GPU_PROBE %s | %s | %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_current_rendering_method(), root.size])
		return _next()
	_hold()
	waited += 1
	if waited < WARMUP or (bool(game.zone.rebuilding) and waited < REBUILD_LIMIT):
		samples.clear()
		return false
	samples.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	if samples.size() < measured:
		return false
	_report()
	return _next()

func _next() -> bool:
	current += 1
	if current >= cases.size():
		return _stop("GPU_PROBE_OK", 0)
	var zone: int = cases[current][0]
	waited = 0
	samples.clear()
	game.quality_preset = cases[current][2]
	game.distance_m = maxf(float(game.distance_m), zone * 500.0 + 100.0)
	var z: float = game.BOULDER_START_Z - (zone + 0.45) * 150.0 * game.WORLD_Z_PER_METER
	game.boulder.global_position = Vector3(0.15, 0.6 + (1.0 - z) * game.CLIMB_SLOPE + 0.95, z)
	game.boulder.linear_velocity = Vector3.ZERO
	game.last_boulder_z = z
	game.cycle_peak_z = z
	game._apply_display_settings()
	Engine.max_fps = 0
	return false

# Sisyphe pousse ; l'heure est figée le temps du cas.
func _hold() -> void:
	game.active_push = true
	game.stamina = 100.0
	game.divine_light.clock.held = true
	game.divine_light.clock.set_hour(0.5 if cases[current][1] else 12.5)

func _report() -> void:
	samples.sort()
	var view := root.get_viewport_rid()
	var draws := 0
	var triangles := 0
	for kind in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		draws += RenderingServer.viewport_get_render_info(view, kind, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		triangles += RenderingServer.viewport_get_render_info(view, kind, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
	print("GPU_PROBE zone %d | %s | %s | %.2f ms | p95 %.2f ms | %d appels | %d triangles" % [
		game.zone.current_zone, "nuit" if cases[current][1] else "jour", QUALITIES[cases[current][2]],
		samples[samples.size() / 2], samples[int(samples.size() * 0.95)], draws, triangles])

func _stop(message: String, code := 1) -> bool:
	print(message)
	quit(code)
	return true

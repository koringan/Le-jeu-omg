extends "res://tests/playtest_bot.gd"

# V15.89 — Coût des scripts par image, en headless (le rendu n'est PAS mesuré).
# Le joueur simulé fait 10 sommets. Chaque image est chronométrée de bout en bout (temps réel entre deux
# images, rendu absent en headless) ; le temps du joueur simulé lui-même est retiré. Ce qui reste = _process
# et _physics_process du jeu + moteur (physique, scène). Les moniteurs Performance.TIME_* ne servent pas ici :
# en headless ils ne sont rafraîchis qu'une fois par seconde. Échoue si une image dépasse MAX_FRAME_MS.
# Puis chronomètre directement les fonctions suspectes : changement de zone et début de chute.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/frame_cost_test.gd
const MAX_FRAME_MS := 8.0
# Temps réel mesuré sur une machine partagée (CI) : quelques images isolées dépassent 8 ms par bruit.
# Échec si plus de MAX_OVER_SHARE des images dépassent MAX_FRAME_MS, ou si une seule dépasse MAX_SPIKE_MS.
const MAX_OVER_SHARE := 0.003
const MAX_SPIKE_MS := 60.0
# V15.93 : passage de la chute à la redescente (stèles taillées pendant la chute) ; ~5 ms mesurés, 35 ms avant.
const MAX_FALL_TO_DESCENT_MS := 15.0
# FC_SUMMITS=<n> (variable d'environnement) : moins de sommets, pour un essai rapide hors CI.
var TARGET_SUMMITS := int(OS.get_environment("FC_SUMMITS")) if OS.get_environment("FC_SUMMITS") != "" else 10
# Les images d'un changement de zone : depuis V15.91, mountain_zone calcule le terrain, ses jupes et les
# textures du biome sur un fil de travail et construit rochers et habillage par tranches de 4 ms
# (zone.rebuilding reste vrai jusqu'au bout, environ 300 images). Jugées à part, sous MAX_ZONE_REBUILD_MS
# (avant V15.91 : 600 ms ; une image y montait à 280-550 ms).
const ZONE_REBUILD_FRAMES := 2
const MAX_ZONE_REBUILD_MS := 40.0
var since_zone_change := 999
var rebuild_flags: Array = []
var samples_proc: Array = []
var samples_phys: Array = []
var by_ctx := {}
var worst: Array = []
var prev_phase := ""
var prev_zone := -1
var frames := 0
var done := false
var last_us := 0
var max_bot_ms := 0.0
var prev_bot_ms := 0.0

func _initialize() -> void:
	skip_chantier = true # mesure la montée et la chute, pas le chantier du prototype
	super._initialize()
	max_t = 1e9

func _process(delta: float) -> bool:
	if done:
		return false
	var now := Time.get_ticks_usec()
	var frame_ms: float = (now - last_us) / 1000.0
	last_us = now
	var r: bool = super._process(delta)
	var bot_ms: float = (Time.get_ticks_usec() - now) / 1000.0
	if game == null or not is_instance_valid(game) or not game.is_inside_tree():
		return r
	frames += 1
	if frames < 30:
		return r
	max_bot_ms = maxf(max_bot_ms, bot_ms)
	# p = image entière hors joueur simulé (de la fin de l'image précédente du bot au début de celle-ci,
	# soit _process/_physics_process du jeu et le moteur) ; ph = part du joueur simulé, journalisée à part.
	var p: float = maxf(0.0, frame_ms - prev_bot_ms)
	var ph: float = 0.0
	prev_bot_ms = bot_ms
	samples_proc.append(p)
	samples_phys.append(ph)
	var phase: String = str(game.ascent_phase)
	var zone_i: int = int(game.last_zone)
	var ctx := phase
	since_zone_change += 1
	if zone_i != prev_zone and prev_zone >= 0:
		since_zone_change = 0
	var rebuilding: bool = since_zone_change < ZONE_REBUILD_FRAMES or bool(game.zone.get("rebuilding"))
	if rebuilding:
		ctx = "reconstruction de zone"
	elif phase != prev_phase and prev_phase != "":
		ctx = "%s→%s" % [prev_phase, phase]
	# L'image mesurée ici couvre le travail du jeu entre deux passages du joueur simulé : on marque aussi
	# l'image d'avant le changement de zone, pour ne pas dépendre de l'ordre d'exécution du moteur.
	if since_zone_change == 0 and rebuild_flags.size() > 0:
		rebuild_flags[rebuild_flags.size() - 1] = true
	rebuild_flags.append(rebuilding)
	prev_phase = phase
	prev_zone = zone_i
	var cur: Array = by_ctx.get(ctx, [0, 0.0, 0.0])
	by_ctx[ctx] = [int(cur[0]) + 1, float(cur[1]) + p + ph, maxf(float(cur[2]), p + ph)]
	worst.append([p + ph, p, ph, ctx, zone_i, int(game.summit_count), frames])
	if worst.size() > 40:
		worst.sort_custom(func(a, b): return a[0] > b[0])
		worst.resize(12)
	if int(game.summit_count) >= TARGET_SUMMITS:
		_finish()
	return r

func _pct(a: Array, q: float) -> float:
	var s := a.duplicate()
	s.sort()
	return float(s[clampi(int(q * (s.size() - 1)), 0, s.size() - 1)])

func _time_call(c: Callable, n: int = 5) -> float:
	var best := 1e9
	for i in range(n):
		var t0 := Time.get_ticks_usec()
		c.call()
		best = minf(best, (Time.get_ticks_usec() - t0) / 1000.0)
	return best

func _finish() -> void:
	done = true
	worst.sort_custom(func(a, b): return a[0] > b[0])
	print("FRAME_COST frames=%d t=%d summits=%d" % [samples_proc.size(), t, game.summit_count])
	print("FRAME_COST jeu (process + physics + moteur, sans rendu)  médiane %.2f ms  p99 %.2f ms  p99.9 %.2f ms  pire %.2f ms" % [_pct(samples_proc, 0.5), _pct(samples_proc, 0.99), _pct(samples_proc, 0.999), _pct(samples_proc, 1.0)])
	print("FRAME_COST joueur simulé (exclu)  pire %.2f ms" % max_bot_ms)
	for ctx in by_ctx.keys():
		var v: Array = by_ctx[ctx]
		print("FRAME_CTX %-22s images %6d  moyenne %.2f ms  pire %.2f ms" % [ctx, v[0], float(v[1]) / float(v[0]), v[2]])
	for i in range(mini(8, worst.size())):
		var w: Array = worst[i]
		print("FRAME_WORST %.2f ms %s zone %d sommet %d image %d" % [w[0], w[3], w[4], w[5], w[6]])
	# Fonctions suspectes, chronométrées une à une (meilleur de 5 appels).
	var z: int = int(game.last_zone)
	# Changement de zone : chaque étape de mountain_zone.set_zone, appelée d'un bloc (sans fil ni tranches).
	for step in ["_step_surfaces", "_step_landmarks", "_step_ridges", "_rebuild_cliff_faces", "_rebuild_cliff_skirts",
			"_rebuild_slope_rocks", "_step_dressing", "_step_roads", "_step_stage"]:
		print("FUNC zone.%s %.2f ms" % [step, _time_call(Callable(game.zone, step), 3)])
	print("FUNC _apply_zone_atmosphere %.2f ms" % _time_call(func(): game._apply_zone_atmosphere(z)))
	print("FUNC _save_game %.2f ms" % _time_call(func(): game._save_game()))
	print("FUNC _update_ui %.2f ms" % _time_call(func(): game._update_ui()))
	print("FUNC _begin_fall (non appelée : change l'état) — voir FRAME_CTX climb→fall")
	var fail := false
	var limit_hits := 0
	var spike_hits := 0
	var rebuild_hits := 0
	for i in range(samples_proc.size()):
		var ms: float = float(samples_proc[i]) + float(samples_phys[i])
		if bool(rebuild_flags[i]):
			if ms > MAX_ZONE_REBUILD_MS: rebuild_hits += 1
		else:
			if ms > MAX_FRAME_MS: limit_hits += 1
			if ms > MAX_SPIKE_MS: spike_hits += 1
	print("FRAME_COST hors reconstruction de zone : %d image(s) sur %d au-delà de %.0f ms (%.2f %%)" % [limit_hits, samples_proc.size(), MAX_FRAME_MS, 100.0 * limit_hits / maxf(1.0, samples_proc.size())])
	if limit_hits > int(MAX_OVER_SHARE * samples_proc.size()):
		fail = true
		print("FRAME_COST_TEST_FAIL: trop d'images au-delà de %.0f ms hors reconstruction de zone" % MAX_FRAME_MS)
	if spike_hits > 0:
		fail = true
		print("FRAME_COST_TEST_FAIL: %d image(s) hors reconstruction de zone au-delà de %.0f ms" % [spike_hits, MAX_SPIKE_MS])
	if rebuild_hits > 0:
		fail = true
		print("FRAME_COST_TEST_FAIL: %d image(s) de reconstruction de zone au-delà de %.0f ms" % [rebuild_hits, MAX_ZONE_REBUILD_MS])
	if by_ctx.has("fall→descent") and float(by_ctx["fall→descent"][2]) > MAX_FALL_TO_DESCENT_MS:
		fail = true
		print("FRAME_COST_TEST_FAIL: passage chute → redescente à %.1f ms (seuil %.0f ms)" % [float(by_ctx["fall→descent"][2]), MAX_FALL_TO_DESCENT_MS])
	if not fail:
		print("FRAME_COST_TEST_OK")
	game.set_process(false)
	game.set_physics_process(false)
	game.queue_free()
	for p in SAVE_FILES:
		if FileAccess.file_exists(p): DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	for p in stashed.keys():
		var f := FileAccess.open(p, FileAccess.WRITE)
		if f: f.store_buffer(stashed[p])
	quit(1 if fail else 0)

extends RefCounted
## Gestes de Sisyphe au sommet et pendant la chute (partitions seules, sans nœud).
## Chaque partition est une suite de clés [temps, {canal: valeur}] ; un canal absent
## d'une clé garde sa course vers la clé suivante qui le nomme. sisyphus_rig.gd les joue.
##
## Canaux : away (0-1, du point de départ au point visé), turn (0-1, se tourne vers le
## rocher), push (paumes sur la roche), crouch (m), bend (buste vers l'avant, rad),
## lean (roulis, rad), nod (tête baissée, rad), lunge (pas vers le rocher, m),
## et le poids des gestes de bras : guard, reach, head, knees, hips, touch, brow.

## Instant où le rocher passe à sa hauteur : la partition attend là qu'il soit passé
## (la chute part plus ou moins vite selon la hauteur du sommet).
const PASSING := 1.15
## Il suit le rocher des yeux jusqu'à ce que le bruit du choc lui parvienne (ECHO s après
## l'impact) : la partition attend là, et le geste tombe dans le plan de fall_shot.gd.
const CRASH := 3.1
const ECHO := 0.5

## Sommet ordinaire : le rocher revient sur lui. Il retient, s'écarte, tend le bras,
## le suit des yeux, puis se prend la tête quand le rocher s'écrase, et ploie.
const WARD := [
	[0.0, {"push": 1.0, "away": 0.0, "turn": 0.0, "crouch": 0.04, "bend": 0.0, "guard": 0.0, "reach": 0.0, "head": 0.0, "lean": 0.0, "nod": 0.0, "lunge": 0.0}],
	[0.3, {"push": 1.0, "away": 0.0, "crouch": 0.1, "bend": -0.12, "guard": 0.0, "lean": 0.0, "turn": 0.0}],
	[0.5, {"push": 0.0, "guard": 1.0, "crouch": 0.14, "bend": -0.2}],
	[0.95, {"away": 1.0, "guard": 0.9, "crouch": 0.1, "bend": -0.1, "lean": 0.16, "reach": 0.0}],
	[PASSING, {"turn": 1.0, "guard": 0.85, "lean": 0.1, "lunge": 0.0, "reach": 0.0}],
	[1.5, {"reach": 1.0, "guard": 0.0, "bend": 0.3, "lunge": 0.45, "crouch": 0.1, "head": 0.0, "lean": 0.0}],
	[2.4, {"reach": 1.0, "bend": 0.26, "crouch": 0.07}],
	[CRASH, {"reach": 0.0, "head": 0.0, "bend": 0.12, "crouch": 0.03, "nod": 0.0}],
	[CRASH + 0.55, {"head": 1.0, "bend": 0.04, "nod": -0.05}],
	[CRASH + 1.3, {"head": 1.0, "bend": 0.42, "nod": 0.3, "crouch": 0.16}],
]

## Le rocher est à lui : il s'écarte de même, puis le regarde partir, droit, sans regret.
const STAND_ASIDE := [
	[0.0, {"push": 0.0, "away": 0.0, "turn": 0.0, "crouch": 0.04, "bend": 0.0, "guard": 0.0, "hips": 0.0, "lean": 0.0, "nod": 0.0}],
	[0.3, {"guard": 0.8, "crouch": 0.1, "bend": -0.1}],
	[0.9, {"away": 1.0, "guard": 0.6, "turn": 0.4, "crouch": 0.06}],
	[PASSING, {"turn": 1.0, "guard": 0.5}],
	[1.6, {"guard": 0.0, "crouch": 0.0, "bend": -0.05, "hips": 0.0}],
	[2.3, {"hips": 1.0, "bend": -0.1}],
]

## Cinématique de fin : le coup des dieux ne vient pas. Ses bras retombent, il regarde autour de lui.
const DOUBT := [
	[0.0, {"away": 1.0, "turn": 1.0, "push": 0.0, "guard": 0.85, "crouch": 0.1, "bend": -0.1, "lean": 0.1, "nod": 0.0, "lunge": 0.0, "reach": 0.0}],
	[0.5, {"guard": 0.8, "nod": 0.0}],
	[1.4, {"guard": 0.0, "crouch": 0.02, "bend": 0.0, "lean": 0.0, "nod": -0.12}],
]

## L'attente au sommet : une fois passé sur le flanc du rocher, il souffle, mains sur
## les genoux, puis se redresse, une main sur la pierre, et regarde la vallée.
const REST := [
	[0.0, {"knees": 0.0, "bend": 0.0, "crouch": 0.0, "nod": 0.0, "touch": 0.0}],
	[0.7, {"knees": 1.0, "bend": 0.72, "crouch": 0.13, "nod": 0.1}],
	[3.0, {"knees": 1.0, "bend": 0.66, "crouch": 0.12, "nod": 0.0, "touch": 0.0}],
	[3.9, {"knees": 0.0, "bend": -0.04, "crouch": 0.0, "nod": 0.0}],
	[4.6, {"touch": 1.0, "bend": -0.04}],
]
## Main au front, de temps en temps, pendant l'attente.
const BROW_EVERY := 11.0
const BROW_TIME := 2.0

## Le coup qui reste : il s'arc-boute contre le rocher et le lance dans la pente.
const SHOVE := [
	[0.0, {"away": 0.0, "turn": 0.0, "push": 0.0, "crouch": 0.0, "bend": 0.0, "lunge": 0.0, "reach": 0.0, "hips": 0.0, "nod": 0.0}],
	[0.25, {"away": 1.0, "turn": 1.0, "push": 1.0, "crouch": 0.1, "bend": 0.1, "lunge": 0.0}],
	[0.6, {"crouch": 0.16, "bend": 0.16, "lunge": -0.06, "push": 1.0}],
	[1.0, {"crouch": 0.08, "bend": 0.3, "lunge": 0.35, "push": 1.0, "reach": 0.0}],
	[1.2, {"push": 0.0, "reach": 1.0, "bend": 0.34, "lunge": 0.5}],
	[1.7, {"reach": 0.8, "bend": 0.16, "crouch": 0.05}],
	[2.4, {"reach": 0.0, "crouch": 0.0, "bend": -0.05, "hips": 0.0}],
	[3.1, {"hips": 1.0, "bend": -0.1, "nod": -0.05}],
]

## Durée du passage vers le flanc du rocher (s), et chemin (m, depuis le rocher).
const WALK_START := 0.2
const WALK_TIME := 1.9
const FLANK := Vector3(-1.82, 0.0, -0.35)
const FLANK_WAY := Vector3(-2.1, 0.0, 1.0)
## Où il s'écarte quand le rocher lui revient dessus (x monde, relatif au rocher).
const ASIDE_X := -2.15


## Valeurs de tous les canaux d'une partition à l'instant t.
static func sample(track: Array, t: float) -> Dictionary:
	var out := {}
	for i in track.size():
		var values: Dictionary = track[i][1]
		for key in values:
			if out.has(key):
				continue
			out[key] = _channel(track, key, i, t)
	return out


static func _channel(track: Array, key: String, first: int, t: float) -> float:
	var from_t := float(track[first][0])
	var from_v := float(track[first][1][key])
	for i in range(first + 1, track.size()):
		var values: Dictionary = track[i][1]
		if not values.has(key):
			continue
		var to_t := float(track[i][0])
		if t < to_t:
			return lerpf(from_v, float(values[key]), smoothstep(from_t, to_t, t))
		from_t = to_t
		from_v = float(values[key])
	return from_v


## Poids du geste « main au front » pendant l'attente.
static func brow_weight(rest_time: float) -> float:
	if rest_time < 7.0:
		return 0.0
	var u := fposmod(rest_time - 7.0, BROW_EVERY)
	return smoothstep(0.0, 0.5, u) * (1.0 - smoothstep(BROW_TIME - 0.6, BROW_TIME, u))


## Chemin du flanc : point (relatif au rocher) à la fraction u, depuis start.
static func walk_point(start: Vector3, u: float) -> Vector3:
	var way := FLANK_WAY
	var first := start.distance_to(way)
	var total := first + way.distance_to(FLANK)
	var done := clampf(u, 0.0, 1.0) * total
	# Virage arrondi : moyenne glissante sur 60 cm.
	var sum := Vector3.ZERO
	for k in 5:
		var s := clampf(done + (float(k) - 2.0) * 0.15 * minf(1.0, minf(done, total - done) / 0.3), 0.0, total)
		sum += start.lerp(way, s / maxf(first, 0.001)) if s < first else way.lerp(FLANK, (s - first) / maxf(total - first, 0.001))
	return sum / 5.0

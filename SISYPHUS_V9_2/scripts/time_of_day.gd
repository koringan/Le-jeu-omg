extends RefCounted

# V15.28 — DA « Une journée d'Hellade ». Une seule table pilote le soleil, le
# ciel, la brume et l'exposition. V16.07 : l'heure vient de l'horloge du monde
# (day_cycle.gd) ; HOURS place ces lumières sur le cadran, SUN_PATH et MOON_PATH
# donnent la course du soleil et de la lune.

const START_HOUR := 16.0 # une partie s'ouvre dans la lumière de l'image de référence

# Les quatre heures de la fin du jour (16 h, 18 h, coucher, heure bleue). Angles en degrés : sun_elevation au-dessus de
# l'horizon, sun_yaw = rotation Y du soleil (-118 : à gauche, côté vallée, en
# lumière rasante ; il passe devant le joueur en montant vers le coucher).
const KEYS := [
	{ # Sentier des Exilés — 16 h, soleil d'or encore haut.
		"sun_elevation": 28.0, "sun_yaw": -118.0, "sun_color": Color("ffdcaa"), "sun_energy": 2.05,
		"fill_color": Color("a9bdd6"), "fill_energy": 0.3,
		"ambient_color": Color("d8c6a6"), "ambient_energy": 0.42, "sky_contribution": 0.45,
		# V15.60 : brume plus légère et halo du soleil resserré ; à contre-jour, le
		# ciel virait au crème uniforme (« laiteux ») et effaçait vallée et chaînes.
		"fog_color": Color("dcc39c"), "fog_density": 0.0011, "fog_depth_end": 280.0, "fog_sun_scatter": 0.15,
		"volumetric_density": 0.0008, "exposure": 0.92,
		"zenith": Color("6a9cc9"), "horizon": Color("e2d0b0"), "glow": Color("ffd08c"), "haze": Color("d2bf9e"),
		"range": Color("6c6c74"), "cloud": Color("fff4e2"), "ground": Color("8a6a4a"),
		"glow_size": 8.0, "glow_strength": 0.6, "cloud_amount": 0.32, "stars": 0.0, "sky_energy": 0.8, "saturation": 0.7,
	},
	{ # Bois de l'Oubli — 18 h, lumière rasante et chaude entre les cyprès.
		"sun_elevation": 18.0, "sun_yaw": -134.0, "sun_color": Color("ffc88a"), "sun_energy": 1.95,
		"fill_color": Color("a2b2cc"), "fill_energy": 0.28,
		"ambient_color": Color("d6bf9c"), "ambient_energy": 0.36, "sky_contribution": 0.45,
		"fog_color": Color("dcbb8c"), "fog_density": 0.0015, "fog_depth_end": 260.0, "fog_sun_scatter": 0.24,
		"volumetric_density": 0.0011, "exposure": 0.95,
		"zenith": Color("5a8cbc"), "horizon": Color("e8c896"), "glow": Color("ffc47e"), "haze": Color("d6b88e"),
		"range": Color("66616a"), "cloud": Color("ffe6c4"), "ground": Color("7a5e44"),
		"glow_size": 6.0, "glow_strength": 0.8, "cloud_amount": 0.36, "stars": 0.0, "sky_energy": 0.86, "saturation": 0.76,
	},
	{ # Marches de Cendre — coucher, ciel orange et violet, fumées.
		"sun_elevation": 7.0, "sun_yaw": -152.0, "sun_color": Color("ff9a5c"), "sun_energy": 1.85,
		"fill_color": Color("8d8fb8"), "fill_energy": 0.3,
		# V15.52 : brume de fumée gris-violet plus légère ; l'orange reste au soleil et
		# au ciel bas au lieu de noyer tout l'écran (DA : aucune dominante plein écran).
		"ambient_color": Color("b89f9c"), "ambient_energy": 0.38, "sky_contribution": 0.45,
		"fog_color": Color("a88a86"), "fog_density": 0.0018, "fog_depth_end": 240.0, "fog_sun_scatter": 0.28,
		"volumetric_density": 0.0011, "exposure": 0.96,
		"zenith": Color("443f78"), "horizon": Color("f2a070"), "glow": Color("ff8a4c"), "haze": Color("b8908c"),
		"range": Color("5e4c58"), "cloud": Color("ffb487"), "ground": Color("4a3430"),
		"glow_size": 3.0, "glow_strength": 1.25, "cloud_amount": 0.42, "stars": 0.0, "sky_energy": 1.0, "saturation": 0.84,
	},
	{ # Seuil des Dieux — heure bleue, marbre clair, dernier reflet froid.
		"sun_elevation": 9.0, "sun_yaw": -165.0, "sun_color": Color("dfe4ff"), "sun_energy": 1.35,
		"fill_color": Color("9fb2d8"), "fill_energy": 0.4,
		# V15.52 : ciel plus profond et brume plus claire-semée : le marbre se lit sur
		# un fond bleu nuit au lieu d'un voile laiteux.
		"ambient_color": Color("b4bdd4"), "ambient_energy": 0.42, "sky_contribution": 0.5,
		"fog_color": Color("8f9cbc"), "fog_density": 0.0015, "fog_depth_end": 240.0, "fog_sun_scatter": 0.15,
		"volumetric_density": 0.0008, "exposure": 0.94,
		"zenith": Color("1e2f5e"), "horizon": Color("aab3cf"), "glow": Color("e6d8ff"), "haze": Color("97a3c2"),
		"range": Color("56607e"), "cloud": Color("d8dcf0"), "ground": Color("3c4256"),
		"glow_size": 4.0, "glow_strength": 0.6, "cloud_amount": 0.28, "stars": 0.35, "sky_energy": 1.0, "saturation": 0.8,
	},
]

# V15.47 : la nuit, sans soleil ; la lumière directionnelle devient une lune
# froide. V16.07 : la lune est plus claire, le chemin reste lisible en montant.
const NIGHT := {
	"sun_elevation": 32.0, "sun_yaw": -150.0, "sun_color": Color("a9b8e0"), "sun_energy": 0.75,
	"fill_color": Color("5a6a96"), "fill_energy": 0.18,
	"ambient_color": Color("5a6688"), "ambient_energy": 0.62, "sky_contribution": 0.35,
	"fog_color": Color("2c3552"), "fog_density": 0.0024, "fog_depth_end": 200.0, "fog_sun_scatter": 0.05,
	"volumetric_density": 0.0008, "exposure": 1.05,
	"zenith": Color("070c1c"), "horizon": Color("26304e"), "glow": Color("aab8e8"), "haze": Color("2a3150"),
	"range": Color("121828"), "cloud": Color("323c5c"), "ground": Color("10141e"),
	"glow_size": 60.0, "glow_strength": 0.55, "cloud_amount": 0.22, "stars": 1.0, "sky_energy": 1.0, "saturation": 0.8,
}
# Aube : soleil à 5°, rose et or, brume basse (DA : #FFB98A).
const DAWN := {
	"sun_elevation": 5.0, "sun_yaw": -104.0, "sun_color": Color("ffb98a"), "sun_energy": 1.55,
	"fill_color": Color("a99cc4"), "fill_energy": 0.3,
	"ambient_color": Color("c8a8a2"), "ambient_energy": 0.36, "sky_contribution": 0.45,
	"fog_color": Color("dcaa98"), "fog_density": 0.0034, "fog_depth_end": 190.0, "fog_sun_scatter": 0.45,
	"volumetric_density": 0.0024, "exposure": 1.0,
	"zenith": Color("6578aa"), "horizon": Color("f3bba2"), "glow": Color("ffb98a"), "haze": Color("e2b2a2"),
	"range": Color("6a5a6c"), "cloud": Color("ffd2be"), "ground": Color("5a4a44"),
	"glow_size": 4.0, "glow_strength": 1.0, "cloud_amount": 0.34, "stars": 0.06, "sky_energy": 1.0, "saturation": 0.84,
}

# Matin : lumière claire et fraîche, soleil derrière l'épaule gauche.
const MORNING := {
	"sun_elevation": 27.0, "sun_yaw": -84.0, "sun_color": Color("ffe9c8"), "sun_energy": 1.9,
	"fill_color": Color("aec4de"), "fill_energy": 0.3,
	"ambient_color": Color("ccc8bc"), "ambient_energy": 0.42, "sky_contribution": 0.45,
	"fog_color": Color("d6ccb8"), "fog_density": 0.0014, "fog_depth_end": 260.0, "fog_sun_scatter": 0.14,
	"volumetric_density": 0.001, "exposure": 0.9,
	"zenith": Color("5f98cc"), "horizon": Color("dcd8c8"), "glow": Color("ffe2b4"), "haze": Color("c8c4b8"),
	"range": Color("68707e"), "cloud": Color("fff6ea"), "ground": Color("857058"),
	"glow_size": 8.0, "glow_strength": 0.5, "cloud_amount": 0.3, "stars": 0.0, "sky_energy": 0.8, "saturation": 0.72,
}
# Midi : soleil haut, ombres courtes, ciel d'Attique profond.
const NOON := {
	"sun_elevation": 54.0, "sun_yaw": -100.0, "sun_color": Color("fff3dc"), "sun_energy": 1.75,
	"fill_color": Color("b2c8e2"), "fill_energy": 0.32,
	"ambient_color": Color("d2ccbc"), "ambient_energy": 0.42, "sky_contribution": 0.45,
	"fog_color": Color("d2ccbe"), "fog_density": 0.0009, "fog_depth_end": 290.0, "fog_sun_scatter": 0.1,
	"volumetric_density": 0.0006, "exposure": 0.86,
	"zenith": Color("4c8ac8"), "horizon": Color("d2d8d6"), "glow": Color("fff0cc"), "haze": Color("bfc4c2"),
	"range": Color("687486"), "cloud": Color("fffaf2"), "ground": Color("8a7458"),
	"glow_size": 12.0, "glow_strength": 0.4, "cloud_amount": 0.28, "stars": 0.0, "sky_energy": 0.8, "saturation": 0.7,
}

# Le cadran : [heure, lumière]. Entre deux entrées, tout se fond en continu.
static func _dial() -> Array:
	return [
		[4.2, NIGHT], [6.2, DAWN], [8.6, MORNING], [12.5, NOON],
		[16.0, KEYS[0]], [18.0, KEYS[1]], [19.5, KEYS[2]], [20.5, KEYS[3]], [22.0, NIGHT],
	]

# Course des astres : (heure, hauteur, rotation Y), angles en degrés. Le soleil et
# la lune restent côté vallée (à gauche) : à droite, la falaise mettrait le chemin
# à l'ombre (essayé et écarté en V15.60). La lune continue après 24 h.
const SUN_PATH: Array[Vector3] = [
	Vector3(5.2, -7.0, -64.0), Vector3(6.2, 5.0, -70.0), Vector3(8.6, 27.0, -84.0), Vector3(12.5, 54.0, -100.0),
	Vector3(16.0, 28.0, -118.0), Vector3(18.0, 18.0, -134.0), Vector3(19.5, 7.0, -152.0), Vector3(20.6, -5.0, -163.0),
]
const MOON_PATH: Array[Vector3] = [
	Vector3(19.4, -3.0, -108.0), Vector3(20.6, 10.0, -118.0), Vector3(24.5, 28.0, -146.0), Vector3(27.5, 17.0, -164.0),
	Vector3(29.8, -2.0, -176.0),
]

static func _on_path(path: Array[Vector3], hour: float) -> Vector2:
	if hour <= path[0].x:
		return Vector2(path[0].y, path[0].z)
	for i in range(path.size() - 1):
		if hour <= path[i + 1].x:
			var t := inverse_lerp(path[i].x, path[i + 1].x, hour)
			return Vector2(lerpf(path[i].y, path[i + 1].y, t), lerpf(path[i].z, path[i + 1].z, t))
	return Vector2(path[-1].y, path[-1].z)

# Hauteur et rotation Y, en degrés.
static func sun_angles(hour: float) -> Vector2:
	return _on_path(SUN_PATH, fposmod(hour, 24.0))

static func moon_angles(hour: float) -> Vector2:
	var h := fposmod(hour, 24.0)
	return _on_path(MOON_PATH, h + 24.0 if h < 12.0 else h)

# Un astre éclaire peu à peu en se levant : la lumière directionnelle passe du
# soleil à la lune pendant que les deux sont éteints, sans saut d'ombre.
static func _risen(elevation: float) -> float:
	return smoothstep(0.0, 5.0, elevation)

# L'état complet du ciel et de la lumière à une heure donnée (0 à 24).
static func at_hour(hour: float) -> Dictionary:
	var h := fposmod(hour, 24.0)
	var dial := _dial()
	var state: Dictionary = NIGHT.duplicate()
	for i in range(dial.size() - 1):
		if h >= float(dial[i][0]) and h < float(dial[i + 1][0]):
			state = blend(dial[i][1], dial[i + 1][1], inverse_lerp(float(dial[i][0]), float(dial[i + 1][0]), h))
			break
	var sun := sun_angles(h)
	var moon := moon_angles(h)
	var sun_up := sun.x > 0.0
	var light := sun if sun_up else moon
	state.sun_elevation = maxf(light.x, 0.5)
	state.sun_yaw = light.y
	if not sun_up:
		state.sun_color = NIGHT.sun_color
		state.sun_energy = NIGHT.sun_energy
	state.sun_energy = float(state.sun_energy) * _risen(light.x)
	if not sun_up: # la lune ne prend le relais qu'une fois le soleil bien couché
		state.sun_energy = float(state.sun_energy) * _risen(-sun.x)
	state.sun_disk = 1.0 if sun_up else 0.0
	state.moon_elevation = moon.x
	state.moon_yaw = moon.y
	state.moon = night_weight(h)
	return state

# Part de nuit (0 le jour, 1 en pleine nuit) et part d'aube.
static func night_weight(hour: float) -> float:
	var h := fposmod(hour, 24.0)
	if h >= 12.0:
		return smoothstep(19.9, 21.8, h)
	return 1.0 - smoothstep(4.2, 5.8, h)

static func dawn_weight(hour: float) -> float:
	var h := fposmod(hour, 24.0)
	return smoothstep(4.6, 6.0, h) * (1.0 - smoothstep(6.4, 8.2, h))

# Repère 0 à 3 des heures du jour pour le son (0 plein jour, 1 : 18 h, 2 : coucher,
# 3 : heure bleue) ; la nuit garde les grillons et la chouette.
static func day_position(hour: float) -> float:
	var h := fposmod(hour, 24.0)
	if h < 7.0:
		return 2.7 * (1.0 - smoothstep(5.0, 7.0, h))
	if h < 16.0:
		return 0.0
	if h < 18.0:
		return (h - 16.0) / 2.0
	if h < 19.5:
		return 1.0 + (h - 18.0) / 1.5
	if h < 20.5:
		return 2.0 + (h - 19.5)
	return lerpf(3.0, 2.7, smoothstep(20.5, 22.0, h))

# Mélange de deux états (même clés que KEYS).
static func blend(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	var w := clampf(t, 0.0, 1.0)
	for key in a.keys():
		if not b.has(key):
			out[key] = a[key]
			continue
		var va = a[key]
		var vb = b[key]
		if va is Color:
			out[key] = (va as Color).lerp(vb, w)
		else:
			out[key] = lerpf(float(va), float(vb), w)
	return out

# Une des quatre heures de KEYS (0 à 3), ou un mélange de deux voisines.
static func sample(position: float) -> Dictionary:
	var p := clampf(position, 0.0, float(KEYS.size() - 1))
	var i := int(floorf(p))
	return blend(KEYS[i], KEYS[mini(i + 1, KEYS.size() - 1)], p - float(i))

static func create_sky_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/hellade_sky.gdshader")
	return material

# Depuis Godot 4.8, le rendu Compatibility (repli OpenGL) sort nettement plus
# clair et plus délavé que Forward+ à réglages égaux (zone 0 : luminance moyenne
# 200 contre 169, saturation 0,38 contre 0,48). Mesuré en rendu logiciel : une
# exposition ×0,62 ramène le repli sur Forward+.
const COMPATIBILITY_EXPOSURE := 0.62
const HAZE_SCALE := 0.42
const VOLUMETRIC_SCALE := 0.25
const SSAO_INTENSITY := 1.1
const SSAO_RADIUS := 1.0
const SSAO_POWER := 1.25

static func renderer_exposure_scale() -> float:
	var method := RenderingServer.get_current_rendering_method()
	return COMPATIBILITY_EXPOSURE if method == "gl_compatibility" else 1.0

# Applique l'heure à l'environnement, au soleil, au contre-jour et au ciel.
static func apply(state: Dictionary, env: Environment, sun: DirectionalLight3D, fill: DirectionalLight3D, sky_material: ShaderMaterial) -> void:
	if is_instance_valid(sun):
		sun.rotation_degrees = Vector3(-float(state.sun_elevation), float(state.sun_yaw), 0.0)
		sun.light_color = state.sun_color
		sun.light_energy = state.sun_energy
	if is_instance_valid(fill):
		fill.light_color = state.fill_color
		fill.light_energy = state.fill_energy
	if env != null:
		env.ambient_light_color = state.ambient_color
		env.ambient_light_energy = state.ambient_energy
		env.ambient_light_sky_contribution = state.sky_contribution
		env.fog_light_color = state.fog_color
		# V15.66 : « trop de brume » en partie réelle : brume de distance et brume
		# volumétrique fortement réduites ; les rapports entre zones et heures restent.
		env.fog_density = float(state.fog_density) * HAZE_SCALE
		env.fog_depth_end = state.fog_depth_end
		env.fog_sun_scatter = state.fog_sun_scatter
		env.volumetric_fog_density = float(state.volumetric_density) * VOLUMETRIC_SCALE
		# V15.66 : « creux sombre sous le rocher » : l'occlusion ambiante de
		# main.gd (intensité 2,2, rayon 1,6) noircissait tout le dessous du rocher
		# et le pied des parois. Adoucie ici, avec le reste de la lumière.
		env.ssao_intensity = SSAO_INTENSITY
		env.ssao_radius = SSAO_RADIUS
		env.ssao_power = SSAO_POWER
		env.volumetric_fog_albedo = (state.fog_color as Color).lightened(0.2)
		env.tonemap_exposure = float(state.exposure) * renderer_exposure_scale()
		# V15.99 : couleurs plus sourdes, comme l'image de référence (saturation
		# moyenne mesurée 0,2 contre 0,34 en jeu) ; le soleil chaud et les photos de
		# terre poussaient le sol vers l'orange.
		env.adjustment_saturation = float(state.get("saturation", 1.0))
	if sky_material != null:
		sky_material.set_shader_parameter("zenith_color", state.zenith)
		sky_material.set_shader_parameter("horizon_color", state.horizon)
		sky_material.set_shader_parameter("glow_color", state.glow)
		sky_material.set_shader_parameter("haze_color", state.haze)
		sky_material.set_shader_parameter("range_color", state.range)
		sky_material.set_shader_parameter("cloud_color", state.cloud)
		sky_material.set_shader_parameter("ground_color", state.ground)
		sky_material.set_shader_parameter("glow_size", state.glow_size)
		sky_material.set_shader_parameter("glow_strength", state.glow_strength)
		sky_material.set_shader_parameter("cloud_amount", state.cloud_amount)
		sky_material.set_shader_parameter("stars", state.stars)
		sky_material.set_shader_parameter("energy", state.sky_energy)
		sky_material.set_shader_parameter("sun_disk", state.get("sun_disk", 1.0))
		sky_material.set_shader_parameter("moon", state.get("moon", 0.0))
		sky_material.set_shader_parameter("moon_direction", toward(float(state.get("moon_elevation", 20.0)), float(state.get("moon_yaw", -150.0))))
		sky_material.set_shader_parameter("star_turn", state.get("star_turn", 0.0))
		sky_material.set_shader_parameter("cloud_drift", state.get("cloud_drift", 0.0))
		sky_material.set_shader_parameter("octaves", state.get("cloud_octaves", 5))

# Direction de la caméra vers un astre.
static func toward(elevation: float, yaw: float) -> Vector3:
	return Basis.from_euler(Vector3(deg_to_rad(-elevation), deg_to_rad(yaw), 0.0)).z

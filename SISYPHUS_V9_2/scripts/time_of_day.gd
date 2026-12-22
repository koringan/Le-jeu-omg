extends RefCounted

# V15.28 — DA « Une journée d'Hellade » : l'heure avance avec l'altitude.
# Une seule table pilote le soleil, le ciel, la brume et l'exposition.
# Les zones durent 500 m ; la lumière glisse vers la zone suivante sur les
# 50 derniers mètres (BLEND_M) pour éviter les sauts de couleur.

const ZONE_LENGTH := 500.0
const BLEND_M := 50.0

# Une entrée par zone. Angles en degrés : sun_elevation au-dessus de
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

# V15.47 — Lot 9 : la nuit de la chute et l'aube du recommencement. Ces deux
# heures ne dépendent pas de l'altitude : divine_light.gd les mélange par-dessus
# l'heure de la zone selon la phase (chute, redescente, reprise).
# Nuit : aucun soleil. La lumière directionnelle devient une lune froide et
# basse, le ciel se remplit d'étoiles ; le rocher reçoit seul un rai de lune.
const NIGHT := {
	"sun_elevation": 32.0, "sun_yaw": -150.0, "sun_color": Color("a9b8e0"), "sun_energy": 0.32,
	"fill_color": Color("5a6a96"), "fill_energy": 0.18,
	"ambient_color": Color("5a6688"), "ambient_energy": 0.42, "sky_contribution": 0.35,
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

# Position dans la table (0 = zone 0 pure, 1,5 = mi-chemin entre zones 1 et 2).
static func position_for_distance(distance_m: float) -> float:
	var d := maxf(distance_m, 0.0)
	var zone := floorf(d / ZONE_LENGTH)
	if zone >= float(KEYS.size() - 1):
		return float(KEYS.size() - 1)
	var into := d - zone * ZONE_LENGTH
	var blend := smoothstep(ZONE_LENGTH - BLEND_M, ZONE_LENGTH, into)
	return zone + blend

# V15.54 — L'heure de la montée en cours (DA : « après-midi doré en bas,
# crépuscule au sommet »). Chaque montée traverse la journée : 16 h au pied,
# 18 h, coucher, puis l'heure bleue en approchant du sommet. Les quatre heures
# occupent chacune un quart de la montée et se fondent sur les derniers
# CLIMB_BLEND de chaque quart. Le décor (biome) suit toujours le record.
const CLIMB_BLEND := 0.08

static func position_for_climb(climb_m: float, summit_m: float) -> float:
	if summit_m <= 0.0:
		return 0.0
	var hours := float(KEYS.size())
	var f := clampf(climb_m / summit_m, 0.0, 1.0) * hours
	var hour := floorf(f)
	if hour >= hours - 1.0:
		return hours - 1.0
	return hour + smoothstep(1.0 - CLIMB_BLEND * hours, 1.0, f - hour)

static func sample(position: float) -> Dictionary:
	var p := clampf(position, 0.0, float(KEYS.size() - 1))
	var i := int(floorf(p))
	var j := mini(i + 1, KEYS.size() - 1)
	var t := p - float(i)
	var a: Dictionary = KEYS[i]
	var b: Dictionary = KEYS[j]
	var out := {}
	for key in a.keys():
		var va = a[key]
		var vb = b[key]
		if va is Color:
			out[key] = (va as Color).lerp(vb, t)
		else:
			out[key] = lerpf(float(va), float(vb), t)
	return out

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

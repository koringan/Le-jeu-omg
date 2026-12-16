extends RefCounted

# V15.22 — Végétation procédurale : oliviers noueux, cyprès, arbres brûlés,
# arbustes et touffes d'herbes sèches, en cartes de feuillage découpées
# (textures générées par tools/generate_foliage_textures.py) et écorce photo
# (ambientCG Bark015, CC0). Chaque maillage a deux surfaces : écorce puis feuilles.

const FOLIAGE_SHADER := preload("res://shaders/foliage.gdshader")
const LEAF_TEXTURE := preload("res://assets/textures/foliage_olive_leaves.png")
const GRASS_TEXTURE := preload("res://assets/textures/foliage_grass_tuft.png")
const BARK_ALBEDO := preload("res://assets/textures/Bark015_1K-JPG_Color.jpg")
const BARK_NORMAL := preload("res://assets/textures/Bark015_1K-JPG_NormalGL.jpg")

# Teintes par biome : feuilles, herbes, écorce, densité d'herbe.
const BIOME_FOLIAGE := [
# V15.32 (DA, lot 5) : oliviers gris-vert argenté, buissons (lentisques) vert
# sombre, herbes dorées mêlées de touffes plus vertes (couleur par instance).
	{"leaf": Color(0.8, 0.78, 0.72), "shrub": Color(0.5, 0.6, 0.38), "grass": Color(0.95, 0.84, 0.58), "bark": Color(0.72, 0.66, 0.6), "grass_density": 1.0, "tree": "olive"},
	{"leaf": Color(0.5, 0.6, 0.42), "shrub": Color(0.42, 0.52, 0.34), "grass": Color(0.8, 0.77, 0.5), "bark": Color(0.55, 0.5, 0.44), "grass_density": 1.0, "tree": "cypress"},
	{"leaf": Color(0.4, 0.33, 0.27), "shrub": Color(0.38, 0.31, 0.26), "grass": Color(0.36, 0.29, 0.24), "bark": Color(0.28, 0.24, 0.23), "grass_density": 0.25, "tree": "burnt"},
	{"leaf": Color(0.7, 0.78, 0.76), "shrub": Color(0.58, 0.66, 0.6), "grass": Color(0.82, 0.84, 0.82), "bark": Color(0.66, 0.66, 0.68), "grass_density": 0.5, "tree": "olive_sparse"}
]

static func palette(zone: int) -> Dictionary:
	return BIOME_FOLIAGE[clampi(zone, 0, BIOME_FOLIAGE.size() - 1)]

static func leaf_material(zone: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FOLIAGE_SHADER
	m.set_shader_parameter("albedo_tex", LEAF_TEXTURE)
	m.set_shader_parameter("tint", palette(zone).leaf)
	m.set_shader_parameter("wind_strength", 0.07)
	m.set_shader_parameter("sway_height", 4.0)
	return m

static func shrub_material(zone: int) -> ShaderMaterial:
	var m := leaf_material(zone)
	m.set_shader_parameter("tint", palette(zone).shrub)
	m.set_shader_parameter("wind_strength", 0.04)
	m.set_shader_parameter("sway_height", 1.2)
	return m

static func grass_material(zone: int) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FOLIAGE_SHADER
	m.set_shader_parameter("albedo_tex", GRASS_TEXTURE)
	m.set_shader_parameter("tint", palette(zone).grass)
	m.set_shader_parameter("wind_strength", 0.09)
	m.set_shader_parameter("sway_height", 0.8)
	m.set_shader_parameter("up_normals", 1.0)
	m.set_shader_parameter("alpha_cut", 0.4)
	return m

static func bark_material(zone: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = BARK_ALBEDO
	m.albedo_color = palette(zone).bark
	m.normal_enabled = true
	m.normal_texture = BARK_NORMAL
	m.roughness = 0.95
	return m

# --- Construction des maillages -------------------------------------------

static func build_tree(zone: int, tree_seed: int) -> ArrayMesh:
	var kind: String = palette(zone).tree
	var rng := RandomNumberGenerator.new()
	rng.seed = tree_seed
	var bark := SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	if kind == "cypress":
		_tube(bark, [Vector3.ZERO, Vector3(0.02, 0.5, 0.0), Vector3(0.0, 1.0, 0.03)], [0.2, 0.16, 0.12], 7)
		var height := rng.randf_range(5.0, 6.5)
		var layers := 9
		for k in range(layers):
			var t := float(k) / float(layers - 1)
			var radius := lerpf(0.95, 0.18, pow(t, 1.3)) * rng.randf_range(0.9, 1.1)
			var y := 0.7 + t * (height - 1.0)
			_clump(leaves, Vector3(rng.randf_range(-0.05, 0.05), y, rng.randf_range(-0.05, 0.05)), radius, 1.25, rng, false)
	else:
		# Tronc noueux penché, puis charpentières ouvertes en coupe.
		var lean := Vector3(rng.randf_range(-0.35, 0.35), 1.0, rng.randf_range(-0.35, 0.35)).normalized()
		var trunk_height := rng.randf_range(1.3, 1.9)
		var trunk_points: Array = []
		var trunk_radii: Array = []
		for i in range(5):
			var t := float(i) / 4.0
			var wobble := Vector3(sin(t * 5.1 + float(tree_seed)) * 0.12, 0.0, cos(t * 4.3 + float(tree_seed)) * 0.1)
			trunk_points.append(lean * trunk_height * t + wobble * t)
			trunk_radii.append(lerpf(0.3, 0.17, t))
		_tube(bark, trunk_points, trunk_radii, 8)
		var top: Vector3 = trunk_points[4]
		var branch_count := rng.randi_range(3, 4)
		for b in range(branch_count):
			var angle := TAU * float(b) / float(branch_count) + rng.randf_range(-0.4, 0.4)
			var out := Vector3(cos(angle), 0.0, sin(angle))
			var length := rng.randf_range(1.3, 2.1)
			var points: Array = [top - lean * 0.15]
			var radii: Array = [0.15]
			for i in range(1, 4):
				var t := float(i) / 3.0
				points.append(top + out * length * t * 0.85 + Vector3(0.0, length * (0.35 * t + 0.25 * t * t), 0.0))
				radii.append(lerpf(0.13, 0.04, t))
			_tube(bark, points, radii, 6)
			if kind == "burnt":
				continue
			var sparse := kind == "olive_sparse"
			_clump(leaves, points[3] + Vector3(0.0, 0.25, 0.0), rng.randf_range(1.0, 1.4) * (0.75 if sparse else 1.0), 0.95, rng, true)
			if not sparse:
				_clump(leaves, points[2] + Vector3(0.0, 0.35, 0.0), rng.randf_range(0.8, 1.1), 0.95, rng, true)
				_clump(leaves, points[3] + out * 0.4 + Vector3(0.0, -0.1, 0.0), rng.randf_range(0.6, 0.85), 0.95, rng, false)
		if kind != "burnt" and kind != "olive_sparse":
			_clump(leaves, top + Vector3(0.0, 1.0, 0.0), rng.randf_range(1.1, 1.4), 0.95, rng, true)
	bark.index()
	bark.generate_normals()
	bark.generate_tangents()
	var mesh := bark.commit()
	if kind != "burnt":
		leaves.index()
		leaves.commit(mesh)
	return mesh

static func build_shrub(rng_seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(3):
		var a := TAU * float(i) / 3.0
		_clump(leaves, Vector3(cos(a) * 0.35, 0.45 + rng.randf_range(-0.1, 0.15), sin(a) * 0.3), rng.randf_range(0.45, 0.65), 0.8, rng, true)
	leaves.index()
	return leaves.commit()

# V15.32 : touffe évasée. Deux cartes verticales au centre et cinq cartes
# penchées vers l'extérieur : vue de haut (caméra plongeante), la touffe couvre
# le sol au lieu de se réduire à quelques traits.
static func build_grass_tuft() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(2):
		var a := PI * 0.5 * float(i) + 0.4
		var dir := Vector3(cos(a), 0.0, sin(a)) * 0.42
		_quad(st, -dir, dir, Vector3(0.0, 0.95, 0.0), Vector3.UP)
	for i in range(5):
		var a := TAU * float(i) / 5.0 + 0.3 * sin(float(i) * 2.7)
		var out := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-out.z, 0.0, out.x) * 0.3
		var tilt := 0.55 + 0.12 * float(i % 2)
		var up := (out * sin(tilt) + Vector3.UP * cos(tilt)) * 0.8
		_quad(st, out * 0.08 - side, out * 0.08 + side, up, Vector3.UP)
	st.index()
	return st.commit()

# Bouquet de feuilles : cartes croisées autour d'un centre (deux verticales et
# une inclinée), chacune avec la texture de bouquet entière.
static func _clump(st: SurfaceTool, center: Vector3, radius: float, flatten: float, rng: RandomNumberGenerator, with_flat: bool) -> void:
	var yaw := rng.randf_range(0.0, PI)
	for i in range(2):
		var a := yaw + PI * 0.5 * float(i)
		var right := Vector3(cos(a), 0.0, sin(a)) * radius
		var up := Vector3(0.0, radius * flatten, 0.0)
		_quad(st, center - right - up, center + right - up, up * 2.0, Vector3(-sin(a), 0.3, cos(a)).normalized())
	if with_flat:
		var a2 := yaw + 0.7
		var r1 := Vector3(cos(a2), 0.12, sin(a2)) * radius
		var r2 := Vector3(-sin(a2), -0.12, cos(a2)) * radius
		var bl := center - r1 - r2
		_quad_corners(st, bl, center + r1 - r2, center + r1 + r2, center - r1 + r2, Vector3.UP)

static func _quad(st: SurfaceTool, bottom_left: Vector3, bottom_right: Vector3, up: Vector3, normal: Vector3) -> void:
	_quad_corners(st, bottom_left, bottom_right, bottom_right + up, bottom_left + up, normal)

static func _quad_corners(st: SurfaceTool, bl: Vector3, br: Vector3, tr: Vector3, tl: Vector3, normal: Vector3) -> void:
	var corners := [[bl, Vector2(0.0, 1.0)], [br, Vector2(1.0, 1.0)], [tr, Vector2(1.0, 0.0)], [bl, Vector2(0.0, 1.0)], [tr, Vector2(1.0, 0.0)], [tl, Vector2(0.0, 0.0)]]
	for c in corners:
		st.set_normal(normal)
		st.set_uv(c[1])
		st.add_vertex(c[0])

# Tube lissé le long d'une polyligne (écorce), UV continues sur la longueur.
static func _tube(st: SurfaceTool, points: Array, radii: Array, sides: int) -> void:
	var rings: Array = []
	var v := 0.0
	for i in range(points.size()):
		var p: Vector3 = points[i]
		var prev: Vector3 = points[maxi(i - 1, 0)]
		var next: Vector3 = points[mini(i + 1, points.size() - 1)]
		var tangent := (next - prev).normalized()
		var helper := Vector3.FORWARD if absf(tangent.dot(Vector3.UP)) > 0.9 else Vector3.UP
		var n := tangent.cross(helper).normalized()
		var b := tangent.cross(n).normalized()
		if i > 0:
			v += p.distance_to(points[i - 1]) * 0.8
		var ring: Array = []
		for j in range(sides + 1):
			var a := TAU * float(j) / float(sides)
			ring.append([p + (n * cos(a) + b * sin(a)) * float(radii[i]), Vector2(float(j) / float(sides), v)])
		rings.append(ring)
	for i in range(rings.size() - 1):
		for j in range(sides):
			var a0: Array = rings[i][j]
			var a1: Array = rings[i][j + 1]
			var b0: Array = rings[i + 1][j]
			var b1: Array = rings[i + 1][j + 1]
			for c in [a0, b0, b1, a0, b1, a1]:
				st.set_uv(c[1])
				st.add_vertex(c[0])

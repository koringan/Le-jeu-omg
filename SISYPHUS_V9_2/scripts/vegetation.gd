extends RefCounted

# Végétation procédurale : oliviers noueux, cyprès, arbres brûlés, lentisques,
# herbes sèches et fleurs sauvages. Les textures sont des planches de rameaux
# (tools/generate_foliage_textures.py) ; l'écorce est une photo (ambientCG Bark015, CC0).
# Un feuillage est une coquille de rameaux couchés sur le volume de la couronne :
# les normales suivent ce volume (ombrage rond, sans facettes de cartes) et la
# couleur de sommet assombrit l'intérieur. Maillage : écorce puis feuilles.

const FOLIAGE_SHADER := preload("res://shaders/foliage.gdshader")
const LEAF_TEXTURE := preload("res://assets/textures/foliage_olive_leaves.png")
const GRASS_TEXTURE := preload("res://assets/textures/foliage_grass_tuft.png")
const BARK_ALBEDO := preload("res://assets/textures/Bark015_1K-JPG_Color.jpg")
const BARK_NORMAL := preload("res://assets/textures/Bark015_1K-JPG_NormalGL.jpg")

# Teintes par biome (les planches portent déjà la couleur des plantes) : feuilles,
# buissons, herbes, écorce, part de touffes fleuries.
const BIOME_FOLIAGE := [
	{"leaf": Color(1.0, 0.98, 0.94), "shrub": Color(1.0, 0.98, 0.92), "grass": Color(0.86, 0.82, 0.7), "bark": Color(0.72, 0.66, 0.6), "grass_density": 1.0, "flowers": 0.2, "tree": "olive"},
	{"leaf": Color(1.0, 0.98, 0.9), "shrub": Color(1.0, 0.96, 0.86), "grass": Color(0.84, 0.77, 0.62), "bark": Color(0.55, 0.5, 0.44), "grass_density": 1.0, "flowers": 0.13, "tree": "cypress"},
	{"leaf": Color(0.62, 0.5, 0.42), "shrub": Color(0.62, 0.48, 0.4), "grass": Color(0.42, 0.35, 0.3), "bark": Color(0.28, 0.24, 0.23), "grass_density": 0.25, "flowers": 0.0, "tree": "burnt"},
	{"leaf": Color(0.95, 1.0, 1.02), "shrub": Color(0.92, 0.95, 0.94), "grass": Color(0.86, 0.84, 0.76), "bark": Color(0.66, 0.66, 0.68), "grass_density": 0.5, "flowers": 0.1, "tree": "olive_sparse"}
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
	m.set_shader_parameter("meadow", 1.0)
	m.set_shader_parameter("flower_share", palette(zone).flowers)
	m.set_shader_parameter("alpha_cut", 0.4)
	return m

static func turf_material(zone: int) -> ShaderMaterial:
	var m := grass_material(zone)
	m.set_shader_parameter("wind_strength", 0.05)
	m.set_shader_parameter("sway_height", 0.45)
	m.set_shader_parameter("flower_share", float(palette(zone).flowers) * 0.6)
	return m

static func bark_material(zone: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = BARK_ALBEDO
	m.albedo_color = palette(zone).bark
	m.normal_enabled = true
	m.normal_texture = BARK_NORMAL
	m.roughness = 0.95
	return m

# Cases de la planche de rameaux (2 × 2) : tiges en bas, pointes en haut.
const SPRIG_OLIVE := [Vector2i(0, 0), Vector2i(1, 0)]
const SPRIG_CYPRESS := [Vector2i(0, 1)]
const SPRIG_LENTISK := [Vector2i(1, 1)]

# --- Construction des maillages -------------------------------------------

# Tampons d'un feuillage : quatre sommets et deux triangles par rameau.
class Sprigs:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()

	# foot : attache ; up : pousse (longueur comprise) ; side : demi-largeur.
	func add(foot: Vector3, up: Vector3, side: Vector3, normal_foot: Vector3, normal_tip: Vector3, light_foot: float, light_tip: float, cell: Vector2i) -> void:
		var first := vertices.size()
		var uv := Vector2(cell) * 0.5
		vertices.append_array([foot - side, foot + side, foot + side + up, foot - side + up])
		normals.append_array([normal_foot, normal_foot, normal_tip, normal_tip])
		var low := Color(light_foot, light_foot, light_foot)
		var high := Color(light_tip, light_tip, light_tip)
		colors.append_array([low, low, high, high])
		uvs.append_array([uv + Vector2(0.0, 0.5), uv + Vector2(0.5, 0.5), uv + Vector2(0.5, 0.0), uv])
		indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])

	func commit(mesh: ArrayMesh) -> void:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = vertices
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_INDEX] = indices
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

static func build_tree(zone: int, tree_seed: int) -> ArrayMesh:
	var kind: String = palette(zone).tree
	var rng := RandomNumberGenerator.new()
	rng.seed = tree_seed
	var bark := SurfaceTool.new()
	bark.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaves := Sprigs.new()
	if kind == "cypress":
		_build_cypress(bark, leaves, rng)
	else:
		_build_olive(bark, leaves, rng, kind)
	bark.index()
	bark.generate_normals()
	bark.generate_tangents()
	var mesh := bark.commit()
	if not leaves.vertices.is_empty():
		leaves.commit(mesh)
	return mesh

# Olivier : tronc trapu, évasé au pied et vrillé, charpentières en coupe, puis des
# houppes de rameaux qui se chevauchent en laissant des trous de ciel.
static func _build_olive(bark: SurfaceTool, leaves: Sprigs, rng: RandomNumberGenerator, kind: String) -> void:
	var lean := Vector3(rng.randf_range(-0.35, 0.35), 1.0, rng.randf_range(-0.35, 0.35)).normalized()
	var trunk_height := rng.randf_range(1.3, 1.8)
	var twist := rng.randf_range(0.0, TAU)
	# Deux brins soudés : la section n'est jamais un cylindre.
	for strand in range(2):
		var points: Array = []
		var radii: Array = []
		for i in range(7):
			var t := float(i) / 6.0
			var a := twist + PI * float(strand) + t * 2.6
			var offset := Vector3(cos(a), 0.0, sin(a)) * lerpf(0.17, 0.05, t)
			var wobble := Vector3(sin(t * 5.1 + twist) * 0.1, 0.0, cos(t * 4.3 + twist) * 0.09) * t
			points.append(lean * trunk_height * t + offset + wobble - Vector3(0.0, 0.12 * (1.0 - t), 0.0))
			radii.append(lerpf(0.23, 0.15, t) + 0.2 * pow(1.0 - t, 5.0) + 0.02 * sin(t * 17.0 + twist))
		_tube(bark, points, radii, 8)
	var top := lean * trunk_height + Vector3(sin(5.1 + twist) * 0.1, 0.0, cos(4.3 + twist) * 0.09)
	var crown := top + Vector3(0.0, 1.0, 0.0)
	var sparse := kind == "olive_sparse"
	var branch_count := rng.randi_range(4, 5)
	for b in range(branch_count):
		var angle := TAU * float(b) / float(branch_count) + rng.randf_range(-0.4, 0.4)
		var out := Vector3(cos(angle), 0.0, sin(angle))
		var length := rng.randf_range(1.3, 2.0)
		var points: Array = [top - lean * 0.15]
		var radii: Array = [0.13]
		for i in range(1, 5):
			var t := float(i) / 4.0
			var crook := Vector3(-out.z, 0.0, out.x) * sin(t * 4.0 + angle) * 0.14
			points.append(top + out * length * t * 0.85 + crook + Vector3(0.0, length * (0.3 * t + 0.32 * t * t), 0.0))
			radii.append(lerpf(0.115, 0.03, t))
		_tube(bark, points, radii, 6)
		if kind == "burnt":
			# Moignons de rameaux calcinés.
			for fork in range(2):
				var from: Vector3 = points[2 + fork]
				var dir := (out * rng.randf_range(0.2, 0.7) + Vector3(rng.randf_range(-0.7, 0.7), 0.8, rng.randf_range(-0.7, 0.7))).normalized()
				_tube(bark, [from, from + dir * 0.4, from + dir * 0.75 + Vector3(0.0, 0.12, 0.0)], [0.045, 0.028, 0.008], 5)
			continue
		var tip: Vector3 = points[4]
		_foliage_clump(leaves, tip + Vector3(0.0, 0.2, 0.0), Vector3(1.0, 0.72, 1.0) * rng.randf_range(0.95, 1.2) * (0.75 if sparse else 1.0), 13 if sparse else 22, crown, rng, SPRIG_OLIVE)
		if not sparse:
			_foliage_clump(leaves, points[2] + Vector3(0.0, 0.62, 0.0), Vector3(1.0, 0.75, 1.0) * rng.randf_range(0.75, 0.95), 15, crown, rng, SPRIG_OLIVE)
	if kind == "olive":
		_foliage_clump(leaves, top + Vector3(0.0, 1.35, 0.0), Vector3(1.3, 0.95, 1.3), 26, crown, rng, SPRIG_OLIVE)

# Houppe : rameaux répartis sur un ellipsoïde (spirale de Fibonacci). Deux sur trois
# sont couchés le long de la surface, le troisième pointe vers l'extérieur et
# casse la silhouette.
static func _foliage_clump(leaves: Sprigs, center: Vector3, radii: Vector3, count: int, crown: Vector3, rng: RandomNumberGenerator, cells: Array) -> void:
	var spin := rng.randf_range(0.0, TAU)
	for i in range(count):
		var y := 1.0 - 1.55 * (float(i) + 0.5) / float(count)
		var ring := sqrt(maxf(0.0, 1.0 - y * y))
		var a := spin + float(i) * 2.399963
		var out := Vector3(cos(a) * ring, y, sin(a) * ring)
		var tangent := out.cross(Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(0.2, 1.0), rng.randf_range(-1.0, 1.0))).normalized()
		var size := rng.randf_range(0.85, 1.15) * radii.x
		var grow: Vector3
		var foot: Vector3
		if i % 3 == 2:
			grow = (out + tangent * 0.35 + Vector3(0.0, 0.25, 0.0)).normalized()
			foot = center + out * radii * 0.3
		else:
			grow = (tangent + out * 0.4 + Vector3(0.0, 0.25, 0.0)).normalized()
			foot = center + out * radii * 0.72 - grow * size * 0.45
		var side := grow.cross(out + tangent * 0.2).normalized() * size * 0.55
		var tip := foot + grow * size
		var normal := (out + (center - crown) * 0.35 + Vector3(0.0, 0.3, 0.0)).normalized()
		# Dessous et cœur dans l'ombre de la couronne.
		var light := clampf(0.74 + 0.3 * out.y, 0.42, 1.0)
		leaves.add(foot, tip - foot, side, normal, normal, light * 0.68, light, cells[rng.randi_range(0, cells.size() - 1)])

# Cyprès : flamme serrée de rameaux dressés, plus large au tiers bas.
static func _build_cypress(bark: SurfaceTool, leaves: Sprigs, rng: RandomNumberGenerator) -> void:
	_tube(bark, [Vector3(0.0, -0.1, 0.0), Vector3(0.02, 0.5, 0.0), Vector3(0.0, 1.2, 0.03)], [0.2, 0.14, 0.1], 7)
	var height := rng.randf_range(5.4, 7.0)
	var rows := 13
	for row in range(rows):
		var t := float(row) / float(rows - 1)
		var profile := 0.7 * pow(sin(PI * pow(lerpf(0.1, 0.97, t), 0.62)), 0.8)
		var y := 0.3 + t * (height - 1.35)
		var count := 7 if t < 0.75 else 4
		for i in range(count):
			var a := TAU * (float(i) + 0.5 * float(row % 2)) / float(count) + rng.randf_range(-0.2, 0.2)
			var out := Vector3(cos(a), 0.0, sin(a))
			var length := rng.randf_range(1.15, 1.5) * lerpf(1.0, 0.8, t)
			var foot := out * profile * 0.85 + Vector3(0.0, y - 0.25 + rng.randf_range(-0.15, 0.15), 0.0)
			var grow := (Vector3.UP + out * lerpf(0.16, -0.1, t)).normalized() * length
			var side := Vector3(-out.z, 0.0, out.x).rotated(Vector3.UP, rng.randf_range(-0.4, 0.4)) * (0.3 + 0.34 * profile)
			var normal := (out + Vector3(0.0, 0.3 + 0.5 * t, 0.0)).normalized()
			leaves.add(foot, grow, side, normal, normal, 0.72, 1.0, SPRIG_CYPRESS[0])
	# Cœur sombre : pas de jour à travers la flamme.
	for i in range(3):
		var a := PI * float(i) / 3.0
		for level in range(3):
			leaves.add(Vector3(0.0, 0.4 + float(level) * height * 0.26, 0.0), Vector3(0.0, height * 0.32, 0.0), Vector3(cos(a), 0.0, sin(a)) * 0.42, Vector3.UP, Vector3.UP, 0.4, 0.5, SPRIG_CYPRESS[0])

# Lentisque : coussin bas et rond, fait de rameaux qui partent tous du pied.
static func build_shrub(rng_seed: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = rng_seed
	var leaves := Sprigs.new()
	for lump in range(3):
		var a := TAU * float(lump) / 3.0 + rng.randf_range(-0.3, 0.3)
		var center := Vector3(cos(a) * 0.36, 0.0, sin(a) * 0.32)
		var size := rng.randf_range(0.72, 0.98)
		for i in range(13):
			var angle := float(i) * 2.399963 + a
			# Du sommet (0) vers les bords (1).
			var spread := sqrt((float(i) + 0.5) / 13.0)
			var out := Vector3(cos(angle), 0.0, sin(angle))
			var grow := (Vector3.UP * lerpf(1.0, 0.42, spread) + out * spread).normalized()
			var foot := center + out * spread * size * 0.3 + Vector3(0.0, -0.05, 0.0)
			var side := grow.cross(out.rotated(Vector3.UP, PI * 0.5 + rng.randf_range(-0.7, 0.7))).normalized()
			side = side.lerp(Vector3(-out.z, 0.0, out.x), 0.75).normalized() * size * 0.42
			var normal := (grow + (center * 0.6) + Vector3(0.0, 0.25, 0.0)).normalized()
			leaves.add(foot, grow * size * rng.randf_range(0.8, 1.05), side, normal, normal, 0.55, 1.0, SPRIG_LENTISK[0])
	var mesh := ArrayMesh.new()
	leaves.commit(mesh)
	return mesh

# Touffe évasée : trois cartes dressées et quatre penchées vers l'extérieur, qui
# couvrent le sol sous la caméra plongeante. Les UV vont de 0 à 1 : le shader
# choisit la case (herbe ou fleur) selon la position de la touffe.
static func build_grass_tuft() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(3):
		var a := PI * float(i) / 3.0 + 0.4
		var dir := Vector3(cos(a), 0.0, sin(a)) * 0.46
		_quad(st, -dir, dir, Vector3(0.0, 0.82, 0.0), Vector3.UP)
	for i in range(4):
		var a := TAU * float(i) / 4.0 + 0.3 * sin(float(i) * 2.7)
		var out := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-out.z, 0.0, out.x) * 0.42
		var tilt := 0.6 + 0.14 * float(i % 2)
		var up := (out * sin(tilt) + Vector3.UP * cos(tilt)) * 0.74
		_quad(st, out * 0.06 - side, out * 0.06 + side, up, Vector3.UP)
	st.index()
	return st.commit()

# Herbe rase (scripts/meadow.gd) : trois cartes très penchées, larges et basses.
static func build_turf() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(3):
		var a := TAU * float(i) / 3.0
		var out := Vector3(cos(a), 0.0, sin(a))
		var side := Vector3(-out.z, 0.0, out.x) * 0.46
		var up := (out * 0.62 + Vector3.UP * 0.78) * 0.46
		_quad(st, -out * 0.12 - side, -out * 0.12 + side, up, Vector3.UP)
	st.index()
	return st.commit()

static func _quad(st: SurfaceTool, bottom_left: Vector3, bottom_right: Vector3, up: Vector3, normal: Vector3) -> void:
	var corners := [[bottom_left, Vector2(0.0, 1.0)], [bottom_right, Vector2(1.0, 1.0)], [bottom_right + up, Vector2(1.0, 0.0)], [bottom_left, Vector2(0.0, 1.0)], [bottom_right + up, Vector2(1.0, 0.0)], [bottom_left + up, Vector2(0.0, 0.0)]]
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

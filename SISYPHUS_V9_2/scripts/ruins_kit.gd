extends RefCounted

# V15.30 — DA « Une journée d'Hellade », lots 3 et 7 : kit de pierre taillée.
# Remplace les primitives Godot nues (boîtes, cylindres, cônes) par des pièces
# usées : blocs aux arêtes arrondies et irrégulières, fûts cannelés avec
# entasis, tambours, obélisques à arêtes adoucies, stèles, vasques.
# Les maillages sont mis en cache par dimensions : un même bloc sert à tous les
# murets d'une zone. Pas d'UV utiles : les matériaux de pierre sont projetés en
# coordonnées monde (triplanaire).

static var _cache: Dictionary = {}

static func clear_cache() -> void:
	_cache.clear()

static func _key(parts: Array) -> String:
	var out := PackedStringArray()
	for p in parts:
		out.append(("%.3f" % p) if (p is float) else str(p))
	return "|".join(out)

static func _hash3(p: Vector3, seed: float) -> float:
	var h := sin(p.x * 12.9898 + p.y * 78.233 + p.z * 37.719 + seed * 4.1) * 43758.5453
	return h - floorf(h)

# Bloc taillé : boîte subdivisée projetée sur une boîte arrondie (rayon
# `bevel`), puis légèrement cabossée. `wear` ∈ [0, 1] règle l'usure.
static func block(size: Vector3, wear: float = 0.5, seed: int = 0) -> ArrayMesh:
	var key := _key(["block", size.x, size.y, size.z, wear, seed])
	if _cache.has(key):
		return _cache[key]
	var half := size * 0.5
	var bevel := minf(minf(size.x, size.y), size.z) * lerpf(0.12, 0.32, wear)
	var inner := half - Vector3.ONE * bevel
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var divisions := 4
	# Six faces : (normale, axe u, axe v).
	var faces := [
		[Vector3.RIGHT, Vector3.BACK, Vector3.UP], [Vector3.LEFT, Vector3.FORWARD, Vector3.UP],
		[Vector3.UP, Vector3.RIGHT, Vector3.BACK], [Vector3.DOWN, Vector3.RIGHT, Vector3.FORWARD],
		[Vector3.BACK, Vector3.LEFT, Vector3.UP], [Vector3.FORWARD, Vector3.RIGHT, Vector3.UP],
	]
	var amp := minf(minf(size.x, size.y), size.z) * 0.06 * wear
	for face in faces:
		var n: Vector3 = face[0]
		var u: Vector3 = face[1]
		var v: Vector3 = face[2]
		var grid: Array = []
		for i in range(divisions + 1):
			var row: Array = []
			for j in range(divisions + 1):
				var fu := float(i) / float(divisions) * 2.0 - 1.0
				var fv := float(j) / float(divisions) * 2.0 - 1.0
				var p := (n + u * fu + v * fv) * half
				var c := p.clamp(-inner, inner)
				var d := p - c
				if d.length() > 0.0001:
					p = c + d.normalized() * bevel
				# Usure : creux et bosses doux, plus marqués près des arêtes.
				var edge := clampf(d.length() / maxf(bevel, 0.001), 0.0, 1.0)
				p += (p - c).normalized() * (_hash3(p.snapped(Vector3.ONE * 0.001), float(seed)) - 0.5) * amp * (0.4 + edge)
				row.append(p)
			grid.append(row)
		for i in range(divisions):
			for j in range(divisions):
				var a: Vector3 = grid[i][j]
				var b: Vector3 = grid[i + 1][j]
				var c2: Vector3 = grid[i + 1][j + 1]
				var d2: Vector3 = grid[i][j + 1]
				for q in [a, b, c2, a, c2, d2]:
					st.set_uv(Vector2(q.x + q.z, q.y))
					st.add_vertex(q)
	st.index()
	st.generate_normals()
	var mesh := st.commit()
	_cache[key] = mesh
	return mesh

# Section de fût : `profile(angle) -> facteur de rayon`.
static func _loft(rings: Array, sides: int, section: Callable, cap_bottom: bool, cap_top: bool) -> ArrayMesh:
	# rings : [[y, rayon_x, rayon_z, décalage Vector2], …] de bas en haut.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid: Array = []
	for ring in rings:
		var row: Array = []
		var offset: Vector2 = ring[3] if ring.size() > 3 else Vector2.ZERO
		for j in range(sides + 1):
			var a := TAU * float(j % sides) / float(sides)
			var k: float = section.call(a)
			row.append(Vector3(cos(a) * float(ring[1]) * k + offset.x, float(ring[0]), sin(a) * float(ring[2]) * k + offset.y))
		grid.append(row)
	for i in range(grid.size() - 1):
		for j in range(sides):
			var a0: Vector3 = grid[i][j]
			var a1: Vector3 = grid[i][j + 1]
			var b0: Vector3 = grid[i + 1][j]
			var b1: Vector3 = grid[i + 1][j + 1]
			for q in [a0, b1, b0, a0, a1, b1]:
				st.set_uv(Vector2(float(j) / float(sides), q.y))
				st.add_vertex(q)
	for cap in [[0, cap_bottom, -1.0], [grid.size() - 1, cap_top, 1.0]]:
		if not cap[1]:
			continue
		var row: Array = grid[int(cap[0])]
		var center := Vector3.ZERO
		for j in range(sides):
			center += row[j]
		center /= float(sides)
		for j in range(sides):
			var p0: Vector3 = row[j]
			var p1: Vector3 = row[j + 1]
			var tri := [center, p0, p1] if float(cap[2]) > 0.0 else [center, p1, p0]
			for q in tri:
				st.set_uv(Vector2(q.x, q.z))
				st.add_vertex(q)
	st.index()
	st.generate_normals()
	return st.commit()

# Fût cannelé (ordre dorique), entasis, centré sur son milieu comme un CylinderMesh.
# `broken` > 0 : sommet cassé en biseau irrégulier.
static func column(height: float, r_bottom: float, r_top: float, broken: float = 0.0, seed: int = 0) -> ArrayMesh:
	var key := _key(["column", height, r_bottom, r_top, broken, seed])
	if _cache.has(key):
		return _cache[key]
	var flutes := 20
	var rings: Array = []
	var steps := 10
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var r := lerpf(r_bottom, r_top, t) * (1.0 + 0.035 * sin(PI * t))
		rings.append([lerpf(-height * 0.5, height * 0.5, t), r, r])
	var section := func(a: float) -> float:
		return 1.0 - 0.045 * pow(absf(cos(a * float(flutes) * 0.5)), 0.6)
	var mesh := _loft(rings, flutes * 3, section, true, broken <= 0.0)
	if broken > 0.0:
		mesh = _break_top(mesh, height, r_top, broken, seed)
	_cache[key] = mesh
	return mesh

# Casse le sommet : les sommets du dernier anneau descendent selon un bruit,
# et un chapeau irrégulier ferme le fût.
static func _break_top(mesh: ArrayMesh, height: float, radius: float, amount: float, seed: int) -> ArrayMesh:
	var arrays := mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var top := height * 0.5
	var drop := minf(radius * 1.6, height * 0.25) * amount
	for i in range(verts.size()):
		var v := verts[i]
		if v.y > top - 0.001:
			var a := atan2(v.z, v.x)
			v.y -= drop * (0.5 + 0.5 * sin(a * 1.0 + float(seed))) + drop * 0.35 * _hash3(Vector3(a, 0.0, 0.0), float(seed))
			verts[i] = v
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	for idx in indices:
		st.add_vertex(verts[idx])
	# Chapeau cassé : éventail autour du centre du bord supérieur.
	var rim: Array[Vector3] = []
	for v in verts:
		if absf(Vector2(v.x, v.z).length() - radius) < radius * 0.2 and v.y > top - drop * 1.4 - 0.001:
			rim.append(v)
	if rim.size() > 3:
		rim.sort_custom(func(p, q): return atan2(p.z, p.x) < atan2(q.z, q.x))
		var center := Vector3(0.0, top - drop * 0.7, 0.0)
		for i in range(rim.size()):
			var p0: Vector3 = rim[i]
			var p1: Vector3 = rim[(i + 1) % rim.size()]
			for q in [center, p0, p1]:
				st.add_vertex(q)
	st.index()
	st.generate_normals()
	return st.commit()

# Tambour de colonne tombé ou socle rond : cylindre court aux arêtes adoucies.
static func drum(height: float, r_bottom: float, r_top: float, fluted: bool = true) -> ArrayMesh:
	var key := _key(["drum", height, r_bottom, r_top, fluted])
	if _cache.has(key):
		return _cache[key]
	var bevel := minf(height * 0.18, minf(r_bottom, r_top) * 0.12)
	var h := height * 0.5
	var rings := [
		[-h, r_bottom - bevel, r_bottom - bevel], [-h + bevel * 0.3, r_bottom - bevel * 0.25, r_bottom - bevel * 0.25],
		[-h + bevel, r_bottom, r_bottom], [h - bevel, r_top, r_top],
		[h - bevel * 0.3, r_top - bevel * 0.25, r_top - bevel * 0.25], [h, r_top - bevel, r_top - bevel],
	]
	var section := func(a: float) -> float:
		return (1.0 - 0.04 * pow(absf(cos(a * 10.0)), 0.6)) if fluted else 1.0
	var mesh := _loft(rings, 60 if fluted else 24, section, true, true)
	_cache[key] = mesh
	return mesh

# Prisme carré effilé aux arêtes adoucies (obélisque, pilier, stèle étroite).
static func square_shaft(height: float, r_bottom: float, r_top: float) -> ArrayMesh:
	var key := _key(["square", height, r_bottom, r_top])
	if _cache.has(key):
		return _cache[key]
	var section := func(a: float) -> float:
		# Superellipse (n = 7) : un carré aux coins arrondis.
		var c := absf(cos(a - PI * 0.25))
		var s := absf(sin(a - PI * 0.25))
		return 1.0 / pow(pow(c, 7.0) + pow(s, 7.0), 1.0 / 7.0) * 0.72
	var rings: Array = []
	for i in range(5):
		var t := float(i) / 4.0
		var r := lerpf(r_bottom, r_top, t)
		rings.append([lerpf(-height * 0.5, height * 0.5, t), r, r])
	var mesh := _loft(rings, 32, section, true, true)
	_cache[key] = mesh
	return mesh

# Stèle votive : dalle à sommet en fronton arrondi.
static func stele(width: float, height: float, depth: float) -> ArrayMesh:
	var key := _key(["stele", width, height, depth])
	if _cache.has(key):
		return _cache[key]
	var rings: Array = []
	for i in range(9):
		var t := float(i) / 8.0
		var w := width * 0.5 * (1.0 - 0.06 * t)
		if t > 0.82:
			w *= sqrt(maxf(0.0, 1.0 - pow((t - 0.82) / 0.18, 2.0))) * 0.9 + 0.1
		rings.append([lerpf(-height * 0.5, height * 0.5, t), w, depth * 0.5])
	var section := func(a: float) -> float:
		var c := absf(cos(a))
		var s := absf(sin(a))
		return 1.0 / pow(pow(c, 6.0) + pow(s, 6.0), 1.0 / 6.0) * 0.98
	var mesh := _loft(rings, 32, section, true, true)
	_cache[key] = mesh
	return mesh

# Vasque de brasero (bronze) : profil évasé, creux visible.
static func bowl(radius_top: float, radius_bottom: float, height: float) -> ArrayMesh:
	var key := _key(["bowl", radius_top, radius_bottom, height])
	if _cache.has(key):
		return _cache[key]
	var h := height * 0.5
	var rings := [
		[-h, radius_bottom * 0.6, radius_bottom * 0.6], [-h + height * 0.15, radius_bottom, radius_bottom],
		[-h + height * 0.55, lerpf(radius_bottom, radius_top, 0.7), lerpf(radius_bottom, radius_top, 0.7)],
		[h, radius_top, radius_top], [h - height * 0.12, radius_top * 0.86, radius_top * 0.86],
		[h - height * 0.5, radius_top * 0.55, radius_top * 0.55],
	]
	var section := func(_a: float) -> float:
		return 1.0
	var mesh := _loft(rings, 24, section, true, true)
	_cache[key] = mesh
	return mesh

# Équivalent taillé d'une primitive Godot, aux mêmes dimensions.
# Renvoie null pour les sphères (à retirer ou à remplacer explicitement).
static func replace_primitive(mesh: Mesh, seed: int = 0) -> Mesh:
	if mesh is BoxMesh:
		var size: Vector3 = (mesh as BoxMesh).size
		return block(size, 0.55, seed % 3)
	if mesh is CylinderMesh:
		var c := mesh as CylinderMesh
		var r_max := maxf(c.top_radius, c.bottom_radius)
		if c.radial_segments <= 4:
			return square_shaft(c.height, c.bottom_radius, c.top_radius)
		if c.top_radius < c.bottom_radius * 0.3:
			# Cône : stèle effilée à arêtes adoucies plutôt qu'un cône lisse.
			return square_shaft(c.height, c.bottom_radius * 0.9, maxf(c.top_radius, c.bottom_radius * 0.22))
		if c.height >= r_max * 2.4:
			return column(c.height, c.bottom_radius, c.top_radius, 0.0, seed)
		return drum(c.height, c.bottom_radius, c.top_radius, c.height > r_max * 0.6)
	if mesh is CapsuleMesh:
		var k := mesh as CapsuleMesh
		return drum(k.height, k.radius, k.radius, false)
	return null

# Flamme vivante : une carte additive tournée vers la caméra (shaders/flame.gdshader).
# Base au point d'origine, la flamme monte de `height`. Le groupe FLAMES sert à
# night_lamps.gd, qui pose des lumières sur les flammes proches la nuit.
const FLAMES := "flammes"

static func flame(width: float, height: float, seed: float = 0.0, intensity: float = 1.5) -> MeshInstance3D:
	var key := "flame:%.3f:%.3f" % [width, height]
	if not _cache.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var h := width * 0.5
		var corners := [[Vector3(-h, 0.0, 0.0), Vector2(0.0, 1.0)], [Vector3(h, 0.0, 0.0), Vector2(1.0, 1.0)],
			[Vector3(h, height, 0.0), Vector2(1.0, 0.0)], [Vector3(-h, height, 0.0), Vector2(0.0, 0.0)]]
		for index in [0, 2, 1, 0, 3, 2]:
			st.set_normal(Vector3.BACK)
			st.set_uv(corners[index][1])
			st.add_vertex(corners[index][0])
		var mesh := st.commit()
		mesh.custom_aabb = AABB(Vector3(-height, 0.0, -height), Vector3(height * 2.0, height, height * 2.0))
		_cache[key] = mesh
	var material := ShaderMaterial.new()
	material.shader = preload("res://shaders/flame.gdshader")
	material.set_shader_parameter("seed", seed)
	material.set_shader_parameter("intensity", intensity)
	var card := MeshInstance3D.new()
	card.name = "FlameCard"
	card.add_to_group(FLAMES)
	card.mesh = _cache[key]
	card.material_override = material
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return card

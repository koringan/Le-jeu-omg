extends RefCounted

# V15.58 (DA « Une journée d'Hellade ») : le rocher de Sisyphe.
# Avant : icosaèdre de 320 facettes aux normales à demi plates, qui se lisait
# comme une boule à facettes et étirait la texture sur ses grands pans.
# Maintenant : sphère géodésique de 5 120 triangles, bosselée par un bruit à
# trois échelles (masses, bosses, fissures) et taillée par quelques plans doux
# (pans usés d'un bloc de calcaire), avec des normales lissées par sommet. La
# texture photo reste en triplanaire objet : elle roule avec le rocher.

const SUBDIVISIONS := 4
const CUT_COUNT := 7

static func build(radius: float, seed: int = 4471) -> ArrayMesh:
	var phi := (1.0 + sqrt(5.0)) * 0.5
	var points: Array[Vector3] = [
		Vector3(-1, phi, 0).normalized(), Vector3(1, phi, 0).normalized(),
		Vector3(-1, -phi, 0).normalized(), Vector3(1, -phi, 0).normalized(),
		Vector3(0, -1, phi).normalized(), Vector3(0, 1, phi).normalized(),
		Vector3(0, -1, -phi).normalized(), Vector3(0, 1, -phi).normalized(),
		Vector3(phi, 0, -1).normalized(), Vector3(phi, 0, 1).normalized(),
		Vector3(-phi, 0, -1).normalized(), Vector3(-phi, 0, 1).normalized()
	]
	var faces: Array[Vector3i] = [
		Vector3i(0, 11, 5), Vector3i(0, 5, 1), Vector3i(0, 1, 7), Vector3i(0, 7, 10), Vector3i(0, 10, 11),
		Vector3i(1, 5, 9), Vector3i(5, 11, 4), Vector3i(11, 10, 2), Vector3i(10, 7, 6), Vector3i(7, 1, 8),
		Vector3i(3, 9, 4), Vector3i(3, 4, 2), Vector3i(3, 2, 6), Vector3i(3, 6, 8), Vector3i(3, 8, 9),
		Vector3i(4, 9, 5), Vector3i(2, 4, 11), Vector3i(6, 2, 10), Vector3i(8, 6, 7), Vector3i(9, 8, 1)
	]
	# Subdivision avec sommets partagés (un milieu d'arête par paire de sommets).
	for _level in range(SUBDIVISIONS):
		var midpoints := {}
		var refined: Array[Vector3i] = []
		for face in faces:
			var ab := _midpoint(points, midpoints, face.x, face.y)
			var bc := _midpoint(points, midpoints, face.y, face.z)
			var ca := _midpoint(points, midpoints, face.z, face.x)
			refined.append(Vector3i(face.x, ab, ca))
			refined.append(Vector3i(face.y, bc, ab))
			refined.append(Vector3i(face.z, ca, bc))
			refined.append(Vector3i(ab, bc, ca))
		faces = refined

	var noise := FastNoiseLite.new()
	noise.seed = seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 1.0
	noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var cuts: Array[Vector3] = []
	for i in range(CUT_COUNT):
		cuts.append(Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-0.7, 1.0), rng.randf_range(-1.0, 1.0)).normalized())
	var cut_depth: Array[float] = []
	for i in range(CUT_COUNT):
		cut_depth.append(rng.randf_range(0.86, 0.93))

	var vertices := PackedVector3Array()
	vertices.resize(points.size())
	for i in range(points.size()):
		vertices[i] = _shape(points[i], radius, noise, cuts, cut_depth)

	# Normales lissées : moyenne des normales des triangles voisins.
	var normals := PackedVector3Array()
	normals.resize(points.size())
	var indices := PackedInt32Array()
	for face in faces:
		var a := face.x
		var b := face.y
		var c := face.z
		# Godot : faces avant dans le sens des aiguilles d'une montre vues de
		# l'extérieur (voir V15.47 : sinon on voit l'intérieur du rocher).
		if (vertices[b] - vertices[a]).cross(vertices[c] - vertices[a]).dot(vertices[a] + vertices[b] + vertices[c]) > 0.0:
			var swap := b
			b = c
			c = swap
		var n := (vertices[c] - vertices[a]).cross(vertices[b] - vertices[a])
		normals[a] += n
		normals[b] += n
		normals[c] += n
		indices.append(a)
		indices.append(b)
		indices.append(c)
	for i in range(normals.size()):
		normals[i] = normals[i].normalized()

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

static func _midpoint(points: Array[Vector3], cache: Dictionary, i: int, j: int) -> int:
	var key := Vector2i(mini(i, j), maxi(i, j))
	if cache.has(key):
		return int(cache[key])
	points.append((points[i] + points[j]).normalized())
	cache[key] = points.size() - 1
	return points.size() - 1

static func _shape(direction: Vector3, radius: float, noise: FastNoiseLite, cuts: Array[Vector3], cut_depth: Array[float]) -> Vector3:
	var d := direction.normalized()
	# Masses, bosses et fissures (bruit 3D sur la sphère unité).
	var mass := noise.get_noise_3dv(d * 1.3) * 0.085
	var bumps := noise.get_noise_3dv(d * 3.7 + Vector3(11.0, 3.0, 7.0)) * 0.032
	var cracks := (1.0 - absf(noise.get_noise_3dv(d * 8.5 + Vector3(5.0, 19.0, 2.0)))) * -0.014
	var r := 1.0 + mass + bumps + cracks - d.y * 0.02
	# Pans usés : chaque plan rogne doucement la sphère au-delà de sa profondeur.
	for i in range(cuts.size()):
		var facing := d.dot(cuts[i])
		if facing <= 0.2:
			continue
		var limit := cut_depth[i] / facing
		r = _soft_min(r, limit, 0.05)
	return d * radius * r

static func _soft_min(a: float, b: float, k: float) -> float:
	var h := clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return lerpf(b, a, h) - k * h * (1.0 - h)

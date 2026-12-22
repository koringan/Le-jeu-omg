extends RefCounted
## V15.84 : amphore d'offrande à figures noires (DA « Une journée d'Hellade »).
##
## Retour du PC : les amphores avaient « l'air en plastique orange uni ». Celle-ci
## est tournée (pied, panse ovoïde, épaule, col, lèvre évasée, deux anses) et
## peinte comme une céramique attique : terre cuite mate, vernis noir brillant,
## rayons au pied, frise de méandres, languettes sur l'épaule, et sur la panse
## Sisyphe qui pousse son rocher, deux fois. Décor calculé dans shaders/pottery.gdshader.

const POTTERY_SHADER := preload("res://shaders/pottery.gdshader")
const GLAZE := Color("1c1511")
## Hauteur de l'amphore (m) : le décor de shaders/pottery.gdshader est réglé sur ce profil.
const HEIGHT := 1.06
## Profil : [hauteur, rayon] de bas en haut.
const PROFILE := [[0.0, 0.09], [0.03, 0.1], [0.06, 0.068], [0.12, 0.085], [0.25, 0.2], [0.4, 0.27],
		[0.55, 0.29], [0.68, 0.26], [0.78, 0.19], [0.84, 0.11], [0.95, 0.1], [1.0, 0.115], [1.04, 0.14], [1.06, 0.125]]

static var _mesh: ArrayMesh
static var _body_material: ShaderMaterial
static var _glaze_material: StandardMaterial3D


static func mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var arrays := _lathe(48)
	_mesh = ArrayMesh.new()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_mesh.surface_set_material(0, body_material())
	var handles := _handles()
	_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, handles.surface_get_arrays(0))
	_mesh.surface_set_material(1, glaze_material())
	return _mesh


## Panse tournée : un sommet par colonne avec son propre u (le _loft du kit de
## ruines donne le même u à toute une colonne de quadrilatères), normales tirées
## du profil (pas de couture), fond plein et intérieur du col au vernis.
static func _lathe(sides: int) -> Array:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var rows := PROFILE.size()
	for i in rows:
		var y: float = PROFILE[i][0]
		var r: float = PROFILE[i][1]
		var prev: Array = PROFILE[maxi(i - 1, 0)]
		var next: Array = PROFILE[mini(i + 1, rows - 1)]
		var slope := (float(next[1]) - float(prev[1])) / maxf(float(next[0]) - float(prev[0]), 0.0001)
		for j in sides + 1:
			var a := TAU * float(j) / float(sides)
			verts.append(Vector3(cos(a) * r, y, sin(a) * r))
			normals.append(Vector3(cos(a), -slope, sin(a)).normalized())
			uvs.append(Vector2(float(j) / float(sides), y))
	for i in rows - 1:
		for j in sides:
			var a0 := i * (sides + 1) + j
			var b0 := a0 + sides + 1
			indices.append_array(PackedInt32Array([a0, a0 + 1, b0, a0 + 1, b0 + 1, b0]))
	# Fond et bouche : disques au vernis (v = 0, zone noire du pied).
	for cap in [[0, -1.0, 0.0], [rows - 3, 1.0, 1.0]]:
		var ring_y: float = PROFILE[int(cap[0])][0]
		var ring_r: float = PROFILE[int(cap[0])][1]
		var centre := verts.size()
		verts.append(Vector3(0.0, ring_y - 0.04 * float(cap[2]), 0.0))
		normals.append(Vector3(0.0, float(cap[1]), 0.0))
		uvs.append(Vector2(0.5, 0.0))
		var first := verts.size()
		for j in sides + 1:
			var a := TAU * float(j) / float(sides)
			verts.append(Vector3(cos(a) * ring_r, ring_y, sin(a) * ring_r))
			normals.append(Vector3(0.0, float(cap[1]), 0.0))
			uvs.append(Vector2(float(j) / float(sides), 0.0))
		for j in sides:
			if float(cap[1]) > 0.0:
				indices.append_array(PackedInt32Array([centre, first + j + 1, first + j]))
			else:
				indices.append_array(PackedInt32Array([centre, first + j, first + j + 1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	return arrays


## Deux anses en boucle, du col à l'épaule.
static func _handles() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 12
	var sides := 8
	var radius := 0.022
	for side in [-1.0, 1.0]:
		var p0 := Vector3(side * 0.095, 0.95, 0.0)
		var p1 := Vector3(side * 0.27, 1.0, 0.0)
		var p2 := Vector3(side * 0.3, 0.8, 0.0)
		var p3 := Vector3(side * 0.22, 0.74, 0.0)
		var rows := []
		for i in segments + 1:
			var t := float(i) / float(segments)
			var c := p0.bezier_interpolate(p1, p2, p3, t)
			var tangent := p0.bezier_derivative(p1, p2, p3, t).normalized()
			var nrm := tangent.cross(Vector3.FORWARD).normalized()
			var bin := tangent.cross(nrm).normalized()
			var row := []
			for k in sides + 1:
				var a := TAU * float(k) / float(sides)
				row.append(c + (nrm * cos(a) + bin * sin(a)) * radius)
			rows.append(row)
		for i in segments:
			for k in sides:
				var quad := [rows[i][k], rows[i + 1][k], rows[i][k + 1], rows[i + 1][k + 1]]
				var tri := [quad[0], quad[1], quad[2], quad[2], quad[1], quad[3]] if side > 0.0 else [quad[0], quad[2], quad[1], quad[2], quad[3], quad[1]]
				for q in tri:
					st.add_vertex(q)
	st.index()
	st.generate_normals()
	return st.commit()


static func body_material() -> ShaderMaterial:
	if _body_material != null:
		return _body_material
	var material := ShaderMaterial.new()
	material.shader = POTTERY_SHADER
	_body_material = material
	return material


static func glaze_material() -> StandardMaterial3D:
	if _glaze_material != null:
		return _glaze_material
	var material := StandardMaterial3D.new()
	material.albedo_color = GLAZE
	material.roughness = 0.3
	material.metallic_specular = 0.6
	_glaze_material = material
	return material


## Coupe de bronze au pied de l'amphore.
static func bronze_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("8a6a3a")
	material.metallic = 0.7
	material.roughness = 0.45
	return material

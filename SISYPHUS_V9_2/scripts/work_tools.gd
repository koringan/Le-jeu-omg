extends RefCounted
## Outils tenus en main sur le chantier : maillages fabriqués ici, sans primitive nue.
## Repère de la pioche : talon du manche à l'origine, manche vers +Y, pointe vers -Z.

const TerrainSurface = preload("res://scripts/terrain_surface.gd")

const PICK_LENGTH := 0.86
## Pointe de la pioche dans son repère (ce qui touche la roche).
const PICK_TIP := Vector3(0.0, 0.75, -0.3)

static var _pick: ArrayMesh


static func pickaxe() -> MeshInstance3D:
	if _pick == null:
		_pick = ArrayMesh.new()
		# Manche d'olivier : un peu galbé, renflé au talon et sous le fer.
		_tube(_pick, [Vector3(0, 0, 0), Vector3(0, 0.03, 0), Vector3(0, 0.12, 0.004), Vector3(0, 0.4, 0.012), Vector3(0, 0.66, 0.006), Vector3(0, 0.78, 0), Vector3(0, PICK_LENGTH, 0)],
				[Vector2(0.017, 0.02), Vector2(0.021, 0.026), Vector2(0.016, 0.02), Vector2(0.015, 0.019), Vector2(0.016, 0.021), Vector2(0.018, 0.026), Vector2(0.016, 0.022)], 10, _wood())
		# Fer forgé : une pointe devant, une panne plate derrière, un œil plus épais.
		_tube(_pick, [PICK_TIP, Vector3(0, 0.777, -0.22), Vector3(0, 0.806, -0.11), Vector3(0, 0.818, -0.04), Vector3(0, 0.82, 0.0), Vector3(0, 0.818, 0.04), Vector3(0, 0.808, 0.1), Vector3(0, 0.79, 0.17), Vector3(0, 0.77, 0.215)],
				[Vector2(0.003, 0.003), Vector2(0.011, 0.011), Vector2(0.017, 0.018), Vector2(0.026, 0.027), Vector2(0.032, 0.03), Vector2(0.026, 0.026), Vector2(0.021, 0.015), Vector2(0.029, 0.009), Vector2(0.034, 0.003)], 8, _iron())
		# Lien de cuir sous le fer.
		_tube(_pick, [Vector3(0, 0.7, 0.004), Vector3(0, 0.712, 0.003), Vector3(0, 0.765, 0.001), Vector3(0, 0.778, 0)],
				[Vector2(0.017, 0.022), Vector2(0.023, 0.029), Vector2(0.024, 0.031), Vector2(0.019, 0.026)], 10, _hide())
	var node := MeshInstance3D.new()
	node.name = "Pickaxe"
	node.mesh = _pick
	return node


## Tube à section elliptique le long d'une ligne du plan YZ (x : largeur, y : épaisseur).
static func _tube(mesh: ArrayMesh, points: Array, radii: Array, sides: int, material: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along := 0.0
	for i in points.size():
		var before: Vector3 = points[maxi(0, i - 1)]
		var after: Vector3 = points[mini(points.size() - 1, i + 1)]
		var out := Vector3.RIGHT.cross((after - before).normalized())
		if i > 0:
			along += (points[i] as Vector3).distance_to(points[i - 1])
		var size: Vector2 = radii[i]
		for k in sides + 1:
			var a := TAU * float(k) / float(sides)
			st.set_uv(Vector2(float(k) / float(sides), along * 4.0))
			st.add_vertex((points[i] as Vector3) + Vector3.RIGHT * cos(a) * size.x + out * sin(a) * size.y)
	var row := sides + 1
	for i in points.size() - 1:
		for k in sides:
			var a := i * row + k
			for index in [a, a + row, a + 1, a + 1, a + row, a + row + 1]:
				st.add_index(index)
	for tip in [0, points.size() - 1]:
		var centre: int = points.size() * row + (0 if tip == 0 else 1)
		st.set_uv(Vector2(0.5, 0.0 if tip == 0 else along * 4.0))
		st.add_vertex(points[tip])
		for k in sides:
			var a: int = tip * row + k
			for index in ([centre, a, a + 1] if tip == 0 else [centre, a + 1, a]):
				st.add_index(index)
	st.generate_normals()
	st.generate_tangents()
	st.commit(mesh)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)


static func _wood() -> Material:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("d9ab78")
	material.albedo_texture = TerrainSurface.ROCK_ALBEDO
	material.uv1_scale = Vector3(0.35, 0.06, 1.0)
	material.roughness = 0.72
	return material


static func _iron() -> Material:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("6d6962")
	material.normal_enabled = true
	material.normal_texture = TerrainSurface.ROCK_NORMAL
	material.normal_scale = 0.35
	material.metallic = 0.75
	material.roughness = 0.48
	return material


static func _hide() -> Material:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("5b3b26")
	material.roughness = 0.85
	return material

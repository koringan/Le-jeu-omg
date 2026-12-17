extends RefCounted

# V15.62 — Sisyphe sur un vrai corps animé : le mannequin CC0 de l'Universal
# Animation Library (Quaternius), habillé et animé par scripts/sisyphus_rig.gd.
# Les anciens pivots restent, invisibles, avec les mêmes noms : main.gd,
# push_feedback.gd et forge.gd les animent toujours, et sisyphus_rig.gd les
# recale sur les os à chaque image (gantelets, jambières et écharpe suivent).
# Hiérarchie :
#   sisyphus (SisyphusRig, pieds au sol, regarde vers -Z)
#     ├─ Body (mannequin animé, tourné de 180°)
#     ├─ sisyphus_left_leg / sisyphus_right_leg (pivots de hanche) → Knee
#     └─ sisyphus_body (bassin) → BodyCompensation
#          ├─ écharpe (sisyphus_sash), pan (sisyphus_sash_tail)
#          ├─ sisyphus_left_arm / sisyphus_right_arm (épaules) → Elbow
#          └─ HeadAnchor (pas de tête de push_feedback.gd, reporté sur le cou)

const SisyphusRig = preload("res://scripts/sisyphus_rig.gd")

const SASH := Color("8a3f30")

static func build(host: Node3D) -> void:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 0.85
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var root: Node3D = SisyphusRig.new()
	host.add_child(root)
	host.sisyphus = root

	for side in [-1.0, 1.0]:
		var hip := MeshInstance3D.new()
		hip.name = "LeftHip" if side < 0.0 else "RightHip"
		hip.position = Vector3(side * 0.09, 0.97, 0.0)
		root.add_child(hip)
		var knee := Node3D.new()
		knee.name = "Knee"
		knee.position = Vector3(0.0, -0.42, 0.0)
		hip.add_child(knee)
		if side < 0.0:
			host.sisyphus_left_leg = hip
		else:
			host.sisyphus_right_leg = hip

	var body := MeshInstance3D.new()
	body.name = "Torso"
	body.position = Vector3(0.0, 0.97, 0.0)
	body.scale = Vector3(0.9, 1.0, 0.82)
	root.add_child(body)
	host.sisyphus_body = body
	var comp := Node3D.new()
	comp.name = "BodyCompensation"
	comp.scale = Vector3(1.0 / 0.9, 1.0, 1.0 / 0.82)
	body.add_child(comp)
	# Écharpe rouge nouée à la ceinture, au dos ; main.gd fait flotter le pan.
	var sash := MeshInstance3D.new()
	sash.name = "SashKnot"
	sash.mesh = _blob(0.035, SASH)
	sash.position = Vector3(0.1, 0.09, 0.11)
	sash.material_override = material
	comp.add_child(sash)
	host.sisyphus_sash = sash
	var tail := MeshInstance3D.new()
	tail.name = "SashTail"
	tail.position = Vector3(0.1, 0.08, 0.12)
	comp.add_child(tail)
	_part(tail, _box_mesh(Vector3(0.07, 0.3, 0.012), SASH), Vector3(0.0, -0.15, 0.0), material)
	host.sisyphus_sash_tail = tail

	for side in [-1.0, 1.0]:
		var shoulder := MeshInstance3D.new()
		shoulder.name = "LeftShoulder" if side < 0.0 else "RightShoulder"
		shoulder.position = Vector3(side * 0.2, 0.5, 0.0)
		comp.add_child(shoulder)
		var elbow := Node3D.new()
		elbow.name = "Elbow"
		elbow.position = Vector3(0.0, 0.0, -0.28)
		shoulder.add_child(elbow)
		if side < 0.0:
			host.sisyphus_left_arm = shoulder
		else:
			host.sisyphus_right_arm = shoulder

	var anchor := Node3D.new()
	anchor.name = "HeadAnchor"
	anchor.position = Vector3(0.0, 0.6, 0.0)
	comp.add_child(anchor)
	root.setup(host)

static func _part(parent: Node3D, mesh: Mesh, offset: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = offset
	node.material_override = material
	parent.add_child(node)
	return node

static func _blob(radius: float, color: Color) -> ArrayMesh:
	var profile: Array = []
	for i in range(7):
		var t := float(i) / 6.0
		var r := sin(PI * t) * radius + 0.001
		profile.append([Vector3(0.0, radius - t * radius * 2.0, 0.0), Vector2(r, r), color])
	return _loft(profile, 10, false)

static func _box_mesh(size: Vector3, color: Color) -> ArrayMesh:
	var box := BoxMesh.new()
	box.size = size
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(color)
	st.append_from(box, 0, Transform3D.IDENTITY)
	var arrays := st.commit_to_arrays()
	var colors := PackedColorArray()
	colors.resize((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	colors.fill(color)
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

# Surface lissée à travers des sections elliptiques [centre, rayons (x, z), couleur].
static func _loft(profile: Array, sides: int, caps: bool, color_fn: Callable = Callable()) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid: Array = []
	for section in profile:
		var center: Vector3 = section[0]
		var radii: Vector2 = section[1]
		var row: Array = []
		for j in range(sides + 1):
			var a := TAU * float(j) / float(sides)
			var p := center + Vector3(cos(a) * radii.x, 0.0, sin(a) * radii.y)
			var c: Color = section[2]
			if color_fn.is_valid():
				c = color_fn.call(p, c)
			row.append([p, c])
		grid.append(row)
	for i in range(grid.size() - 1):
		for j in range(sides):
			var a0: Array = grid[i][j]
			var a1: Array = grid[i][j + 1]
			var b0: Array = grid[i + 1][j]
			var b1: Array = grid[i + 1][j + 1]
			# Les sections vont du haut vers le bas ou l'inverse : l'ordre est
			# corrigé selon la direction pour garder des faces tournées vers l'extérieur.
			var downward: bool = (b0[0] as Vector3).y < (a0[0] as Vector3).y
			var tri: Array = [a0, b0, b1, a0, b1, a1] if downward else [a0, b1, b0, a0, a1, b1]
			for c in tri:
				st.set_color(c[1])
				st.add_vertex(c[0])
	if caps:
		for end in [0, grid.size() - 1]:
			var center_point := Vector3.ZERO
			for j in range(sides):
				center_point += grid[end][j][0]
			center_point /= float(sides)
			for j in range(sides):
				var p0: Array = grid[end][j]
				var p1: Array = grid[end][j + 1]
				var flip: bool = (end == 0) == ((grid[1][0][0] as Vector3).y < (grid[0][0][0] as Vector3).y)
				var tri: Array = [p0, p1] if flip else [p1, p0]
				st.set_color(p0[1])
				st.add_vertex(center_point)
				for c in tri:
					st.set_color(c[1])
					st.add_vertex(c[0])
	st.index()
	st.generate_normals()
	return st.commit()

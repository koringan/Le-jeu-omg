extends RefCounted

# V15.24 — Silhouette de Sisyphe : corps articulé en volumes lissés (lofts),
# plus de capsules ni de cylindres empilés. Pas de squelette : chaque membre est
# un pivot (épaule, coude, hanche, genou) que main.gd anime.
# Hiérarchie :
#   sisyphus (pieds au sol, regarde vers -Z)
#     ├─ sisyphus_left_leg / sisyphus_right_leg (hanches) → Knee → tibia, pied, sandale
#     ├─ Tunic (jupe plissée du chiton, suit le bassin)
#     └─ sisyphus_body (bassin, s'incline) → BodyCompensation
#          ├─ torse, ceinture, écharpe (sisyphus_sash), pan (sisyphus_sash_tail)
#          ├─ sisyphus_left_arm / sisyphus_right_arm (épaules) → Elbow → avant-bras, main
#          └─ HeadAnchor (cou) → tête, cheveux, barbe, couronne de laurier

const SKIN := Color("b98361")
const SKIN_SHADE := Color("9c6a4c")
const CLOTH := Color("c9b48c")
const CLOTH_SHADE := Color("a08a66")
const HAIR := Color("4a3526")
const LEATHER := Color("5b3f2b")
const SASH := Color("8a3f30")
const LAUREL := Color("7f9156")

const HIP_HEIGHT := 0.98
const THIGH := 0.47
const SHIN := 0.46
const TORSO := 0.6
const UPPER_ARM := 0.33
const FOREARM := 0.3

static func build(host: Node3D) -> void:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	# Couleurs de sommet en sRGB : sans ce drapeau, Forward+ les lit en linéaire
	# et le personnage sort délavé.
	material.vertex_color_is_srgb = true
	material.roughness = 0.78
	var root := Node3D.new()
	root.name = "Sisyphus"
	root.scale = Vector3.ONE * 1.08
	host.add_child(root)
	host.sisyphus = root

	# Jambes : pivots de hanche (enfants directs du personnage, ne suivent pas le buste).
	for side in [-1.0, 1.0]:
		var hip := MeshInstance3D.new()
		hip.name = "LeftHip" if side < 0.0 else "RightHip"
		hip.position = Vector3(side * 0.11, HIP_HEIGHT, 0.0)
		root.add_child(hip)
		_part(hip, _limb(THIGH, 0.112, 0.078, 0.22, SKIN, SKIN_SHADE), Vector3.ZERO, material)
		var knee := Node3D.new()
		knee.name = "Knee"
		knee.position = Vector3(0.0, -THIGH, 0.0)
		hip.add_child(knee)
		_part(knee, _limb(SHIN, 0.077, 0.05, 0.3, SKIN, SKIN_SHADE), Vector3.ZERO, material)
		# Sandale et lanières.
		# Rotule, pied et sandale.
		_part(knee, _blob(0.072, SKIN), Vector3.ZERO, material)
		var foot := _part(knee, _limb(0.2, 0.045, 0.04, 0.1, SKIN, SKIN_SHADE), Vector3(0.0, -SHIN + 0.01, 0.04), material)
		foot.rotation_degrees.x = 90.0
		_part(knee, _box_mesh(Vector3(0.1, 0.03, 0.26), LEATHER), Vector3(0.0, -SHIN - 0.035, -0.06), material)
		_part(knee, _limb(0.16, 0.048, 0.046, 0.0, LEATHER, LEATHER), Vector3(0.0, -SHIN + 0.16, 0.0), material)
		if side < 0.0:
			host.sisyphus_left_leg = hip
		else:
			host.sisyphus_right_leg = hip

	# Jupe plissée du chiton, accrochée au bassin.
	var tunic := MeshInstance3D.new()
	tunic.name = "Tunic"
	tunic.mesh = _skirt(0.4, 0.2, 0.31)
	tunic.position = Vector3(0.0, HIP_HEIGHT + 0.1, 0.0)
	tunic.material_override = material
	root.add_child(tunic)

	# Buste : pivot au bassin. push_feedback.gd anime son échelle (respiration) ;
	# BodyCompensation annule l'échelle de base (0,9 ; 1 ; 0,82) pour ne pas
	# déformer les bras.
	var body := MeshInstance3D.new()
	body.name = "Torso"
	body.position = Vector3(0.0, HIP_HEIGHT, 0.0)
	root.add_child(body)
	body.scale = Vector3(0.9, 1.0, 0.82)
	host.sisyphus_body = body
	var comp := Node3D.new()
	comp.name = "BodyCompensation"
	comp.scale = Vector3(1.0 / 0.9, 1.0, 1.0 / 0.82)
	body.add_child(comp)
	_part(comp, _torso(), Vector3.ZERO, material)
	# Ceinture de cuir.
	_part(comp, _ring(0.175, 0.125, 0.05, LEATHER), Vector3(0.0, 0.12, 0.0), material)
	# Écharpe en diagonale (l'exomis laisse l'épaule droite nue) et pan libre.
	# Le nœud de l'écharpe et son pan
	# pendent de la ceinture, au dos, et flottent au vent (main.gd).
	var sash := MeshInstance3D.new()
	sash.name = "SashKnot"
	sash.mesh = _blob(0.04, SASH)
	sash.position = Vector3(-0.1, 0.13, 0.12)
	sash.material_override = material
	comp.add_child(sash)
	host.sisyphus_sash = sash
	var tail := MeshInstance3D.new()
	tail.name = "SashTail"
	tail.position = Vector3(-0.1, 0.12, 0.13)
	comp.add_child(tail)
	_part(tail, _box_mesh(Vector3(0.085, 0.34, 0.018), SASH), Vector3(0.0, -0.17, 0.0), material)
	host.sisyphus_sash_tail = tail

	# Bras : pivots d'épaule, le bras s'étend le long de -Z (vers le rocher).
	for side in [-1.0, 1.0]:
		var shoulder := MeshInstance3D.new()
		shoulder.name = "LeftShoulder" if side < 0.0 else "RightShoulder"
		shoulder.position = Vector3(side * 0.215, TORSO - 0.07, 0.0)
		comp.add_child(shoulder)
		# Deltoïde.
		_part(shoulder, _blob(0.085, SKIN), Vector3.ZERO, material)
		var upper := _limb(UPPER_ARM, 0.07, 0.054, 0.32, SKIN, SKIN_SHADE)
		var upper_node := _part(shoulder, upper, Vector3.ZERO, material)
		upper_node.rotation_degrees.x = 90.0
		var elbow := Node3D.new()
		elbow.name = "Elbow"
		elbow.position = Vector3(0.0, 0.0, -UPPER_ARM)
		elbow.rotation_degrees.x = 12.0
		shoulder.add_child(elbow)
		_part(elbow, _blob(0.052, SKIN), Vector3.ZERO, material)
		var fore := _part(elbow, _limb(FOREARM, 0.056, 0.04, 0.28, SKIN, SKIN_SHADE), Vector3.ZERO, material)
		fore.rotation_degrees.x = 90.0
		# Brassard de cuir et main ouverte posée à plat.
		var bracer := _part(elbow, _limb(0.1, 0.044, 0.04, 0.0, LEATHER, LEATHER), Vector3(0.0, 0.0, -FOREARM + 0.12), material)
		bracer.rotation_degrees.x = 90.0
		_part(elbow, _box_mesh(Vector3(0.085, 0.11, 0.035), SKIN), Vector3(side * 0.005, 0.02, -FOREARM - 0.04), material)
		if side < 0.0:
			host.sisyphus_left_arm = shoulder
		else:
			host.sisyphus_right_arm = shoulder

	# Tête : HeadAnchor sert de pivot du cou à push_feedback.gd.
	var anchor := Node3D.new()
	anchor.name = "HeadAnchor"
	anchor.position = Vector3(0.0, TORSO, 0.0)
	comp.add_child(anchor)
	_part(anchor, _limb(0.1, 0.055, 0.06, 0.0, SKIN, SKIN), Vector3(0.0, 0.1, 0.0), material)
	_part(anchor, _head(), Vector3(0.0, 0.2, -0.01), material)
	for i in range(7):
		var a := lerpf(-2.4, 2.4, float(i) / 6.0)
		var leaf := _part(anchor, _box_mesh(Vector3(0.05, 0.022, 0.018), LAUREL), Vector3(sin(a) * 0.105, 0.29 + cos(a * 0.5) * 0.008, -cos(a) * 0.1), material)
		leaf.rotation = Vector3(0.0, a, 0.5)

static func _part(parent: Node3D, mesh: Mesh, offset: Vector3, material: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = offset
	node.material_override = material
	parent.add_child(node)
	return node

# Membre lissé le long de -Y : section elliptique, galbe musculaire (bulge).
static func _limb(length: float, r0: float, r1: float, bulge: float, color: Color, shade: Color) -> ArrayMesh:
	var rings := 9
	var sides := 10
	var profile: Array = []
	for i in range(rings + 1):
		var t := float(i) / float(rings)
		var r := lerpf(r0, r1, t) * (1.0 + bulge * sin(PI * clampf(t * 1.15, 0.0, 1.0)) * 0.6)
		profile.append([Vector3(0.0, -t * length, 0.0), Vector2(r, r * 0.9), color.lerp(shade, t * 0.6)])
	return _loft(profile, sides, true)

# Torse : du bassin aux épaules, poitrine et dos marqués, couleur tissu/peau.
static func _torso() -> ArrayMesh:
	var sections := [
		[0.0, 0.16, 0.12, 0.0],
		[0.1, 0.15, 0.115, 0.0],
		[0.2, 0.155, 0.12, 0.0],
		[0.32, 0.185, 0.135, -0.01],
		[0.44, 0.205, 0.14, -0.015],
		[0.53, 0.215, 0.125, -0.01],
		[TORSO - 0.02, 0.17, 0.1, 0.0],
		[TORSO + 0.03, 0.07, 0.065, 0.0]
	]
	var profile: Array = []
	for s in sections:
		profile.append([Vector3(0.0, s[0], s[3]), Vector2(s[1], s[2]), CLOTH])
	var mesh := _loft(profile, 14, true, func(p: Vector3, c: Color) -> Color:
		# Exomis : épaule et pectoral droits nus.
		if p.x > 0.04 and p.y > 0.38:
			return SKIN
		return c.lerp(CLOTH_SHADE, clampf(0.5 + sin(p.x * 60.0) * 0.5, 0.0, 1.0) * 0.25))
	return mesh

static func _skirt(length: float, r_top: float, r_bottom: float) -> ArrayMesh:
	var rings := 6
	var sides := 24
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid: Array = []
	for i in range(rings + 1):
		var t := float(i) / float(rings)
		var row: Array = []
		for j in range(sides + 1):
			var a := TAU * float(j) / float(sides)
			var fold := sin(a * 9.0) * 0.018 * t
			var r := lerpf(r_top, r_bottom, t) + fold
			var p := Vector3(cos(a) * r, -t * length, sin(a) * r * 0.82)
			var shade := 0.5 + 0.5 * sin(a * 9.0)
			row.append([p, CLOTH.lerp(CLOTH_SHADE, shade * 0.45 * t)])
		grid.append(row)
	for i in range(rings):
		for j in range(sides):
			for c in [grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j], grid[i + 1][j + 1], grid[i][j + 1]]:
				st.set_color(c[1])
				st.add_vertex(c[0])
	st.index()
	st.generate_normals()
	var mesh := st.commit()
	return mesh

static func _ring(rx: float, rz: float, height: float, color: Color) -> ArrayMesh:
	return _loft([[Vector3(0.0, -height * 0.5, 0.0), Vector2(rx, rz), color], [Vector3(0.0, height * 0.5, 0.0), Vector2(rx, rz), color]], 14, false)

static func _blob(radius: float, color: Color) -> ArrayMesh:
	var profile: Array = []
	for i in range(7):
		var t := float(i) / 6.0
		var r := sin(PI * t) * radius + 0.001
		profile.append([Vector3(0.0, radius - t * radius * 2.0, 0.0), Vector2(r, r), color])
	return _loft(profile, 10, false)

# Tête : crâne, mâchoire, nez, cheveux courts et barbe par couleur de sommet.
static func _head() -> ArrayMesh:
	var profile: Array = []
	var rings := 10
	for i in range(rings + 1):
		var t := float(i) / float(rings)
		var y := 0.145 - t * 0.29
		var r := sin(PI * clampf(t * 0.92 + 0.04, 0.0, 1.0)) * 0.106
		profile.append([Vector3(0.0, y, -0.005 * t), Vector2(r * 0.92, r), SKIN])
	return _loft(profile, 14, false, func(p: Vector3, c: Color) -> Color:
		if p.y > 0.06 or (p.z > 0.03 and p.y > -0.04):
			return HAIR
		# Barbe courte : bas du visage et mâchoire seulement.
		if p.y < -0.05 and p.z < 0.04:
			return HAIR.lerp(SKIN_SHADE, 0.25)
		return c)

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

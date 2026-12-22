extends SceneTree
## Modèle les têtes des Fidèles (scripts/follower_looks.gd) et les corps sans tête.
## Sortie : assets/characters/visages/fidele_<n>.res (surfaces nommées skin, brows, eyes,
## hair, beard, gear) et corps_m.res / corps_f.res. Lancement : visages.sh

const Looks = preload("res://scripts/follower_looks.gd")
const UBC := "res://assets/characters/ubc/"
const OUT := "res://assets/characters/visages/"
## Peau retirée sous le chiton (hauteurs et demi-largeurs au repos).
const ROBE := {"m": [0.2, 1.38, 0.26], "f": [0.2, 1.34, 0.24]}

var bodies := {}


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	for kind in ["m", "f"]:
		_read_body(kind)
	for i in Looks.COUNT:
		_head(i, Looks.LOOKS[i])
	quit()


func _read_body(kind: String) -> void:
	var scene: Node = load(UBC + ("Superhero_Male_FullBody.gltf" if kind == "m" else "Superhero_Female_FullBody.gltf")).instantiate()
	var parts := {}
	var skin: Skin
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		var key := "brows" if node.name == "Eyebrows" else ("eyes" if node.name == "Eyes" else "skin")
		parts[key] = _remapped(node, null)
		if key == "skin":
			skin = node.skin
	var binds := {}
	for b in skin.get_bind_count():
		binds[_bind_name(skin, b, scene)] = b
	for key in ["brows", "eyes"]:
		for node in scene.find_children("Eyebrows" if key == "brows" else "Eyes", "MeshInstance3D", true, false):
			parts[key] = _remapped(node, binds)
	var eye: float = Looks.EYE_MALE if kind == "m" else Looks.EYE_FEMALE
	bodies[kind] = {"parts": parts, "binds": binds, "eye": eye}
	# Le corps commun : ni tête, ni peau sous la robe.
	var covered: PackedByteArray = load("res://assets/characters/vetements/fidele_%s_skin.res" % kind).get_meta("covered")
	var arrays: Array = parts["skin"]
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var robe: Array = ROBE[kind]
	var under := covered.duplicate()
	for i in verts.size():
		if verts[i].y > robe[0] and verts[i].y < robe[1] + (0.3 if absf(verts[i].x) > 0.125 else 0.0) and absf(verts[i].x) < robe[2]:
			under[i] = 1
	var body := arrays.duplicate()
	body[Mesh.ARRAY_INDEX] = _pick(arrays, func(a: int, b: int, c: int) -> bool: return not _is_head(verts, a, b, c, eye) and under[a] + under[b] + under[c] < 3)
	var mesh := ArrayMesh.new()
	_add(mesh, "skin", body)
	ResourceSaver.save(mesh, OUT + "corps_%s.res" % kind, ResourceSaver.FLAG_COMPRESS)
	arrays[Mesh.ARRAY_INDEX] = _pick(arrays, func(a: int, b: int, c: int) -> bool: return _is_head(verts, a, b, c, eye))
	scene.free()


func _is_head(verts: PackedVector3Array, a: int, b: int, c: int, eye: float) -> bool:
	return (verts[a].y + verts[b].y + verts[c].y) / 3.0 > eye + Looks.NECK


func _pick(arrays: Array, keep: Callable) -> PackedInt32Array:
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var out := PackedInt32Array()
	for t in range(0, indices.size(), 3):
		if keep.call(indices[t], indices[t + 1], indices[t + 2]):
			out.append_array(indices.slice(t, t + 3))
	return out


func _bind_name(skin: Skin, b: int, scene: Node) -> String:
	var bone_name := String(skin.get_bind_name(b))
	if bone_name == "":
		var skeleton := scene.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
		bone_name = skeleton.get_bone_name(skin.get_bind_bone(b))
	return bone_name


## Tableaux d'une pièce du kit, os renumérotés dans la peau du corps.
func _remapped(node: MeshInstance3D, binds: Variant) -> Array:
	var arrays: Array = node.mesh.surface_get_arrays(0)
	for extra in [Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR]:
		arrays[extra] = null
	if binds == null:
		return arrays
	var root_node: Node = node
	while root_node.get_parent() != null:
		root_node = root_node.get_parent()
	var bones := PackedInt32Array(arrays[Mesh.ARRAY_BONES])
	for i in bones.size():
		bones[i] = int(binds.get(_bind_name(node.skin, bones[i], root_node), binds["Head"]))
	arrays[Mesh.ARRAY_BONES] = bones
	return arrays


func _add(mesh: ArrayMesh, surface_name: String, arrays: Array) -> void:
	arrays = _compact(arrays)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if verts.is_empty():
		return
	var per: int = (arrays[Mesh.ARRAY_WEIGHTS] as PackedFloat32Array).size() / verts.size()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS if per == 8 else 0)
	mesh.surface_set_name(mesh.get_surface_count() - 1, surface_name)


## Ne garde que les sommets utilisés.
func _compact(arrays: Array) -> Array:
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var count: int = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var place := {}
	var order := PackedInt32Array()
	var new_indices := PackedInt32Array()
	for i in indices:
		if not place.has(i):
			place[i] = order.size()
			order.append(i)
		new_indices.append(place[i])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for k in Mesh.ARRAY_MAX:
		if arrays[k] == null or k == Mesh.ARRAY_INDEX:
			continue
		var per: int = arrays[k].size() / count
		var kept = arrays[k].duplicate()
		kept.resize(order.size() * per)
		for n in order.size():
			for j in per:
				kept[n * per + j] = arrays[k][order[n] * per + j]
		out[k] = kept
	out[Mesh.ARRAY_INDEX] = new_indices
	return out


func _head(i: int, look: Dictionary) -> void:
	var kind := "f" if look.female else "m"
	var body: Dictionary = bodies[kind]
	var mesh := ArrayMesh.new()
	var cloud := PackedVector3Array()
	for key in ["skin", "brows", "eyes"]:
		cloud.append_array(_shaped(mesh, key, body.parts[key], look, body.eye))
	if look.hair != "":
		cloud.append_array(_shaped(mesh, "hair", _hair(look.hair, body.binds), look, body.eye))
	if float(look.beard) > 0.0:
		_shaped(mesh, "beard", _hair("Beard", body.binds), look, body.eye)
	var above := PackedVector3Array()
	for p in cloud:
		if p.y > body.eye - 0.13:
			above.append(p)
	match look.headgear:
		"band":
			# Le bandeau passe sous le chignon.
			var skull := PackedVector3Array()
			for p in above:
				if p.z > -0.122:
					skull.append(p)
			_band(mesh, skull, body)
		"veil":
			_veil(mesh, above, body)
		"petasos":
			_petasos(mesh, above, body)
	ResourceSaver.save(mesh, OUT + "fidele_%d.res" % i, ResourceSaver.FLAG_COMPRESS)
	var total := 0
	for s in mesh.get_surface_count():
		total += mesh.surface_get_array_len(s)
	print("fidele_%d : %d surfaces, %d sommets" % [i, mesh.get_surface_count(), total])


func _shaped(mesh: ArrayMesh, key: String, source: Array, look: Dictionary, eye: float) -> PackedVector3Array:
	var arrays := source.duplicate()
	var verts: PackedVector3Array = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	var mouth := eye - 0.078
	for v in verts.size():
		var p := verts[v]
		if key == "beard":
			# Barbe taillée court ou longue : sous la bouche, étirée ou rentrée.
			var size := float(look.beard)
			var low := maxf(0.0, mouth - p.y)
			if size >= 1.0:
				p.y -= low * (size - 1.0) * smoothstep(0.0, 0.05, low) * 1.3
				p.x *= 1.0 + (size - 1.0) * 0.35 * smoothstep(0.0, 0.04, low)
				p.z -= low * (size - 1.0) * 0.35
			else:
				p.y += low * (1.0 - size) * 0.75
				p.z -= (1.0 - size) * 0.012 * smoothstep(0.01, 0.05, low)
		verts[v] = Looks.shape(p, look)
	arrays[Mesh.ARRAY_VERTEX] = verts
	_add(mesh, key, arrays)
	var used := PackedVector3Array()
	for index in arrays[Mesh.ARRAY_INDEX]:
		used.append(verts[index])
	return used


func _hair(kind: String, binds: Dictionary) -> Array:
	var file := "Buns" if kind == "Chignon" else kind
	var scene: Node = load(UBC + "Hair_%s.gltf" % file).instantiate()
	var arrays := _remapped(scene.find_children("*", "MeshInstance3D", true, false)[0], binds)
	scene.free()
	return _chignon(arrays) if kind == "Chignon" else arrays


## Le kit a deux macarons et des mèches : on garde les cheveux tirés et un seul chignon,
## posé sur la nuque.
func _chignon(arrays: Array) -> Array:
	var verts: PackedVector3Array = (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	var normals: PackedVector3Array = (arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var parent := range(verts.size())
	var welded := {}
	for i in verts.size():
		var key := verts[i].snapped(Vector3.ONE * 0.0002)
		if welded.has(key):
			parent[i] = welded[key]
		else:
			welded[key] = i
	var find := func(x: int) -> int:
		while parent[x] != x:
			x = parent[x]
		return x
	for t in range(0, indices.size(), 3):
		for e in [1, 2]:
			var a: int = find.call(indices[t])
			var b: int = find.call(indices[t + e])
			if a != b:
				parent[a] = b
	var boxes := {}
	for i in verts.size():
		var r: int = find.call(i)
		boxes[r] = (boxes[r] as AABB).expand(verts[i]) if boxes.has(r) else AABB(verts[i], Vector3.ZERO)
	var turn := Basis(Vector3.RIGHT, -0.5) * Basis(Vector3.UP, PI * 0.5)
	var keep := {}
	for r in boxes:
		var box: AABB = boxes[r]
		var bun := box.position.x > 0.04 and box.end.z < 0.0
		keep[r] = bun or box.size.z > 0.15
		if bun:
			var center := box.get_center()
			for i in verts.size():
				if find.call(i) == r:
					verts[i] = Vector3(0.0, 1.672, -0.142) + turn * (verts[i] - center) * Vector3(1.0, 0.95, 0.9)
					normals[i] = (turn * normals[i]).normalized()
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TANGENT] = null
	arrays[Mesh.ARRAY_INDEX] = _pick(arrays, func(a: int, _b: int, _c: int) -> bool: return keep[find.call(a)])
	return arrays


# --- Coiffes ------------------------------------------------------------------------

## Distance du centre du crâne à la surface (cheveux compris) dans une direction.
func _support(cloud: PackedVector3Array, center: Vector3, dir: Vector3, cone := 0.97) -> float:
	var best := 0.09
	for p in cloud:
		var d := p - center
		var length := d.length()
		if d.dot(dir) > cone * length:
			best = maxf(best, d.dot(dir))
	return best


func _dir(turn: float, up: float) -> Vector3:
	# turn = 0 devant, PI derrière ; up = élévation.
	return Vector3(sin(turn) * cos(up), sin(up), cos(turn) * cos(up))


## Bandeau de laine : du haut du front à la nuque.
func _band(mesh: ArrayMesh, cloud: PackedVector3Array, body: Dictionary) -> void:
	var center := Vector3(0.0, float(body.eye) + 0.02, -0.01)
	var rows := []
	var steps := 48
	var radii := []
	for s in steps:
		var turn := TAU * float(s) / float(steps)
		radii.append(_support(cloud, center, _dir(turn, lerpf(0.1, 0.55, 0.5 + 0.5 * cos(turn))), 0.985))
	for r in [-1.0, -0.8, 0.8, 1.0]:
		var row := []
		for s in steps + 1:
			var turn := TAU * float(s) / float(steps)
			var up := lerpf(0.1, 0.55, 0.5 + 0.5 * cos(turn))
			var radius: float = (radii[s % steps] * 2.0 + radii[(s + 1) % steps] + radii[(s + steps - 1) % steps]) * 0.25
			radius = maxf(radius, float(radii[s % steps]) - 0.002) + (0.004 if absf(r) < 0.9 else -0.004)
			row.append(center + _dir(turn, up) * radius + Vector3.UP * r * 0.0095)
		rows.append(row)
	_loft(mesh, rows, body, func(_p: Vector3) -> float: return 1.0)


## Voile de laine : posé sur les cheveux, ouvert devant, il tombe sur les épaules.
func _veil(mesh: ArrayMesh, cloud: PackedVector3Array, body: Dictionary) -> void:
	var center := Vector3(0.0, float(body.eye) + 0.02, -0.02)
	var columns := 56
	var caps := 12
	var falls := 10
	var rows := []
	var grid := []
	for r in caps + 1:
		var line := PackedFloat32Array()
		for c in columns + 1:
			var turn := lerpf(-PI, PI, float(c) / float(columns)) + PI
			var side := absf(angle_difference(0.0, turn))
			var low := lerpf(0.72, -0.35, smoothstep(0.55, 1.35, side))
			line.append(_support(cloud, center, _dir(turn, lerpf(PI * 0.5, low, float(r) / float(caps))), 0.95))
		grid.append(line)
	for pass_index in 3:
		for r in range(1, caps + 1):
			var line: PackedFloat32Array = grid[r]
			var old := line.duplicate()
			for c in columns + 1:
				var near := (old[(c + 1) % columns] + old[(c + columns - 1) % columns] + (grid[r - 1] as PackedFloat32Array)[c]) / 3.0
				line[c] = maxf(old[c] - 0.004, lerpf(old[c], near, 0.6))
			grid[r] = line
	for r in caps + 1:
		var row := []
		for c in columns + 1:
			var turn := lerpf(-PI, PI, float(c) / float(columns)) + PI
			var side := absf(angle_difference(0.0, turn))
			var low := lerpf(0.72, -0.35, smoothstep(0.55, 1.35, side))
			var fold := sin(side * 13.0) * 0.004 * float(r) / float(caps)
			row.append(center + _dir(turn, lerpf(PI * 0.5, low, float(r) / float(caps))) * ((grid[r] as PackedFloat32Array)[c] + 0.011 + fold))
		rows.append(row)
	for r in range(1, falls + 1):
		var row := []
		var u := float(r) / float(falls)
		for c in columns + 1:
			var turn := lerpf(-PI, PI, float(c) / float(columns)) + PI
			var side := absf(angle_difference(0.0, turn))
			var from: Vector3 = rows[caps][c]
			var back := smoothstep(PI * 0.5, PI, side)
			var end_y := float(body.eye) + lerpf(-0.135, -0.36, back)
			var spread := lerpf(0.185, 0.2, back) + sin(side * 13.0) * 0.012
			var target := Vector3(sin(turn) * spread, end_y, center.z + minf(cos(turn) * spread, 0.05))
			var out := from.lerp(target, u)
			out.y = lerpf(from.y, end_y, u)
			var ease := u * u * (3.0 - 2.0 * u)
			out.x = lerpf(from.x, target.x, ease)
			out.z = lerpf(from.z, target.z, ease)
			row.append(out)
		rows.append(row)
	var neck_y := float(body.eye) - 0.1
	_loft(mesh, rows, body, func(p: Vector3) -> float: return smoothstep(neck_y - 0.12, neck_y, p.y),
		func(row: int, c: int) -> bool: return row < caps or absf(angle_difference(0.0, lerpf(-PI, PI, (float(c) + 0.5) / float(columns)) + PI)) > 1.3)


## Pétase : chapeau de paille des voyageurs et des bergers.
func _petasos(mesh: ArrayMesh, cloud: PackedVector3Array, body: Dictionary) -> void:
	var center := Vector3(0.0, float(body.eye) + 0.045, -0.012)
	var top := 0.0
	for p in cloud:
		top = maxf(top, p.y)
	var rows := []
	var steps := 40
	# [rayon relatif au crâne, hauteur : 0 = bord, 1 = sommet, largeur du bord en m]
	for ring in [[0.02, 1.0, 0.0], [0.45, 0.95, 0.0], [0.8, 0.72, 0.0], [1.0, 0.35, 0.0], [1.04, 0.05, 0.0], [1.06, 0.0, 0.03], [1.06, -0.05, 0.075], [1.06, -0.16, 0.115], [1.06, -0.2, 0.118], [1.04, -0.12, 0.07], [1.02, -0.08, 0.0]]:
		var row := []
		for s in steps + 1:
			var turn := TAU * float(s) / float(steps)
			var around := _support(cloud, center, _dir(turn, 0.12), 0.96) + 0.004
			var radius: float = around * float(ring[0]) + float(ring[2])
			var wave := sin(turn * 3.0 + 0.7) * 0.05 * float(ring[2])
			row.append(Vector3(sin(turn) * radius, center.y + (top + 0.014 - center.y) * float(ring[1]) + wave, center.z + cos(turn) * radius))
		rows.append(row)
	_loft(mesh, rows, body, func(_p: Vector3) -> float: return 1.0)


## Tisse une grille de points en surface « gear » portée par la tête (et le dos).
func _loft(mesh: ArrayMesh, rows: Array, body: Dictionary, on_head: Callable, keep := Callable()) -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var width: int = rows[0].size()
	var head: int = body.binds["Head"]
	var back: int = body.binds["spine_03"]
	var down := 0.0
	for r in rows.size():
		if r > 0:
			down += (rows[r][width / 4] as Vector3).distance_to(rows[r - 1][width / 4])
		for c in width:
			var p: Vector3 = rows[r][c]
			var w: float = on_head.call(p)
			tool.set_uv(Vector2(float(c) / float(width - 1) * 0.7, down))
			var crest := 0.75 + 0.25 * sin(float(c) * 1.3)
			tool.set_color(Color(crest, 0.0, 0.0))
			tool.set_bones(PackedInt32Array([head, back, 0, 0]))
			tool.set_weights(PackedFloat32Array([w, 1.0 - w, 0.0, 0.0]))
			tool.add_vertex(p)
	for r in rows.size() - 1:
		for c in width - 1:
			if keep.is_valid() and not keep.call(r, c):
				continue
			var a := r * width + c
			for index in [a, a + 1, a + width, a + 1, a + width + 1, a + width]:
				tool.add_index(index)
	tool.generate_normals()
	tool.generate_tangents()
	var arrays := tool.commit_to_arrays()
	_add(mesh, "gear", arrays)

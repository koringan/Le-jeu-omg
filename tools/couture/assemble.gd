extends SceneTree
## Couture, étape 3 : transforme les fichiers de habille.py en maillages et peaux Godot.
## godot --headless --path SISYPHUS_V9_2 -s ../tools/couture/assemble.gd -- <base .json> <dossier res://> <préfixe> <gltf res://>

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(args[0] + ".json"))
	var blob := FileAccess.get_file_as_bytes(args[0] + ".bin")
	var folder := args[1]
	var prefix := args[2]
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var body := (load(args[3]) as PackedScene).instantiate()
	var skeleton := body.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var skin := Skin.new()
	for bone in index.bones:
		skin.add_named_bind(bone, skeleton.get_bone_global_rest(skeleton.find_bone(bone)).affine_inverse())
	var rest := PackedVector3Array()
	for column in index.skirt:
		for p in column:
			rest.append(Vector3(p[0], p[1], p[2]))
	for c in index.skirt.size():
		for k in 2:
			skin.add_named_bind("skirt_%d_%d" % [c, k], Transform3D(Basis(), rest[c * 3 + k]).affine_inverse())
	# Points de repos des colonnes de la jupe (3 par colonne), lus par drape_skirt.gd.
	skin.set_meta("skirt_rest", rest)
	skin.set_meta("waist", float(index.waist))
	ResourceSaver.save(skin, "%s/%s_skin.res" % [folder, prefix], ResourceSaver.FLAG_COMPRESS)
	for part_name in index.parts:
		var p: Dictionary = index.parts[part_name]
		var floats := func(key: String) -> PackedFloat32Array: return blob.slice(int(p[key][0]), int(p[key][0]) + int(p[key][1])).to_float32_array()
		var ints := func(key: String) -> PackedInt32Array: return blob.slice(int(p[key][0]), int(p[key][0]) + int(p[key][1])).to_int32_array()
		var count := int(p.count)
		var v: PackedFloat32Array = floats.call("v")
		var n: PackedFloat32Array = floats.call("n")
		var uv: PackedFloat32Array = floats.call("uv")
		var c: PackedFloat32Array = floats.call("c")
		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		var uvs := PackedVector2Array()
		var colors := PackedColorArray()
		for i in count:
			verts.append(Vector3(v[i * 3], v[i * 3 + 1], v[i * 3 + 2]))
			normals.append(Vector3(n[i * 3], n[i * 3 + 1], n[i * 3 + 2]).normalized())
			uvs.append(Vector2(uv[i * 2], uv[i * 2 + 1]))
			colors.append(Color(c[i * 4], c[i * 4 + 1], c[i * 4 + 2]))
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TANGENT] = floats.call("t")
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_BONES] = ints.call("b")
		arrays[Mesh.ARRAY_WEIGHTS] = floats.call("w")
		arrays[Mesh.ARRAY_INDEX] = ints.call("i")
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		ResourceSaver.save(mesh, "%s/%s_%s.res" % [folder, prefix, String(part_name).to_snake_case()], ResourceSaver.FLAG_COMPRESS)
		print(part_name, " ", count, " ", mesh.get_aabb())
	# Corps dont la peau cachée par l'étoffe est rentrée d'un centimètre et demi.
	var hidden := {}
	var h: PackedFloat32Array = blob.slice(int(index.hidden.pos[0]), int(index.hidden.pos[0]) + int(index.hidden.pos[1])).to_float32_array()
	for i in h.size() / 3:
		hidden[Vector3i((Vector3(h[i * 3], h[i * 3 + 1], h[i * 3 + 2]) * 5000.0).round())] = true
	var source: MeshInstance3D = null
	for child in skeleton.get_children():
		if child is MeshInstance3D and (source == null or child.mesh.get_faces().size() > source.mesh.get_faces().size()):
			source = child
	var arrays_in := source.mesh.surface_get_arrays(0)
	var bv: PackedVector3Array = arrays_in[Mesh.ARRAY_VERTEX]
	var mask := PackedByteArray()
	var found := 0
	for i in bv.size():
		var hit := false
		var key := Vector3i((bv[i] * 5000.0).round())
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				for dz in [-1, 0, 1]:
					hit = hit or hidden.has(key + Vector3i(dx, dy, dz))
		mask.append(1 if hit else 0)
		found += int(hit)
	# Masque par sommet importé, appliqué au corps par sisyphus_rig.gd / follower_figure.gd.
	skin = load("%s/%s_skin.res" % [folder, prefix])
	skin.set_meta("covered", mask)
	ResourceSaver.save(skin, "%s/%s_skin.res" % [folder, prefix], ResourceSaver.FLAG_COMPRESS)
	print("couverts ", found, "/", bv.size())
	body.free()
	quit()

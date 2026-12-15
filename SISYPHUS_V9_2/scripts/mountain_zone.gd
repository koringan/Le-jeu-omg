extends Node3D

# V11.3: add a monumental biome-specific gate to give the ascent a strong spatial landmark.

# V11.1: add a continuous ancient stone road, inset paving and worn edge blocks.

# V11.0: replace the bare mountain slab with sculpted cliff faces and instanced rocky slopes.

# V10.42: add distinct landmark silhouettes and emissive biome accents.

# V10.29: reuse biome materials across landmark meshes.

const WORLD_Z_PER_METER := 0.0792208

const ZONES := [
	{"name":"Le Sentier des Exilés", "ground":Color("67594e"), "detail":"Pins secs, poussière ocre et stèles brisées."},
	{"name":"Les Bois de l'Oubli", "ground":Color("4c5949"), "detail":"Cyprès sombres, racines et sanctuaires envahis."},
	{"name":"Les Marches de Cendre", "ground":Color("393941"), "detail":"Basalte, cendres et lumière volcanique."},
	{"name":"Le Seuil des Dieux", "ground":Color("777b83"), "detail":"Marbre pâle, colonnes et air raréfié."}
]
var terrain_material: StandardMaterial3D
var landmark_root: Node3D
var distant_ridge_root: Node3D
var guardian_root: Node3D
var guardian_nodes: Dictionary = {}
var guardian_animated_parts: Array[Dictionary] = []
var cliff_root: Node3D
var slope_rock_root: Node3D
var road_detail_root: Node3D
var path_detail_root: Node3D
var cliff_material: StandardMaterial3D
var current_zone := 0
var shared_materials: Dictionary = {}
var decorative_lights: Array[OmniLight3D] = []
var biome_texture: Texture2D
var biome_normal_texture: Texture2D

func build(_parent: Node) -> void:
	terrain_material = StandardMaterial3D.new()
	terrain_material.roughness = 0.95
	var path := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	# Le bord haut de la rampe doit dépasser le point de départ du rocher.
	# À 10 000 unités, l'extrémité se trouvait vers z = -51 : le rocher
	# démarrait à z = -1, hors de la surface et de sa collision.
	mesh.size = Vector3(9, 1.2, 12000)
	path.mesh = mesh
	path.position = Vector3(0, 0.6 + tan(deg_to_rad(8.0)) * 5001.0 - cos(deg_to_rad(8.0)) * 0.6, -5000)
	path.rotation.x = deg_to_rad(8)
	path.material_override = terrain_material
	add_child(path)
	var ramp_body := StaticBody3D.new()
	ramp_body.name = "MountainCollision"
	ramp_body.position = path.position
	ramp_body.rotation = path.rotation
	var ramp_collision := CollisionShape3D.new()
	var ramp_shape := BoxShape3D.new()
	ramp_shape.size = mesh.size
	ramp_collision.shape = ramp_shape
	var ramp_physics := PhysicsMaterial.new()
	ramp_physics.friction = 0.02
	ramp_physics.bounce = 0.0
	ramp_body.physics_material_override = ramp_physics
	ramp_body.add_child(ramp_collision)
	add_child(ramp_body)
	_build_path_details(path)
	var mountain := MeshInstance3D.new()
	var mountain_mesh := BoxMesh.new()
	mountain_mesh.size = Vector3(48, 24, 12000)
	mountain.mesh = mountain_mesh
	mountain.position = path.position - Vector3(0, 12.6, 0)
	mountain.rotation = path.rotation
	mountain.material_override = terrain_material
	add_child(mountain)
	landmark_root = Node3D.new()
	add_child(landmark_root)
	distant_ridge_root = Node3D.new()
	distant_ridge_root.name = "DistantMountainRidges"
	add_child(distant_ridge_root)
	cliff_root = Node3D.new()
	cliff_root.name = "SculptedCliffFaces"
	add_child(cliff_root)
	slope_rock_root = Node3D.new()
	slope_rock_root.name = "InstancedSlopeRocks"
	add_child(slope_rock_root)
	road_detail_root = Node3D.new()
	road_detail_root.name = "AncientRoadDetails"
	add_child(road_detail_root)
	set_zone(0)
	_build_guardians()

func get_zone_name() -> String:
	return str(ZONES[current_zone].name)

func get_zone_detail() -> String:
	return str(ZONES[current_zone].detail)

func recycle_landmarks(player_z: float) -> void:
	for index in range(landmark_root.get_child_count()):
		var landmark := landmark_root.get_child(index) as Node3D
		if landmark.global_position.z > player_z + 12.0:
			# Chaque repère reçoit une position distincte : ils ne s'empilent plus
			# lorsque plusieurs éléments sont recyclés pendant la même image.
			var recycled_z := player_z - 55.0 - float(index) * 7.5
			landmark.position.z = recycled_z
			landmark.position.y = 0.6 + (1.0 - recycled_z) * tan(deg_to_rad(8.0))
	for index in range(distant_ridge_root.get_child_count()):
		var ridge := distant_ridge_root.get_child(index) as Node3D
		if ridge.global_position.z > player_z + 18.0:
			var recycled_z := player_z - 48.0 - float(index) * 34.0
			ridge.position.z = recycled_z
			ridge.position.y = 0.6 + (1.0 - recycled_z) * tan(deg_to_rad(8.0))

func set_zone(index: int) -> void:
	var next_zone := clampi(index, 0, ZONES.size() - 1)
	if next_zone == current_zone and landmark_root.get_child_count() > 0:
		return
	current_zone = next_zone
	shared_materials.clear()
	decorative_lights.clear()
	biome_texture = _build_biome_texture(current_zone)
	biome_normal_texture = _build_biome_normal_texture(current_zone)
	var z: Dictionary = ZONES[current_zone]
	terrain_material.albedo_color = z.ground
	terrain_material.albedo_texture = biome_texture
	terrain_material.normal_enabled = true
	terrain_material.normal_texture = biome_normal_texture
	terrain_material.normal_scale = 0.28
	terrain_material.uv1_scale = Vector3(2.5, 320.0, 1.0)
	terrain_material.roughness = 0.78 if current_zone == 2 else 0.96
	terrain_material.emission_enabled = current_zone == 2
	terrain_material.emission = Color("211019") if current_zone == 2 else Color.BLACK
	terrain_material.emission_energy_multiplier = 0.22
	# Reconstruit les repères avec la palette du biome courant.
	for child in landmark_root.get_children():
		landmark_root.remove_child(child)
		child.queue_free()
	for i in range(8):
		_add_landmark(i)
	_add_monumental_gate()
	_rebuild_distant_ridges()
	_rebuild_cliff_faces()
	_rebuild_slope_rocks()
	_rebuild_road_details()
	print("Zone atteinte : ", z.name, " — ", z.detail)



func _add_monumental_gate() -> void:
	var gate := Node3D.new()
	gate.name = "MonumentalAscentGate"
	gate.position = Vector3(0.0, _surface_height(-105.0), -105.0)
	landmark_root.add_child(gate)
	var stone := _shared_material("stone")
	var dark := _shared_material("dark")
	var accent := _shared_material("flame")
	# Two massive piers frame the path without narrowing the physics corridor.
	for side in [-1.0, 1.0]:
		var pier := MeshInstance3D.new()
		var pier_mesh := CylinderMesh.new()
		pier_mesh.top_radius = 0.34
		pier_mesh.bottom_radius = 0.62
		pier_mesh.height = 5.1
		pier_mesh.radial_segments = 8
		pier_mesh.rings = 2
		pier.mesh = pier_mesh
		pier.position = Vector3(side * 5.25, 2.55, 0.0)
		pier.material_override = stone
		gate.add_child(pier)
		var base := MeshInstance3D.new()
		var base_mesh := BoxMesh.new()
		base_mesh.size = Vector3(1.35, 0.48, 1.25)
		base.mesh = base_mesh
		base.position = Vector3(side * 5.25, 0.25, 0.0)
		base.material_override = dark
		gate.add_child(base)
		var capital := MeshInstance3D.new()
		var capital_mesh := BoxMesh.new()
		capital_mesh.size = Vector3(1.2, 0.42, 1.15)
		capital.mesh = capital_mesh
		capital.position = Vector3(side * 5.25, 5.05, 0.0)
		capital.material_override = stone
		gate.add_child(capital)
		var sconce := MeshInstance3D.new()
		var sconce_mesh := SphereMesh.new()
		sconce_mesh.radius = 0.18
		sconce_mesh.height = 0.36
		sconce.mesh = sconce_mesh
		sconce.position = Vector3(side * 5.25, 4.42, -0.5)
		sconce.material_override = accent
		gate.add_child(sconce)
	var lintel := MeshInstance3D.new()
	var lintel_mesh := BoxMesh.new()
	lintel_mesh.size = Vector3(11.5, 0.72, 1.05)
	lintel.mesh = lintel_mesh
	lintel.position.y = 5.35
	lintel.material_override = stone
	gate.add_child(lintel)
	var upper_crown := MeshInstance3D.new()
	var crown_mesh := BoxMesh.new()
	crown_mesh.size = Vector3(8.8, 0.32, 0.82)
	upper_crown.mesh = crown_mesh
	upper_crown.position = Vector3(0.0, 5.88, 0.0)
	upper_crown.material_override = dark
	gate.add_child(upper_crown)
	var sigil_ring := MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.38
	ring_mesh.outer_radius = 0.52
	sigil_ring.mesh = ring_mesh
	sigil_ring.position = Vector3(0.0, 5.95, -0.58)
	sigil_ring.rotation.x = deg_to_rad(90.0)
	sigil_ring.material_override = accent
	gate.add_child(sigil_ring)
	var sigil_core := MeshInstance3D.new()
	var core_mesh := SphereMesh.new()
	core_mesh.radius = 0.22
	core_mesh.height = 0.44
	sigil_core.mesh = core_mesh
	sigil_core.position = Vector3(0.0, 5.95, -0.58)
	sigil_core.material_override = accent
	gate.add_child(sigil_core)

func _rebuild_distant_ridges() -> void:
	for child in distant_ridge_root.get_children():
		distant_ridge_root.remove_child(child)
		child.queue_free()
	var ridge_mat := _shared_material("ridge")
	var ridge_light_mat := _shared_material("ridge_light")
	# Six low-poly formations recycle behind the camera: fixed mesh count,
	# shared materials, no shadows and no per-frame geometry generation.
	for index in range(6):
		var group := Node3D.new()
		group.name = "Ridge_%02d" % index
		var side := -1.0 if index % 2 == 0 else 1.0
		var ridge_z := -48.0 - float(index) * 34.0
		group.position = Vector3(side * (24.5 + float(index % 3) * 2.0), 0.6 + (1.0 - ridge_z) * tan(deg_to_rad(8.0)), ridge_z)
		distant_ridge_root.add_child(group)
		for peak_index in range(3):
			var peak := MeshInstance3D.new()
			var peak_mesh := CylinderMesh.new()
			peak_mesh.top_radius = 0.08
			peak_mesh.bottom_radius = 7.0 + float((index + peak_index) % 3) * 2.0
			peak_mesh.height = 13.0 + float((index * 2 + peak_index) % 4) * 4.0
			peak_mesh.radial_segments = 5
			peak_mesh.rings = 1
			peak.mesh = peak_mesh
			peak.position = Vector3((float(peak_index) - 1.0) * 6.0, peak_mesh.height * 0.5 - 1.0, -float(peak_index) * 2.5)
			peak.rotation_degrees = Vector3(0.0, float((index * 37 + peak_index * 53) % 360), float(-7 + peak_index * 7))
			peak.material_override = ridge_light_mat if peak_index == 1 else ridge_mat
			peak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			group.add_child(peak)
		_add_distant_biome_landmark(group, index, ridge_mat, ridge_light_mat)

func _add_distant_biome_landmark(group: Node3D, index: int, ridge_mat: StandardMaterial3D, ridge_light_mat: StandardMaterial3D) -> void:
	match current_zone:
		0:
			var obelisk := MeshInstance3D.new()
			var obelisk_mesh := CylinderMesh.new()
			obelisk_mesh.top_radius = 0.035
			obelisk_mesh.bottom_radius = 0.82
			obelisk_mesh.height = 8.5 + float(index % 3)
			obelisk_mesh.radial_segments = 5
			obelisk.mesh = obelisk_mesh
			obelisk.position = Vector3(0.0, obelisk_mesh.height * 0.5, -2.0)
			obelisk.material_override = ridge_light_mat
			obelisk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			group.add_child(obelisk)
			var fallen := MeshInstance3D.new()
			var fallen_mesh := BoxMesh.new()
			fallen_mesh.size = Vector3(2.4, 0.42, 0.55)
			fallen.mesh = fallen_mesh
			fallen.position = Vector3(1.7, 0.7, 0.5)
			fallen.rotation.z = deg_to_rad(24.0)
			fallen.material_override = ridge_mat
			fallen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			group.add_child(fallen)
		1:
			var trunk := MeshInstance3D.new()
			var trunk_mesh := CylinderMesh.new()
			trunk_mesh.top_radius = 0.18
			trunk_mesh.bottom_radius = 0.46
			trunk_mesh.height = 10.0
			trunk_mesh.radial_segments = 6
			trunk.mesh = trunk_mesh
			trunk.position.y = 5.0
			trunk.material_override = ridge_mat
			trunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			group.add_child(trunk)
			for tier in range(3):
				var canopy := MeshInstance3D.new()
				var canopy_mesh := CylinderMesh.new()
				canopy_mesh.top_radius = 0.0
				canopy_mesh.bottom_radius = 3.5 - float(tier) * 0.75
				canopy_mesh.height = 4.2
				canopy_mesh.radial_segments = 6
				canopy.mesh = canopy_mesh
				canopy.position.y = 5.5 + float(tier) * 2.1
				canopy.material_override = ridge_light_mat if tier == 1 else ridge_mat
				canopy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				group.add_child(canopy)
		2:
			var spire := MeshInstance3D.new()
			var spire_mesh := CylinderMesh.new()
			spire_mesh.top_radius = 0.025
			spire_mesh.bottom_radius = 3.0
			spire_mesh.height = 13.0
			spire_mesh.radial_segments = 5
			spire.mesh = spire_mesh
			spire.position.y = 6.5
			spire.material_override = ridge_mat
			spire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			group.add_child(spire)
			var ember := MeshInstance3D.new()
			var ember_mesh := SphereMesh.new()
			ember_mesh.radius = 0.72
			ember_mesh.height = 1.2
			ember.mesh = ember_mesh
			ember.position = Vector3(0.0, 4.5, -0.5)
			ember.material_override = _shared_material("flame")
			ember.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			group.add_child(ember)
		3:
			for side in [-1.0, 1.0]:
				var column := MeshInstance3D.new()
				var column_mesh := CylinderMesh.new()
				column_mesh.top_radius = 0.3
				column_mesh.bottom_radius = 0.48
				column_mesh.height = 8.0
				column_mesh.radial_segments = 8
				column.mesh = column_mesh
				column.position = Vector3(side * 1.8, 4.0, 0.0)
				column.material_override = ridge_light_mat
				column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				group.add_child(column)
			var lintel := MeshInstance3D.new()
			var lintel_mesh := BoxMesh.new()
			lintel_mesh.size = Vector3(4.5, 0.62, 1.1)
			lintel.mesh = lintel_mesh
			lintel.position.y = 8.2
			lintel.material_override = ridge_light_mat
			lintel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			group.add_child(lintel)

func _process(_delta: float) -> void:
	var pulse_time := float(Time.get_ticks_msec()) * 0.003
	for index in range(decorative_lights.size()):
		var light := decorative_lights[index]
		if not is_instance_valid(light):
			continue
		var base_energy := float(light.get_meta("base_energy", light.light_energy))
		light.light_energy = base_energy * (0.88 + 0.14 * sin(pulse_time + float(index) * 1.71))
	if shared_materials.has("flame"):
		var flame_material := shared_materials["flame"] as StandardMaterial3D
		flame_material.emission_energy_multiplier = 1.3 + 0.18 * sin(pulse_time * 1.35)
	var guardian_time := float(Time.get_ticks_msec()) * 0.001
	for animation in guardian_animated_parts:
		var guardian_id := str(animation.get("guardian", ""))
		var statue := guardian_nodes.get(guardian_id) as Node3D
		var animated_node := animation.get("node") as Node3D
		if not is_instance_valid(statue) or not is_instance_valid(animated_node) or bool(statue.get_meta("defeated", false)):
			continue
		var phase := float(animation.get("phase", 0.0))
		match str(animation.get("kind", "")):
			"pulse":
				var base_scale: Vector3 = animation.get("base_scale", Vector3.ONE)
				animated_node.scale = base_scale * (1.0 + 0.055 * sin(guardian_time * 2.1 + phase))
			"snarl":
				animated_node.rotation.z = float(animation.get("base_rotation", 0.0)) + sin(guardian_time * 1.5 + phase) * 0.075
			"sway":
				animated_node.rotation.z = float(animation.get("base_rotation", 0.0)) + sin(guardian_time * 0.8 + phase) * 0.04
			"float":
				var base_scale: Vector3 = animation.get("base_scale", Vector3.ONE)
				animated_node.position.y = float(animation.get("base_y", 3.0)) + sin(guardian_time * 1.2 + phase) * 0.13
				animated_node.scale = base_scale * (1.0 + 0.045 * sin(guardian_time * 1.7 + phase))

func _add_omni_glow(parent: Node3D, local_position: Vector3, color: Color, energy: float, light_range: float) -> void:
	var glow := OmniLight3D.new()
	glow.position = local_position
	glow.light_color = color
	glow.light_energy = energy
	glow.omni_range = light_range
	glow.shadow_enabled = false
	glow.set_meta("base_energy", energy)
	parent.add_child(glow)
	decorative_lights.append(glow)

func _guardian_part(parent: Node3D, mesh: Mesh, local_position: Vector3, color: Color, metallic: float = 0.0, emissive: bool = false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = local_position
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.82
	material.metallic = metallic
	if emissive:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 1.2
	part.material_override = material
	parent.add_child(part)
	return part

func _build_guardians() -> void:
	guardian_animated_parts.clear()
	guardian_root = Node3D.new()
	guardian_root.name = "MountainGuardians"
	add_child(guardian_root)
	var guardian_data := [
		{"id":"Atlas", "distance":3000.0, "side":-1.0},
		{"id":"Cerberus", "distance":6000.0, "side":1.0},
		{"id":"AthenaSentinel", "distance":9000.0, "side":-1.0},
		{"id":"TartarusWarden", "distance":12000.0, "side":1.0}
	]
	for data in guardian_data:
		var distance := float(data.distance)
		var world_z := -distance * WORLD_Z_PER_METER
		var statue := Node3D.new()
		statue.name = str(data.id)
		statue.position = Vector3(float(data.side) * 5.2, _surface_height(world_z) + 0.65, world_z)
		statue.rotation.y = deg_to_rad(90.0 if float(data.side) < 0.0 else -90.0)
		guardian_root.add_child(statue)
		guardian_nodes[str(data.id)] = statue
		var base_mesh := CylinderMesh.new()
		base_mesh.top_radius = 0.82
		base_mesh.bottom_radius = 1.05
		base_mesh.height = 0.38
		base_mesh.radial_segments = 8
		_guardian_part(statue, base_mesh, Vector3(0.0, 0.19, 0.0), Color("4d4b4a"))
		match str(data.id):
			"Atlas":
				var body := CapsuleMesh.new()
				body.radius = 0.58
				body.height = 2.15
				_guardian_part(statue, body, Vector3(0.0, 1.58, 0.0), Color("777a80"))
				var head := SphereMesh.new()
				head.radius = 0.36
				head.height = 0.72
				_guardian_part(statue, head, Vector3(0.0, 2.95, -0.02), Color("8a8b8b"))
				for side in [-1.0, 1.0]:
					var arm := CapsuleMesh.new()
					arm.radius = 0.19
					arm.height = 1.8
					var arm_part := _guardian_part(statue, arm, Vector3(side * 0.86, 2.45, -0.05), Color("777a80"))
					arm_part.rotation.z = deg_to_rad(-side * 38.0)
					var wrist := SphereMesh.new()
					wrist.radius = 0.22
					wrist.height = 0.44
					_guardian_part(statue, wrist, Vector3(side * 0.92, 3.15, -0.08), Color("8a8b8b"))
				var orb := SphereMesh.new()
				orb.radius = 0.62
				orb.height = 1.24
				var orb_part := _guardian_part(statue, orb, Vector3(0.0, 4.05, -0.05), Color("d0a65e"), 0.45, true)
				guardian_animated_parts.append({"node":orb_part, "guardian":"Atlas", "kind":"pulse", "base_scale":orb_part.scale, "phase":0.0})
			"Cerberus":
				var body := CapsuleMesh.new()
				body.radius = 0.62
				body.height = 1.65
				var body_part := _guardian_part(statue, body, Vector3(0.0, 1.12, 0.12), Color("393238"))
				body_part.rotation.x = deg_to_rad(90.0)
				for head_index in range(3):
					var side := float(head_index - 1)
					var neck := CapsuleMesh.new()
					neck.radius = 0.2
					neck.height = 0.95
					var neck_part := _guardian_part(statue, neck, Vector3(side * 0.55, 1.78, -0.35), Color("51444a"))
					neck_part.rotation.z = deg_to_rad(-side * 18.0)
					var head := SphereMesh.new()
					head.radius = 0.36
					head.height = 0.72
					var head_part := _guardian_part(statue, head, Vector3(side * 0.58, 2.42, -0.48), Color("4a3c43"))
					guardian_animated_parts.append({"node":head_part, "guardian":"Cerberus", "kind":"snarl", "base_rotation":head_part.rotation.z, "phase":float(head_index) * 0.9})
					for eye_side in [-1.0, 1.0]:
						var eye := SphereMesh.new()
						eye.radius = 0.055
						eye.height = 0.08
						_guardian_part(statue, eye, Vector3(side * 0.58 + eye_side * 0.12, 2.48, -0.79), Color("ff634e"), 0.0, true)
			"AthenaSentinel":
				var torso := CapsuleMesh.new()
				torso.radius = 0.48
				torso.height = 1.85
				_guardian_part(statue, torso, Vector3(0.0, 1.62, 0.0), Color("c4c6c7"), 0.18)
				var head := SphereMesh.new()
				head.radius = 0.32
				head.height = 0.64
				_guardian_part(statue, head, Vector3(0.0, 2.82, -0.02), Color("b7a18a"))
				var helmet := CylinderMesh.new()
				helmet.top_radius = 0.08
				helmet.bottom_radius = 0.43
				helmet.height = 0.42
				_guardian_part(statue, helmet, Vector3(0.0, 3.15, 0.0), Color("a9844f"), 0.72)
				var shield := CylinderMesh.new()
				shield.top_radius = 0.68
				shield.bottom_radius = 0.68
				shield.height = 0.16
				var shield_part := _guardian_part(statue, shield, Vector3(-0.88, 1.8, -0.12), Color("a98b5b"), 0.72)
				shield_part.rotation.x = deg_to_rad(90.0)
				var spear := CylinderMesh.new()
				spear.top_radius = 0.035
				spear.bottom_radius = 0.055
				spear.height = 3.8
				var spear_part := _guardian_part(statue, spear, Vector3(0.98, 2.0, 0.0), Color("b9a06c"), 0.78)
				spear_part.rotation.z = deg_to_rad(-5.0)
				guardian_animated_parts.append({"node":spear_part, "guardian":"AthenaSentinel", "kind":"sway", "base_rotation":spear_part.rotation.z, "phase":0.7})
			"TartarusWarden":
				var body := CapsuleMesh.new()
				body.radius = 0.58
				body.height = 1.9
				_guardian_part(statue, body, Vector3(0.0, 1.62, 0.0), Color("302b39"))
				var hood := SphereMesh.new()
				hood.radius = 0.5
				hood.height = 0.95
				_guardian_part(statue, hood, Vector3(0.0, 2.85, 0.02), Color("24222d"))
				var face := SphereMesh.new()
				face.radius = 0.24
				face.height = 0.42
				_guardian_part(statue, face, Vector3(0.0, 2.76, -0.42), Color("c0b9a8"))
				var flame := SphereMesh.new()
				flame.radius = 0.48
				flame.height = 0.9
				var flame_part := _guardian_part(statue, flame, Vector3(0.78, 3.0, 0.0), Color("6f8fe0"), 0.0, true)
				guardian_animated_parts.append({"node":flame_part, "guardian":"TartarusWarden", "kind":"float", "base_y":flame_part.position.y, "base_scale":flame_part.scale, "phase":1.4})
		var title := "ATLAS"
		var sigil_color := Color("d0a65e")
		match str(data.id):
			"Cerberus":
				title = "CERBÈRE"
				sigil_color = Color("ff634e")
			"AthenaSentinel":
				title = "SENTINELLE D’ATHÉNA"
				sigil_color = Color("d4bd86")
			"TartarusWarden":
				title = "GARDIEN DU TARTARE"
				sigil_color = Color("6f8fe0")
		var ring_mesh := TorusMesh.new()
		ring_mesh.inner_radius = 0.86
		ring_mesh.outer_radius = 1.02
		ring_mesh.rings = 24
		ring_mesh.ring_segments = 8
		var ring := _guardian_part(statue, ring_mesh, Vector3(0.0, 0.42, 0.0), sigil_color, 0.25, true)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var nameplate := Label3D.new()
		nameplate.text = title
		nameplate.font_size = 42
		nameplate.pixel_size = 0.005
		nameplate.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		nameplate.position = Vector3(0.0, 5.35, 0.0)
		nameplate.modulate = Color("f1dfbd")
		nameplate.outline_size = 8
		nameplate.outline_modulate = Color(0.02, 0.02, 0.025, 0.92)
		statue.add_child(nameplate)
		_add_omni_glow(statue, Vector3(0.0, 3.0, 0.0), sigil_color, 0.34, 6.0)

func set_guardian_defeated(guardian_id: String) -> void:
	if not guardian_nodes.has(guardian_id):
		return
	var statue := guardian_nodes[guardian_id] as Node3D
	if not is_instance_valid(statue) or bool(statue.get_meta("defeated", false)):
		return
	statue.set_meta("defeated", true)
	statue.scale = Vector3(1.0, 0.97, 1.0)
	for child in statue.get_children():
		if child is OmniLight3D:
			var light := child as OmniLight3D
			var base_energy := float(light.get_meta("base_energy", light.light_energy))
			light.set_meta("base_energy", base_energy * 0.22)
			light.light_energy = base_energy * 0.22
		elif child is Label3D:
			(child as Label3D).modulate = Color("aaa49a")
		elif child is MeshInstance3D:
			var part := child as MeshInstance3D
			var material := part.material_override as StandardMaterial3D
			if material != null:
				material.albedo_color = material.albedo_color.lerp(Color("77747a"), 0.42)
				if material.emission_enabled:
					material.emission_energy_multiplier *= 0.22
	var rubble_mesh := SphereMesh.new()
	rubble_mesh.radius = 0.28
	rubble_mesh.height = 0.42
	var rubble := MeshInstance3D.new()
	rubble.mesh = rubble_mesh
	rubble.position = Vector3(0.9 if guardian_id in ["Atlas", "AthenaSentinel"] else -0.9, 0.28, 0.3)
	rubble.scale = Vector3(1.2, 0.65, 0.85)
	var rubble_material := StandardMaterial3D.new()
	rubble_material.albedo_color = Color("77747a")
	rubble_material.roughness = 1.0
	rubble.material_override = rubble_material
	rubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	statue.add_child(rubble)

func reset_guardians() -> void:
	if is_instance_valid(guardian_root):
		for guardian_variant in guardian_nodes.values():
			var guardian := guardian_variant as Node3D
			if is_instance_valid(guardian):
				for child in guardian.get_children():
					if child is OmniLight3D:
						decorative_lights.erase(child)
		guardian_root.queue_free()
	guardian_nodes.clear()
	guardian_animated_parts.clear()
	_build_guardians()

func _build_path_details(path: MeshInstance3D) -> void:
	path_detail_root = Node3D.new()
	path_detail_root.name = "WornRoadSurface"
	path_detail_root.position = path.position
	path_detail_root.rotation = path.rotation
	add_child(path_detail_root)
	var edge_material := StandardMaterial3D.new()
	edge_material.albedo_color = Color("51463e")
	edge_material.roughness = 1.0
	var edge_mesh := BoxMesh.new()
	edge_mesh.size = Vector3(0.22, 0.22, 12000.0)
	for side in [-1.0, 1.0]:
		var edge := MeshInstance3D.new()
		edge.mesh = edge_mesh
		edge.position = Vector3(side * 4.38, 0.62, 0.0)
		edge.material_override = edge_material
		edge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		path_detail_root.add_child(edge)
	var paving_mesh := BoxMesh.new()
	paving_mesh.size = Vector3(1.0, 0.055, 1.0)
	var paving_multi := MultiMesh.new()
	paving_multi.transform_format = MultiMesh.TRANSFORM_3D
	paving_multi.use_colors = true
	paving_multi.mesh = paving_mesh
	paving_multi.instance_count = 760
	var rng := RandomNumberGenerator.new()
	rng.seed = 110011
	for index in range(paving_multi.instance_count):
		var width := rng.randf_range(0.25, 1.35)
		var depth := rng.randf_range(0.3, 1.8)
		var scale := Vector3(width, rng.randf_range(0.45, 0.9), depth)
		var x := rng.randf_range(-3.85, 3.85)
		var world_z := rng.randf_range(-5990.0, 5990.0)
		var y := 0.62 + rng.randf_range(0.0, 0.025)
		var basis := Basis.IDENTITY.scaled(scale).rotated(Vector3.UP, rng.randf_range(-0.18, 0.18))
		paving_multi.set_instance_transform(index, Transform3D(basis, Vector3(x, y, world_z)))
		var stone_tone := rng.randf_range(0.78, 1.16)
		paving_multi.set_instance_color(index, Color(stone_tone, stone_tone * 0.97, stone_tone * 0.91, 1.0))
	var paving := MultiMeshInstance3D.new()
	paving.name = "WeatheredPaving"
	paving.multimesh = paving_multi
	var paving_material := StandardMaterial3D.new()
	paving_material.albedo_color = Color("786b5d")
	paving_material.roughness = 1.0
	paving_material.vertex_color_use_as_albedo = true
	paving.material_override = paving_material
	paving.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	path_detail_root.add_child(paving)
	var track_material := StandardMaterial3D.new()
	track_material.albedo_color = Color("51483f")
	track_material.roughness = 1.0
	for side in [-1.0, 1.0]:
		var track := MeshInstance3D.new()
		var track_mesh := BoxMesh.new()
		track_mesh.size = Vector3(0.12, 0.012, 12000.0)
		track.mesh = track_mesh
		track.position = Vector3(side * 1.12, 0.635, 0.0)
		track.material_override = track_material
		track.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		path_detail_root.add_child(track)

func _surface_height(world_z: float) -> float:
	return 0.6 + (1.0 - world_z) * tan(deg_to_rad(8.0))

func _terrain_vertex_height(x: float, world_z: float, side: float, noise: FastNoiseLite, detail_noise: FastNoiseLite) -> float:
	var u := clampf((absf(x) - 4.5) / 31.5, 0.0, 1.0)
	var broad := noise.get_noise_2d(x * 0.075, world_z * 0.012)
	var detail := detail_noise.get_noise_2d(x * 0.22, world_z * 0.045)
	var ridge_profile := -0.7 - u * 7.5 + sin(u * PI) * 10.5
	var broken_ridge := sin(world_z * 0.018 + side * 1.7) * (1.2 + u * 2.2)
	return _surface_height(world_z) + ridge_profile + broad * (1.1 + u * 2.0) + detail * 0.42 + broken_ridge

func _rebuild_cliff_faces() -> void:
	for child in cliff_root.get_children():
		child.queue_free()
	# Continuous noise heightfield skirt; the main ramp keeps its stable collider.
	var noise := FastNoiseLite.new()
	noise.seed = 71391 + current_zone * 997
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.72
	noise.fractal_octaves = 4
	noise.fractal_gain = 0.52
	noise.fractal_lacunarity = 2.0
	var detail_noise := FastNoiseLite.new()
	detail_noise.seed = 99173 + current_zone * 431
	detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	detail_noise.frequency = 1.35
	detail_noise.fractal_octaves = 2
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inner_tint := _palette("ridge_light")
	var outer_tint := _palette("ridge")
	var shadow_tint := _palette("dark")
	var z_steps := 505
	var x_steps := 18
	for side in [-1.0, 1.0]:
		for zi in range(z_steps):
			var z0 := 120.0 - float(zi) * 24.0
			var z1 := maxf(-12000.0, z0 - 24.0)
			for xi in range(x_steps):
				var u0 := float(xi) / float(x_steps)
				var u1 := float(xi + 1) / float(x_steps)
				var x0: float = side * (4.58 + u0 * 31.5)
				var x1: float = side * (4.58 + u1 * 31.5)
				var p00 := Vector3(x0, _terrain_vertex_height(x0, z0, side, noise, detail_noise), z0)
				var p10 := Vector3(x1, _terrain_vertex_height(x1, z0, side, noise, detail_noise), z0)
				var p01 := Vector3(x0, _terrain_vertex_height(x0, z1, side, noise, detail_noise), z1)
				var p11 := Vector3(x1, _terrain_vertex_height(x1, z1, side, noise, detail_noise), z1)
				var tint0 := inner_tint.lerp(outer_tint, u0 * 0.72)
				var tint1 := inner_tint.lerp(outer_tint, u1 * 0.72)
				if u0 > 0.72:
					tint0 = tint0.lerp(shadow_tint, (u0 - 0.72) * 0.8)
				if u1 > 0.72:
					tint1 = tint1.lerp(shadow_tint, (u1 - 0.72) * 0.8)
				var points: Array[Vector3]
				var colors: Array[Color]
				if side > 0.0:
					points = [p00, p10, p11, p00, p11, p01]
					colors = [tint0, tint1, tint1, tint0, tint1, tint0]
				else:
					points = [p00, p11, p10, p00, p01, p11]
					colors = [tint0, tint1, tint1, tint0, tint0, tint1]
				for vertex_index in range(6):
					if not points[vertex_index].is_finite():
						push_warning("Sommet de terrain non fini ignoré.")
						continue
					surface.set_uv(Vector2(points[vertex_index].x * 0.045, points[vertex_index].z * 0.018))
					surface.set_color(colors[vertex_index])
					surface.add_vertex(points[vertex_index])
	surface.generate_normals()
	var terrain_material := StandardMaterial3D.new()
	terrain_material.vertex_color_use_as_albedo = true
	terrain_material.roughness = 1.0
	terrain_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	terrain_material.normal_enabled = true
	terrain_material.normal_texture = biome_normal_texture
	terrain_material.normal_scale = 0.12
	var terrain_mesh := MeshInstance3D.new()
	terrain_mesh.name = "ContinuousNoiseMountainTerrain"
	terrain_mesh.mesh = surface.commit()
	terrain_mesh.material_override = terrain_material
	terrain_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	terrain_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	cliff_root.add_child(terrain_mesh)

func _rebuild_slope_rocks() -> void:
	for child in slope_rock_root.get_children():
		child.queue_free()
	var rock_mesh := SphereMesh.new()
	rock_mesh.radius = 0.72
	rock_mesh.height = 1.18
	rock_mesh.radial_segments = 6
	rock_mesh.rings = 3
	var rock_noise := FastNoiseLite.new()
	rock_noise.seed = 71391 + current_zone * 997
	rock_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	rock_noise.frequency = 0.72
	rock_noise.fractal_octaves = 4
	rock_noise.fractal_gain = 0.52
	rock_noise.fractal_lacunarity = 2.0
	var rock_detail_noise := FastNoiseLite.new()
	rock_detail_noise.seed = 99173 + current_zone * 431
	rock_detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	rock_detail_noise.frequency = 1.35
	rock_detail_noise.fractal_octaves = 2
	var rock_material := StandardMaterial3D.new()
	rock_material.albedo_color = Color.WHITE
	rock_material.roughness = 1.0
	rock_material.vertex_color_use_as_albedo = true
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = rock_mesh
	multimesh.instance_count = 440
	var rng := RandomNumberGenerator.new()
	rng.seed = 110066 + current_zone * 7919
	for index in range(multimesh.instance_count):
		var side := -1.0 if index % 2 == 0 else 1.0
		var world_z := rng.randf_range(-11900.0, 80.0)
		var x_offset := rng.randf_range(5.8, 24.0)
		var x := side * x_offset
		var terrain_y := _terrain_vertex_height(x, world_z, side, rock_noise, rock_detail_noise) + 0.10
		var scale := Vector3(rng.randf_range(0.55, 1.8), rng.randf_range(0.45, 1.15), rng.randf_range(0.55, 1.65))
		var basis := Basis.IDENTITY.scaled(scale).rotated(Vector3.UP, rng.randf_range(0.0, TAU))
		multimesh.set_instance_transform(index, Transform3D(basis, Vector3(x, terrain_y, world_z)))
		var rock_tone := rng.randf_range(0.72, 1.18)
		multimesh.set_instance_color(index, Color(rock_tone, rock_tone * 0.98, rock_tone * 0.94, 1.0))
	var rocks := MultiMeshInstance3D.new()
	rocks.name = "ScatteredLowPolyBoulders"
	rocks.multimesh = multimesh
	rocks.material_override = rock_material
	rocks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	slope_rock_root.add_child(rocks)

func _build_biome_texture(zone_index: int) -> Texture2D:
	# Small deterministic grayscale texture; the material palette supplies each biome tint.
	var noise := FastNoiseLite.new()
	noise.seed = 110700 + zone_index * 7919
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.055
	noise.fractal_octaves = 4
	noise.fractal_gain = 0.52
	noise.fractal_lacunarity = 2.0
	var image := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in range(128):
		for x in range(128):
			var sample := noise.get_noise_2d(float(x), float(y))
			var grain := sin(float(x) * 0.47 + sin(float(y) * 0.23)) * 0.025
			var value := clampf(0.68 + sample * 0.25 + grain, 0.28, 1.0)
			image.set_pixel(x, y, Color(value, value * 0.985, value * 0.96, 1.0))
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func _build_biome_normal_texture(zone_index: int) -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.seed = 110700 + zone_index * 7919
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	noise.frequency = 0.055
	noise.fractal_octaves = 4
	noise.fractal_gain = 0.52
	noise.fractal_lacunarity = 2.0
	var image := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in range(128):
		for x in range(128):
			var dx := noise.get_noise_2d(float(x + 1), float(y)) - noise.get_noise_2d(float(x - 1), float(y))
			var dy := noise.get_noise_2d(float(x), float(y + 1)) - noise.get_noise_2d(float(x), float(y - 1))
			var normal := Vector3(-dx * 3.0, -dy * 3.0, 1.0).normalized()
			image.set_pixel(x, y, Color(normal.x * 0.5 + 0.5, normal.y * 0.5 + 0.5, normal.z * 0.5 + 0.5, 1.0))
	image.generate_mipmaps(true)
	return ImageTexture.create_from_image(image)


func _rebuild_road_details() -> void:
	for child in road_detail_root.get_children():
		child.queue_free()
	# Broken curb blocks add scale and a readable edge to the existing worn paving.
	var curb_mesh := BoxMesh.new()
	curb_mesh.size = Vector3(0.52, 0.24, 2.2)
	var curb_multimesh := MultiMesh.new()
	curb_multimesh.transform_format = MultiMesh.TRANSFORM_3D
	curb_multimesh.mesh = curb_mesh
	curb_multimesh.instance_count = 2400
	for index in range(1200):
		var world_z := -5.0 - float(index) * 10.0
		for side_index in range(2):
			var side := -1.0 if side_index == 0 else 1.0
			var x := side * 4.28
			var y := _surface_height(world_z) + 0.12
			var rotation := Basis(Vector3.RIGHT, deg_to_rad(8.0)).rotated(Vector3.UP, deg_to_rad(float((index * 17 + side_index * 11) % 9) - 4.0))
			var scale := Vector3(1.0 + float(index % 3) * 0.08, 0.8 + float(index % 4) * 0.07, 0.9 + float(index % 5) * 0.06)
			curb_multimesh.set_instance_transform(index * 2 + side_index, Transform3D(rotation.scaled(scale), Vector3(x, y, world_z)))
	var curb := MultiMeshInstance3D.new()
	curb.name = "WornRoadKerbs"
	curb.multimesh = curb_multimesh
	curb.material_override = _shared_material("curb")
	curb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	road_detail_root.add_child(curb)

func _palette(role: String) -> Color:
	match current_zone:
		1:
			match role:
				"paving_a": return Color("526354")
				"paving_b": return Color("3e4c40")
				"curb": return Color("59664f")
				"ridge": return Color("34463e")
				"ridge_light": return Color("60745f")
				"stone": return Color("78836c")
				"dark": return Color("414b3c")
				"wood": return Color("454d3b")
				"flame": return Color("b8d28a")
		2:
			match role:
				"paving_a": return Color("50434a")
				"paving_b": return Color("3d333c")
				"curb": return Color("65505a")
				"ridge": return Color("352b38")
				"ridge_light": return Color("65404a")
				"stone": return Color("625a62")
				"dark": return Color("302a34")
				"wood": return Color("493538")
				"flame": return Color("ff542e")
		3:
			match role:
				"paving_a": return Color("a6adbb")
				"paving_b": return Color("8994a6")
				"curb": return Color("aeb8c9")
				"ridge": return Color("46546b")
				"ridge_light": return Color("8295b0")
				"stone": return Color("c2c6ce")
				"dark": return Color("747d8d")
				"wood": return Color("9296a0")
				"flame": return Color("b9e8ff")
	if role == "paving_a": return Color("827365")
	if role == "paving_b": return Color("6c6055")
	if role == "curb": return Color("8b7b6a")
	if role == "ridge": return Color("51483f")
	if role == "ridge_light": return Color("75685b")
	return Color("8a7767") if role == "stone" else Color("49443f") if role == "dark" else Color("514237") if role == "wood" else Color("ff9b52")

func _add_brazier(parent: Node3D, local_position: Vector3) -> void:
	var dark_stone := _shared_material("dark")
	var bronze := _shared_material("wood")
	var pedestal := MeshInstance3D.new()
	var pedestal_mesh := CylinderMesh.new()
	pedestal_mesh.top_radius = 0.16
	pedestal_mesh.bottom_radius = 0.25
	pedestal_mesh.height = 0.62
	pedestal_mesh.radial_segments = 8
	pedestal.mesh = pedestal_mesh
	pedestal.position = local_position + Vector3(0.0, 0.31, 0.0)
	pedestal.material_override = dark_stone
	parent.add_child(pedestal)
	var bowl := MeshInstance3D.new()
	var bowl_mesh := CylinderMesh.new()
	bowl_mesh.top_radius = 0.34
	bowl_mesh.bottom_radius = 0.19
	bowl_mesh.height = 0.24
	bowl_mesh.radial_segments = 9
	bowl.mesh = bowl_mesh
	bowl.position = local_position + Vector3(0.0, 0.72, 0.0)
	bowl.material_override = bronze
	parent.add_child(bowl)
	var ember := GPUParticles3D.new()
	ember.name = "LivingBrazierFlame"
	ember.amount = 18
	ember.lifetime = 0.9
	ember.explosiveness = 0.0
	ember.emitting = true
	ember.position = local_position + Vector3(0.0, 0.91, 0.0)
	ember.visibility_aabb = AABB(Vector3(-0.65, -0.15, -0.65), Vector3(1.3, 1.8, 1.3))
	var particle_material := ParticleProcessMaterial.new()
	particle_material.direction = Vector3(0.0, 1.0, 0.0)
	particle_material.spread = 16.0
	particle_material.initial_velocity_min = 0.35
	particle_material.initial_velocity_max = 1.0
	particle_material.gravity = Vector3(0.0, 0.18, 0.0)
	particle_material.scale_min = 0.055
	particle_material.scale_max = 0.13
	particle_material.color = _palette("flame")
	ember.process_material = particle_material
	var ember_mesh := SphereMesh.new()
	ember_mesh.radius = 0.12
	ember_mesh.height = 0.24
	ember.draw_pass_1 = ember_mesh
	ember.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ember)
	_add_omni_glow(parent, local_position + Vector3(0.0, 0.95, 0.0), _palette("flame"), 0.48, 5.5)

func _add_landmark(index: int) -> void:
	var root := Node3D.new()
	var landmark_z := -index * 7.5 - 2.0
	root.position = Vector3(-5.4 if index % 2 == 0 else 5.4, 0.6 + (1.0 - landmark_z) * tan(deg_to_rad(8.0)), landmark_z)
	landmark_root.add_child(root)
	var stone_mat := _shared_material("stone")
	var dark_mat := _shared_material("dark")
	var wood_mat := _shared_material("wood")
	if index % 4 == 2:
		_add_brazier(root, Vector3.ZERO)

	if index % 8 == 6:
		# Monumental broken gateway: a readable landmark at the edge of the road.
		for side in [-1.0, 1.0]:
			var footing := MeshInstance3D.new()
			var footing_mesh := BoxMesh.new()
			footing_mesh.size = Vector3(0.9, 0.34, 1.0)
			footing.mesh = footing_mesh
			footing.position = Vector3(side * 1.2, 0.17, 0.0)
			footing.material_override = dark_mat
			root.add_child(footing)
			var column := MeshInstance3D.new()
			var column_mesh := CylinderMesh.new()
			column_mesh.top_radius = 0.25
			column_mesh.bottom_radius = 0.36
			column_mesh.height = 3.8
			column.mesh = column_mesh
			column.position = Vector3(side * 1.2, 2.15, 0.0)
			column.material_override = stone_mat
			root.add_child(column)
			var capital := MeshInstance3D.new()
			var capital_mesh := BoxMesh.new()
			capital_mesh.size = Vector3(0.82, 0.22, 0.88)
			capital.mesh = capital_mesh
			capital.position = Vector3(side * 1.2, 4.12, 0.0)
			capital.material_override = stone_mat
			root.add_child(capital)
		var lintel := MeshInstance3D.new()
		var lintel_mesh := BoxMesh.new()
		lintel_mesh.size = Vector3(3.2, 0.48, 0.82)
		lintel.mesh = lintel_mesh
		lintel.position = Vector3(0.0, 4.32, 0.0)
		lintel.material_override = stone_mat
		root.add_child(lintel)
		var broken_beam := MeshInstance3D.new()
		var broken_mesh := BoxMesh.new()
		broken_mesh.size = Vector3(1.45, 0.28, 0.72)
		broken_beam.mesh = broken_mesh
		broken_beam.position = Vector3(0.88, 4.66, 0.0)
		broken_beam.rotation.z = deg_to_rad(13.0)
		broken_beam.material_override = dark_mat
		root.add_child(broken_beam)
		var sigil := MeshInstance3D.new()
		var sigil_mesh := SphereMesh.new()
		sigil_mesh.radius = 0.22
		sigil_mesh.height = 0.38
		sigil.mesh = sigil_mesh
		sigil.position = Vector3(0.0, 4.9, 0.0)
		sigil.material_override = _shared_material("flame")
		root.add_child(sigil)
		_add_omni_glow(root, Vector3(0.0, 4.85, 0.0), _palette("flame"), 0.72, 7.0)
		return
	if index % 8 == 7:
		# A tall votive stele gives the approach a second landmark silhouette.
		var plinth := MeshInstance3D.new()
		var plinth_mesh := BoxMesh.new()
		plinth_mesh.size = Vector3(1.5, 0.48, 1.35)
		plinth.mesh = plinth_mesh
		plinth.position.y = 0.24
		plinth.material_override = dark_mat
		root.add_child(plinth)
		var stele := MeshInstance3D.new()
		var stele_mesh := CylinderMesh.new()
		stele_mesh.top_radius = 0.06
		stele_mesh.bottom_radius = 0.58
		stele_mesh.height = 4.7
		stele.mesh = stele_mesh
		stele.position.y = 2.7
		stele.material_override = stone_mat
		root.add_child(stele)
		var crown := MeshInstance3D.new()
		var crown_mesh := BoxMesh.new()
		crown_mesh.size = Vector3(0.92, 0.24, 0.92)
		crown.mesh = crown_mesh
		crown.position.y = 5.05
		crown.material_override = dark_mat
		root.add_child(crown)
		var relic := MeshInstance3D.new()
		var relic_mesh := SphereMesh.new()
		relic_mesh.radius = 0.2
		relic_mesh.height = 0.4
		relic.mesh = relic_mesh
		relic.position = Vector3(0.0, 5.38, 0.0)
		relic.material_override = _shared_material("flame")
		root.add_child(relic)
		_add_omni_glow(root, Vector3(0.0, 5.3, 0.0), _palette("flame"), 0.82, 8.0)
		return
	# Chaque biome possède des silhouettes propres, pas seulement une teinte.
	if current_zone == 1 and index % 4 == 1:
		var trunk := MeshInstance3D.new()
		var trunk_mesh := CylinderMesh.new()
		trunk_mesh.top_radius = 0.12
		trunk_mesh.bottom_radius = 0.22
		trunk_mesh.height = 2.4
		trunk.mesh = trunk_mesh
		trunk.position.y = 1.2
		trunk.material_override = wood_mat
		root.add_child(trunk)
		for tier in range(3):
			var crown := MeshInstance3D.new()
			var crown_mesh := CylinderMesh.new()
			crown_mesh.top_radius = 0.0
			crown_mesh.bottom_radius = 1.05 - float(tier) * 0.22
			crown_mesh.height = 1.35
			crown.mesh = crown_mesh
			crown.position.y = 1.65 + float(tier) * 0.55
			crown.material_override = dark_mat
			root.add_child(crown)
		return

	if current_zone == 0 and index % 4 == 0:
		var obelisk := MeshInstance3D.new()
		var obelisk_mesh := CylinderMesh.new()
		obelisk_mesh.top_radius = 0.035
		obelisk_mesh.bottom_radius = 0.42
		obelisk_mesh.height = 3.6
		obelisk.mesh = obelisk_mesh
		obelisk.position.y = 1.8
		obelisk.material_override = dark_mat
		root.add_child(obelisk)
		var crown := MeshInstance3D.new()
		var crown_mesh := BoxMesh.new()
		crown_mesh.size = Vector3(0.72, 0.16, 0.72)
		crown.mesh = crown_mesh
		crown.position.y = 3.15
		crown.material_override = stone_mat
		root.add_child(crown)
		var sigil := MeshInstance3D.new()
		var sigil_mesh := SphereMesh.new()
		sigil_mesh.radius = 0.16
		sigil_mesh.height = 0.32
		sigil.mesh = sigil_mesh
		sigil.position = Vector3(0.0, 3.42, 0.0)
		sigil.material_override = _shared_material("flame")
		root.add_child(sigil)
		return

	if current_zone == 2 and index % 4 != 3:
		for shard_index in range(3):
			var shard := MeshInstance3D.new()
			var shard_mesh := CylinderMesh.new()
			shard_mesh.top_radius = 0.04
			shard_mesh.bottom_radius = 0.42 + float(shard_index % 2) * 0.16
			shard_mesh.height = 1.8 + float(shard_index % 2) * 0.8
			shard.mesh = shard_mesh
			shard.position = Vector3(-0.55 + float(shard_index) * 0.55, shard_mesh.height * 0.5, 0.0)
			shard.rotation_degrees = Vector3(0.0, 0.0, -8.0 + float(shard_index) * 8.0)
			shard.material_override = stone_mat if shard_index == 1 else dark_mat
			root.add_child(shard)
		var lava_vein := MeshInstance3D.new()
		var lava_mesh := SphereMesh.new()
		lava_mesh.radius = 0.62
		lava_mesh.height = 0.22
		lava_vein.mesh = lava_mesh
		lava_vein.position = Vector3(0.0, 0.12, -0.18)
		lava_vein.scale = Vector3(1.35, 0.8, 0.9)
		lava_vein.material_override = _shared_material("flame")
		root.add_child(lava_vein)
		_add_omni_glow(root, Vector3(0.0, 0.55, -0.18), _palette("flame"), 0.58, 5.5)
		return

	if current_zone == 3 and index % 4 == 0:
		var column := MeshInstance3D.new()
		var column_mesh := CylinderMesh.new()
		column_mesh.top_radius = 0.28
		column_mesh.bottom_radius = 0.38
		column_mesh.height = 3.8
		column.mesh = column_mesh
		column.position.y = 1.9
		column.material_override = stone_mat
		root.add_child(column)
		var second_column := MeshInstance3D.new()
		var second_mesh := CylinderMesh.new()
		second_mesh.top_radius = 0.24
		second_mesh.bottom_radius = 0.32
		second_mesh.height = 3.0
		second_column.mesh = second_mesh
		second_column.position = Vector3(1.35, 1.5, 0.0)
		second_column.material_override = stone_mat
		root.add_child(second_column)
		var lintel := MeshInstance3D.new()
		var lintel_mesh := BoxMesh.new()
		lintel_mesh.size = Vector3(2.0, 0.32, 0.75)
		lintel.mesh = lintel_mesh
		lintel.position = Vector3(0.68, 3.45, 0.0)
		lintel.material_override = stone_mat
		root.add_child(lintel)
		var capital := MeshInstance3D.new()
		var capital_mesh := BoxMesh.new()
		capital_mesh.size = Vector3(1.0, 0.28, 1.0)
		capital.mesh = capital_mesh
		capital.position.y = 3.9
		capital.material_override = stone_mat
		root.add_child(capital)
		return

	if index % 4 == 0:
		var pillar := MeshInstance3D.new()
		var pillar_mesh := BoxMesh.new()
		pillar_mesh.size = Vector3(0.65, 2.8, 0.65)
		pillar.mesh = pillar_mesh
		pillar.position.y = 1.4
		pillar.material_override = stone_mat
		root.add_child(pillar)
		var cap := MeshInstance3D.new()
		var cap_mesh := BoxMesh.new()
		cap_mesh.size = Vector3(1.0, 0.25, 1.0)
		cap.mesh = cap_mesh
		cap.position.y = 2.85
		cap.material_override = stone_mat
		root.add_child(cap)
	elif index % 4 == 1:
		var trunk := MeshInstance3D.new()
		var trunk_mesh := CylinderMesh.new()
		trunk_mesh.top_radius = 0.13
		trunk_mesh.bottom_radius = 0.24
		trunk_mesh.height = 2.8
		trunk.mesh = trunk_mesh
		trunk.position.y = 1.4
		trunk.rotation.z = deg_to_rad(9.0)
		trunk.material_override = wood_mat
		root.add_child(trunk)
		for branch_index in range(3):
			var branch := MeshInstance3D.new()
			var branch_mesh := CylinderMesh.new()
			branch_mesh.top_radius = 0.055
			branch_mesh.bottom_radius = 0.11
			branch_mesh.height = 1.15
			branch.mesh = branch_mesh
			branch.position = Vector3(-0.3 + float(branch_index) * 0.3, 1.7 + float(branch_index) * 0.35, 0.0)
			branch.rotation_degrees = Vector3(0.0, 0.0, -48.0 if branch_index % 2 == 0 else 48.0)
			branch.material_override = wood_mat
			root.add_child(branch)
	elif index % 4 == 2:
		for rock_index in range(4):
			var boulder_prop := MeshInstance3D.new()
			var rock_mesh := SphereMesh.new()
			rock_mesh.radius = 0.65
			rock_mesh.height = 1.1
			boulder_prop.mesh = rock_mesh
			boulder_prop.position = Vector3(-0.65 + float(rock_index % 2) * 0.85, 0.38 + float(rock_index % 2) * 0.12, -0.3 + float(rock_index / 2) * 0.65)
			boulder_prop.scale = Vector3(1.1, 0.8, 0.9)
			boulder_prop.material_override = dark_mat if rock_index % 2 == 0 else stone_mat
			root.add_child(boulder_prop)
	else:
		var base := MeshInstance3D.new()
		var base_mesh := CylinderMesh.new()
		base_mesh.top_radius = 0.24
		base_mesh.bottom_radius = 0.38
		base_mesh.height = 1.1
		base.mesh = base_mesh
		base.position.y = 0.55
		base.material_override = stone_mat
		root.add_child(base)
		var flame := MeshInstance3D.new()
		var flame_mesh := SphereMesh.new()
		flame_mesh.radius = 0.22
		flame_mesh.height = 0.5
		flame.mesh = flame_mesh
		flame.position.y = 1.35
		var flame_mat := _shared_material("flame")
		flame.material_override = flame_mat
		root.add_child(flame)
		_add_omni_glow(root, Vector3(0.0, 1.35, 0.0), _palette("flame"), 0.48, 4.5)

func _shared_material(role: String) -> StandardMaterial3D:
	if shared_materials.has(role):
		return shared_materials[role] as StandardMaterial3D
	var material := StandardMaterial3D.new()
	material.albedo_color = _palette(role)
	material.albedo_texture = biome_texture
	material.uv1_scale = Vector3(2.0, 2.0, 1.0)
	if role != "flame" and biome_normal_texture != null:
		material.normal_enabled = true
		material.normal_texture = biome_normal_texture
		material.normal_scale = 0.2
	material.roughness = 1.0
	if role == "flame":
		material.emission_enabled = true
		material.emission = _palette("flame")
		material.emission_energy_multiplier = 1.4
	shared_materials[role] = material
	return material

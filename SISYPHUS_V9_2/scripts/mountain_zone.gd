extends Node3D

const ZONES := [
	{"name":"Le Sentier des Exilés", "ground":Color("67594e"), "detail":"Pins secs, poussière ocre et stèles brisées."},
	{"name":"Les Bois de l'Oubli", "ground":Color("4c5949"), "detail":"Cyprès sombres, racines et sanctuaires envahis."},
	{"name":"Les Marches de Cendre", "ground":Color("393941"), "detail":"Basalte, cendres et lumière volcanique."},
	{"name":"Le Seuil des Dieux", "ground":Color("777b83"), "detail":"Marbre pâle, colonnes et air raréfié."}
]
var terrain_material: StandardMaterial3D
var landmark_root: Node3D

func build(_parent: Node) -> void:
	terrain_material = StandardMaterial3D.new()
	terrain_material.roughness = 0.95
	var path := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(9, 1.2, 10000)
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
	var mountain := MeshInstance3D.new()
	var mountain_mesh := BoxMesh.new()
	mountain_mesh.size = Vector3(48, 24, 10000)
	mountain.mesh = mountain_mesh
	mountain.position = path.position - Vector3(0, 12.6, 0)
	mountain.rotation = path.rotation
	mountain.material_override = terrain_material
	add_child(mountain)
	landmark_root = Node3D.new()
	add_child(landmark_root)
	for i in range(8):
		_add_landmark(i)
	set_zone(0)

func recycle_landmarks(player_z: float) -> void:
	for index in range(landmark_root.get_child_count()):
		var landmark := landmark_root.get_child(index) as Node3D
		if landmark.global_position.z > player_z + 12.0:
			# Chaque repère reçoit une position distincte : ils ne s'empilent plus
			# lorsque plusieurs éléments sont recyclés pendant la même image.
			var recycled_z := player_z - 55.0 - float(index) * 7.5
			landmark.position.z = recycled_z
			landmark.position.y = 0.6 + (1.0 - recycled_z) * tan(deg_to_rad(8.0))

func set_zone(index: int) -> void:
	var z: Dictionary = ZONES[mini(index, ZONES.size() - 1)]
	terrain_material.albedo_color = z.ground
	print("Zone atteinte : ", z.name, " — ", z.detail)

func _add_landmark(index: int) -> void:
	var root := Node3D.new()
	var landmark_z := -index * 7.5 - 2.0
	root.position = Vector3(-5.4 if index % 2 == 0 else 5.4, 0.6 + (1.0 - landmark_z) * tan(deg_to_rad(8.0)), landmark_z)
	landmark_root.add_child(root)
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color("8a7767")
	stone_mat.roughness = 1.0
	var dark_mat := StandardMaterial3D.new()
	dark_mat.albedo_color = Color("49443f")
	dark_mat.roughness = 1.0
	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color("514237")
	wood_mat.roughness = 1.0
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
		var flame_mat := StandardMaterial3D.new()
		flame_mat.albedo_color = Color("ff9b52")
		flame_mat.emission_enabled = true
		flame_mat.emission = Color("ff572e")
		flame_mat.emission_energy_multiplier = 1.4
		flame.material_override = flame_mat
		root.add_child(flame)

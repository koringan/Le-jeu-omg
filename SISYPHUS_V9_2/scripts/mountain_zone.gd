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
			var recycled_z := player_z - 55.0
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
	var pillar := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.65, 2.8, 0.65)
	pillar.mesh = mesh
	pillar.position.y = 1.4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("8a7767")
	mat.roughness = 1.0
	pillar.material_override = mat
	root.add_child(pillar)
	var cap := MeshInstance3D.new()
	var cap_mesh := BoxMesh.new()
	cap_mesh.size = Vector3(1.0, 0.25, 1.0)
	cap.mesh = cap_mesh
	cap.position.y = 2.85
	cap.material_override = mat
	root.add_child(cap)

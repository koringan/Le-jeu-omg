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
	mesh.size = Vector3(9, 1.2, 65)
	path.mesh = mesh
	path.position = Vector3(0, -3.4, -25)
	path.rotation.x = deg_to_rad(8)
	path.material_override = terrain_material
	add_child(path)
	var mountain := MeshInstance3D.new()
	var mountain_mesh := BoxMesh.new()
	mountain_mesh.size = Vector3(48, 24, 75)
	mountain.mesh = mountain_mesh
	mountain.position = Vector3(0, -12, -30)
	mountain.material_override = terrain_material
	add_child(mountain)
	landmark_root = Node3D.new()
	add_child(landmark_root)
	for i in range(8):
		_add_landmark(i)
	set_zone(0)

func set_zone(index: int) -> void:
	var z: Dictionary = ZONES[mini(index, ZONES.size() - 1)]
	terrain_material.albedo_color = z.ground
	print("Zone atteinte : ", z.name, " — ", z.detail)

func _add_landmark(index: int) -> void:
	var root := Node3D.new()
	var landmark_z := -index * 7.5 - 2.0
	root.position = Vector3(-5.4 if index % 2 == 0 else 5.4, 0.6 + (1.0 - landmark_z) * 0.139173, landmark_z)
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

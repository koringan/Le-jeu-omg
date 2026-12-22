extends Node3D

# V16.0: unified triplanar terrain/cliff/boulder shader with seamless per-biome textures.

# V11.12: add monumental ancient stair flights along the worn ascent.\n\n# V11.3: add a monumental biome-specific gate to give the ascent a strong spatial landmark.

# V11.1: add a continuous ancient stone road, inset paving and worn edge blocks.

# V11.0: replace the bare mountain slab with sculpted cliff faces and instanced rocky slopes.

# V10.42: add distinct landmark silhouettes and emissive biome accents.

# V10.29: reuse biome materials across landmark meshes.

const WORLD_Z_PER_METER := 0.0792208
const TerrainSurface = preload("res://scripts/terrain_surface.gd")
const SCANNED_ROCK_SHADER := preload("res://shaders/scanned_rock.gdshader")
const Vegetation = preload("res://scripts/vegetation.gd")
const RuinsKit = preload("res://scripts/ruins_kit.gd")
const StageSet = preload("res://scripts/stage_set.gd")
const PATH_SHADER := preload("res://shaders/path_ground.gdshader")
const PATH_TINTS := [Color(0.93, 0.84, 0.75), Color(0.86, 0.75, 0.64), Color(0.76, 0.7, 0.67), Color(0.95, 0.92, 0.88)]
const PATH_ALBEDO := preload("res://assets/textures/Ground081_1K-JPG_Color.jpg")
const PATH_NORMAL := preload("res://assets/textures/Ground081_1K-JPG_NormalGL.jpg")
const PATH_ROUGHNESS := preload("res://assets/textures/Ground081_1K-JPG_Roughness.jpg")

const ZONES := [
	{"name":"Le Sentier des Exilés", "ground":Color("67594e"), "detail":"Pins secs, poussière ocre : ici, Corinthe a brisé le nom de son roi."},
	{"name":"Les Bois de l'Oubli", "ground":Color("4c5949"), "detail":"Cyprès sombres et sanctuaires envahis : ce qu'on y pose, Hermès l'efface."},
	{"name":"Les Marches de Cendre", "ground":Color("393941"), "detail":"Basalte et cendres : la pente respire avec le monde d'en bas."},
	{"name":"Le Seuil des Dieux", "ground":Color("777b83"), "detail":"Marbre pâle, air raréfié : chaque pas se fait sous un regard."}
]
var terrain_material: ShaderMaterial
var landmark_root: Node3D
var distant_ridge_root: Node3D
var guardian_root: Node3D
var guardian_nodes: Dictionary = {}
var guardian_animated_parts: Array[Dictionary] = []
var cliff_root: Node3D
var slope_rock_root: Node3D
var road_detail_root: Node3D
var environment_dressing_root: Node3D
## V15.91 : habillage et rochers en construction, cachés jusqu'à l'échange.
var _dressing_build: Node3D
var _rock_build: Node3D
## V15.91 : changement de zone réparti (frame_cost_test.gd) : au plus
## SLICE_BUDGET_MS de construction par image ; rebuilding reste vrai jusqu'au bout.
const SLICE_BUDGET_MS := 4.0
var rebuilding := false
var _slice_start_us := 0
var _terrain_tasks: Array[int] = []
var path_detail_root: Node3D
var stage_root: Node3D
var cliff_material: StandardMaterial3D
var current_zone := 0
var shared_materials: Dictionary = {}
var decorative_lights: Array[OmniLight3D] = []
var biome_texture: Texture2D
var biome_normal_texture: Texture2D
var terrain_shape_noise: FastNoiseLite
var mountain_mass: MeshInstance3D
var terrain_detail_noise: FastNoiseLite

func build(_parent: Node) -> void:
	terrain_material = ShaderMaterial.new()
	terrain_material.shader = PATH_SHADER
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
	_carve_primitives(path_detail_root)
	var mountain := MeshInstance3D.new()
	var mountain_mesh := BoxMesh.new()
	# Masse rocheuse profonde : son plateau supérieur reste sous la surface
	# sculptée et ferme le dessous des falaises sans traverser la route.
	# V15.29 : décalée côté montagne ; à gauche, la vallée descend plus bas
	# que son plateau et ne doit pas le voir affleurer.
	mountain_mesh.size = Vector3(54, 60, 12000)
	mountain.mesh = mountain_mesh
	mountain.position = path.position - Vector3(-15.0, 37.7, 0)
	mountain.rotation = path.rotation
	mountain.material_override = terrain_material
	add_child(mountain)
	mountain_mass = mountain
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
	# V15.31 : ruines mises en scène près du rocher (DA, lot 7).
	stage_root = StageSet.new()
	stage_root.setup(self)
	add_child(stage_root)
	set_zone(0)
	_build_guardians()

# V15.34 — Sillon (fil gameplay, V15.36) : ornière des montées passées.
# texture : 256 × 1 RG8, une tranche de 10 m de jeu par texel ; R = x du sillon
# sur ±lane_max ramené à 0..1, G = profondeur 0..1. origin_m : distance (m de
# jeu) de la première tranche. Passer null pour effacer le sillon.
func set_rut_map(texture: Texture2D, origin_m: float, lane_max: float, start_z: float = -1.15) -> void:
	terrain_material.set_shader_parameter("rut_tex", texture)
	terrain_material.set_shader_parameter("rut_origin_m", origin_m)
	terrain_material.set_shader_parameter("rut_lane_max", lane_max)
	terrain_material.set_shader_parameter("rut_start_z", start_z)
	terrain_material.set_shader_parameter("rut_z_per_m", WORLD_Z_PER_METER)
	if texture != null:
		terrain_material.set_shader_parameter("rut_slices", float(texture.get_width()))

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
			landmark.position.y = _terrain_height_at(landmark.position.x, recycled_z)
	for index in range(distant_ridge_root.get_child_count()):
		var ridge := distant_ridge_root.get_child(index) as Node3D
		if ridge.global_position.z > player_z + 18.0:
			var recycled_z := player_z - 48.0 - float(index) * 34.0
			ridge.position.z = recycled_z
			ridge.position.y = _ridge_base_y(ridge.position.x, recycled_z)
	if is_instance_valid(stage_root):
		stage_root.update(player_z)

# V15.9 : après la chute du rocher, les repères repartent devant le pied de la montagne.
func reset_landmarks(player_z: float) -> void:
	for index in range(landmark_root.get_child_count()):
		var landmark := landmark_root.get_child(index) as Node3D
		var reset_z := player_z - 18.0 - float(index) * 7.5
		landmark.position.z = reset_z
		landmark.position.y = _terrain_height_at(landmark.position.x, reset_z)
	for index in range(distant_ridge_root.get_child_count()):
		var ridge := distant_ridge_root.get_child(index) as Node3D
		var reset_z := player_z - 48.0 - float(index) * 34.0
		ridge.position.z = reset_z
		ridge.position.y = _ridge_base_y(ridge.position.x, reset_z)
	if is_instance_valid(stage_root):
		stage_root.update(player_z)

# V15.30 — DA « Une journée d'Hellade », lot 3 : chaque boîte, cylindre ou cône
# du décor devient une pièce taillée du kit (scripts/ruins_kit.gd) aux mêmes
# dimensions : arêtes usées, fûts cannelés, stèles. Les sphères lumineuses
# posées comme « flammes » ou « reliques » sont retirées ; une sphère aplatie
# (coulée de lave) devient une nappe basse.
func _carve_primitives(node: Node) -> void:
	for child in node.get_children():
		_carve_primitives(child)
	_carve_one(node)


func _carve_one(node: Node) -> void:
	if node is MeshInstance3D and (node as MeshInstance3D).mesh is PrimitiveMesh:
		var instance := node as MeshInstance3D
		var primitive := instance.mesh as PrimitiveMesh
		if instance.material_override == null and primitive.material != null:
			instance.material_override = primitive.material
		if primitive is SphereMesh:
			var sphere := primitive as SphereMesh
			if sphere.height < sphere.radius * 0.8:
				instance.mesh = RuinsKit.drum(sphere.height, sphere.radius, sphere.radius * 0.85, false)
			else:
				instance.visible = false
			return
		var carved := RuinsKit.replace_primitive(primitive, instance.get_index())
		if carved != null:
			instance.mesh = carved
	elif node is MultiMeshInstance3D and (node as MultiMeshInstance3D).multimesh != null:
		var multi := node as MultiMeshInstance3D
		var primitive := multi.multimesh.mesh as PrimitiveMesh
		if primitive == null:
			return
		if multi.material_override == null and primitive.material != null:
			multi.material_override = primitive.material
		var carved := RuinsKit.replace_primitive(primitive, 1)
		if carved != null:
			multi.multimesh.mesh = carved

func _ridge_base_y(x: float, world_z: float) -> float:
	if x < 0.0:
		return _terrain_height_at(x, world_z) - 4.0
	return 0.6 + (1.0 - world_z) * tan(deg_to_rad(8.0))

## V15.80 : spread = true (changement de zone en pleine montée) répartit la
## reconstruction du décor sur plusieurs images au lieu d'une seule (le PC
## mesurait 13 FPS pendant 1 s à l'entrée de la zone 3). Le chargement, la
## remise à zéro et les tests gardent la reconstruction immédiate.
var _rebuild_generation := 0

func set_zone(index: int, spread: bool = false) -> void:
	var next_zone := clampi(index, 0, ZONES.size() - 1)
	if next_zone == current_zone and landmark_root.get_child_count() > 0:
		return
	current_zone = next_zone
	terrain_shape_noise = FastNoiseLite.new()
	terrain_shape_noise.seed = 71391 + current_zone * 997
	terrain_shape_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	terrain_shape_noise.frequency = 0.008
	terrain_shape_noise.fractal_octaves = 4
	terrain_shape_noise.fractal_gain = 0.48
	terrain_shape_noise.fractal_lacunarity = 2.0
	terrain_detail_noise = FastNoiseLite.new()
	terrain_detail_noise.seed = 99173 + current_zone * 431
	terrain_detail_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	terrain_detail_noise.frequency = 0.035
	terrain_detail_noise.fractal_octaves = 2
	terrain_detail_noise.fractal_gain = 0.42
	shared_materials.clear()
	decorative_lights.clear()
	var z: Dictionary = ZONES[current_zone]
	# V15.9 : chemin en terre caillouteuse photo (ambientCG, CC0), projeté en
	# coordonnées monde ; la couleur du biome teinte la photo.
	# V15.31 : terre ocre chaude dans la zone 0 (DA), au lieu du gravier gris.
	# V15.34 : shader dédié (shaders/path_ground.gdshader), qui porte aussi le Sillon.
	# V15.52 : la terre du chemin reste dans la palette à toutes les heures (DA #8A6A4A) :
	# terre ocre, terre brune des bois, cendre sur la terre, poussière de marbre.
	terrain_material.set_shader_parameter("tint", PATH_TINTS[clampi(current_zone, 0, PATH_TINTS.size() - 1)])
	# V15.58 : le bord du chemin se fond dans la poussière du talus de la zone.
	terrain_material.set_shader_parameter("edge_color", (TerrainSurface.BIOME_SURFACES[clampi(current_zone, 0, TerrainSurface.BIOME_SURFACES.size() - 1)].dust as Color) * 1.05)
	terrain_material.set_shader_parameter("albedo_tex", PATH_ALBEDO)
	terrain_material.set_shader_parameter("normal_tex", PATH_NORMAL)
	terrain_material.set_shader_parameter("roughness_tex", PATH_ROUGHNESS)
	terrain_material.set_shader_parameter("uv_scale", 0.22)
	# Terre sèche : peu de reflet spéculaire, même en contre-jour.
	terrain_material.set_shader_parameter("specular_amount", 0.18)
	terrain_material.set_shader_parameter("roughness_base", 0.78 if current_zone == 2 else 0.96)
	terrain_material.set_shader_parameter("emission_color", Color("211019") if current_zone == 2 else Color.BLACK)
	terrain_material.set_shader_parameter("emission_energy", 0.22 if current_zone == 2 else 0.0)
	_rebuild_generation += 1
	var sliced := spread and is_inside_tree()
	# V15.91 : en montée, le terrain se calcule sur un fil de travail et
	# l'habillage se construit hors de la scène par tranches de SLICE_BUDGET_MS ;
	# l'ancien décor reste affiché jusqu'à l'échange. Résultat identique.
	var steps: Array[Callable] = [_step_surfaces.bind(sliced), _step_landmarks, _step_ridges, _rebuild_cliff_faces.bind(sliced),
			_rebuild_cliff_skirts.bind(sliced), _rebuild_slope_rocks.bind(sliced), _step_dressing.bind(sliced), _step_roads, _step_stage]
	if sliced:
		_run_steps(steps, _rebuild_generation)
	else:
		rebuilding = false
		for step in steps:
			step.call()
	print("Zone atteinte : ", z.name, " — ", z.detail)


func _run_steps(steps: Array[Callable], generation: int) -> void:
	rebuilding = true
	for step in steps:
		# Une nouvelle zone (ou une remise à zéro) a pris la main entre-temps.
		if generation != _rebuild_generation or not is_inside_tree():
			return
		_slice_start_us = Time.get_ticks_usec()
		await step.call()
		if generation != _rebuild_generation or not is_inside_tree():
			return
		await get_tree().process_frame
	rebuilding = false


## V15.91 : vrai quand la tranche de reconstruction en cours a épuisé son budget.
func _slice_due(sliced: bool) -> bool:
	return sliced and Time.get_ticks_usec() - _slice_start_us > int(SLICE_BUDGET_MS * 1000.0)


func _next_slice() -> void:
	await get_tree().process_frame
	_slice_start_us = Time.get_ticks_usec()


func _exit_tree() -> void:
	# Le calcul du terrain lit ce nœud depuis un fil de travail : l'attendre.
	for task in _terrain_tasks:
		WorkerThreadPool.wait_for_task_completion(task)
	_terrain_tasks.clear()


func _step_surfaces(sliced := false) -> void:
	# V15.91 : la première visite d'une zone calcule ses textures de biome
	# (95 ms) : les images se font sur un fil de travail, les textures ici.
	if sliced and not TerrainSurface.has_textures(current_zone):
		var generation := _rebuild_generation
		var zone_index := current_zone
		var result: Array = []
		var task := WorkerThreadPool.add_task(func() -> void: result.append(TerrainSurface.build_images(zone_index)))
		_terrain_tasks.append(task)
		while not WorkerThreadPool.is_task_completed(task):
			await get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(task)
		_terrain_tasks.erase(task)
		if generation != _rebuild_generation:
			return
		TerrainSurface.store_images(zone_index, result[0])
		_slice_start_us = Time.get_ticks_usec()
	var surface_textures := TerrainSurface.get_textures(current_zone)
	biome_texture = surface_textures.albedo
	biome_normal_texture = surface_textures.normal
	# La masse rocheuse sous la montagne partage le matériau des falaises.
	if is_instance_valid(mountain_mass):
		mountain_mass.material_override = TerrainSurface.create_material(current_zone, 1.0, false)


func _step_landmarks() -> void:
	# Reconstruit les repères avec la palette du biome courant.
	for child in landmark_root.get_children():
		landmark_root.remove_child(child)
		child.queue_free()
	for i in range(8):
		_add_landmark(i)
	# V15.30 : plus aucune primitive nue dans le décor (DA, lot 3).
	_carve_primitives(landmark_root)


func _step_ridges() -> void:
	# V15.31 : le portique à sceau lumineux est retiré (absent de la DA).
	_rebuild_distant_ridges()
	_carve_primitives(distant_ridge_root)


func _step_dressing(sliced := false) -> void:
	var generation := _rebuild_generation
	var root := Node3D.new()
	root.name = "BiomeDressing"
	# Caché jusqu'à l'échange : les nœuds entrent dans la scène au fil des tranches.
	root.visible = false
	add_child(root)
	_dressing_build = root
	await _rebuild_environment_dressing(sliced)
	if generation != _rebuild_generation:
		_drop_build(root)
		return
	await _carve_tree(root, sliced)
	if generation != _rebuild_generation:
		_drop_build(root)
		return
	# Échange : l'ancien habillage part dans la même image où le nouveau apparaît.
	if is_instance_valid(environment_dressing_root):
		for light in decorative_lights.duplicate():
			if is_instance_valid(light) and environment_dressing_root.is_ancestor_of(light):
				decorative_lights.erase(light)
		environment_dressing_root.queue_free()
	environment_dressing_root = root
	_dressing_build = null
	root.visible = true


## Habillage abandonné (une autre zone a pris la main) : ses lumières avec lui.
func _drop_build(root: Node3D) -> void:
	for light in decorative_lights.duplicate():
		if is_instance_valid(light) and root.is_ancestor_of(light):
			decorative_lights.erase(light)
	if _dressing_build == root:
		_dressing_build = null
	root.queue_free()


## Même travail que _carve_primitives, nœud par nœud, coupé en tranches.
func _carve_tree(node: Node, sliced: bool) -> void:
	var order: Array[Node] = []
	_post_order(node, order)
	var generation := _rebuild_generation
	for item in order:
		_carve_one(item)
		if _slice_due(sliced):
			await _next_slice()
			if generation != _rebuild_generation:
				return


func _post_order(node: Node, order: Array[Node]) -> void:
	for child in node.get_children():
		_post_order(child, order)
	order.append(node)


func _step_roads() -> void:
	_rebuild_road_details()
	_carve_primitives(road_detail_root)
	_carve_primitives(path_detail_root)


func _step_stage() -> void:
	if is_instance_valid(stage_root):
		stage_root.rebuild()
		_carve_primitives(stage_root)



func _rebuild_distant_ridges() -> void:
	for child in distant_ridge_root.get_children():
		distant_ridge_root.remove_child(child)
		child.queue_free()
	var ridge_mat := _shared_material("ridge")
	var ridge_light_mat := _shared_material("ridge_light")
	var crag_mesh := _create_slope_rock_mesh()
	var crag_material := TerrainSurface.create_material(current_zone, 1.0, false)
	# Six low-poly formations recycle behind the camera: fixed mesh count,
	# shared materials, no shadows and no per-frame geometry generation.
	for index in range(6):
		var group := Node3D.new()
		group.name = "Ridge_%02d" % index
		var side := -1.0 if index % 2 == 0 else 1.0
		# V15.29 : côté vallée, les chaînes lointaines sont peintes dans le ciel ;
		# les pitons en polygones y flottaient comme de grands blocs pâles.
		if side < 0.0:
			continue
		var ridge_z := -48.0 - float(index) * 34.0
		# V15.29 : côté gauche, les pitons se dressent sur l'autre versant de la vallée.
		var ridge_x := side * (24.5 + float(index % 3) * 2.0) if side > 0.0 else -(VALLEY_WIDTH - 10.0 + float(index % 3) * 6.0)
		group.position = Vector3(ridge_x, _ridge_base_y(ridge_x, ridge_z), ridge_z)
		if side < 0.0:
			group.scale = Vector3.ONE * 2.2
		distant_ridge_root.add_child(group)
		for peak_index in range(3):
			# V15.9 : pitons rocheux irréguliers (même roche triplanaire que les
			# falaises) à la place des cônes lisses.
			var peak := MeshInstance3D.new()
			var radius := 6.0 + float((index + peak_index) % 3) * 1.8
			var height := 13.0 + float((index * 2 + peak_index) % 4) * 4.0
			peak.mesh = crag_mesh
			peak.scale = Vector3(radius / 0.72, height * 0.5 / 0.72, radius * 0.8 / 0.72)
			peak.position = Vector3((float(peak_index) - 1.0) * 6.0, height * 0.32 - 1.0, -float(peak_index) * 2.5)
			peak.rotation_degrees = Vector3(0.0, float((index * 37 + peak_index * 53) % 360), float(-7 + peak_index * 7))
			peak.material_override = crag_material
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
			obelisk_mesh.radial_segments = 12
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
			trunk_mesh.radial_segments = 12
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
				canopy_mesh.radial_segments = 12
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
			spire_mesh.radial_segments = 12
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
		statue.position = Vector3(float(data.side) * 5.2, _terrain_height_at(float(data.side) * 5.2, world_z) + 0.65, world_z)
		statue.rotation.y = deg_to_rad(90.0 if float(data.side) < 0.0 else -90.0)
		guardian_root.add_child(statue)
		guardian_nodes[str(data.id)] = statue
		var base_mesh := CylinderMesh.new()
		base_mesh.top_radius = 0.82
		base_mesh.bottom_radius = 1.05
		base_mesh.height = 0.38
		base_mesh.radial_segments = 12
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

func _path_center_x(local_z: float) -> float:
	return sin(local_z * 0.00115) * 1.05 + sin(local_z * 0.0032 + 0.7) * 0.24

func _build_path_details(path: MeshInstance3D) -> void:
	path_detail_root = Node3D.new()
	path_detail_root.name = "WornRoadSurface"
	path_detail_root.position = path.position
	path_detail_root.rotation = path.rotation
	add_child(path_detail_root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 110011
	# V15.34 : plus de dalles plates sur le sentier ; la terre battue reste
	# lisible sous les éboulis et offrandes que le joueur doit contourner.
	var wall_mesh := BoxMesh.new()
	wall_mesh.size = Vector3(0.7, 0.42, 1.6)
	var wall_multi := MultiMesh.new()
	wall_multi.transform_format = MultiMesh.TRANSFORM_3D
	wall_multi.use_colors = true
	wall_multi.mesh = wall_mesh
	wall_multi.instance_count = 1200
	for index in range(600):
		var local_z := 5990.0 - float(index) * 19.95
		for side_index in range(2):
			var side := -1.0 if side_index == 0 else 1.0
			var x := _path_center_x(local_z) + side * rng.randf_range(PATH_EDGE - 0.05, PATH_EDGE + 0.25)
			var scale := Vector3(rng.randf_range(0.72, 1.3), rng.randf_range(0.6, 1.4), rng.randf_range(0.6, 1.35))
			var basis := Basis.IDENTITY.scaled(scale).rotated(Vector3.UP, rng.randf_range(-0.2, 0.2)).rotated(Vector3.FORWARD, rng.randf_range(-0.08, 0.08))
			var instance_index := index * 2 + side_index
			wall_multi.set_instance_transform(instance_index, Transform3D(basis, Vector3(x, 0.67 + rng.randf_range(-0.035, 0.045), local_z)))
			var tone := rng.randf_range(0.82, 1.12)
			wall_multi.set_instance_color(instance_index, Color(tone, tone * 0.97, tone * 0.92, 1.0))
	var wall_instance := MultiMeshInstance3D.new()
	wall_instance.name = "BrokenDryStoneMurets"
	wall_instance.multimesh = wall_multi
	wall_instance.material_override = _ancient_stone_material(Color("ece2d2"))
	wall_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	wall_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	path_detail_root.add_child(wall_instance)
	# V15.23 : les ornières sombres (boîtes plates) sont retirées ; la texture photo
	# du chemin porte déjà l'usure.

	# V11.12: monumental worn stair flights interrupt the long ascent.
	# They are visual overlays on the existing ramp; gameplay collision stays unchanged.
	var stair_mesh := BoxMesh.new()
	stair_mesh.size = Vector3(PATH_EDGE * 2.0 - 0.2, 0.19, 0.72)
	var stair_multi := MultiMesh.new()
	stair_multi.transform_format = MultiMesh.TRANSFORM_3D
	stair_multi.use_colors = true
	stair_multi.mesh = stair_mesh
	stair_multi.instance_count = 9 * 8
	var stair_index := 0
	for flight in range(9):
		var flight_center := 4700.0 - float(flight) * 1175.0
		for step in range(8):
			var local_z := flight_center - float(step) * 0.82
			var center_x := _path_center_x(local_z)
			var side_wear := rng.randf_range(-0.035, 0.035)
			var transform := Transform3D(Basis.IDENTITY, Vector3(center_x, 0.735 + side_wear, local_z))
			stair_multi.set_instance_transform(stair_index, transform)
			var tone := rng.randf_range(0.78, 1.04)
			stair_multi.set_instance_color(stair_index, Color(tone, tone * 0.96, tone * 0.89, 1.0))
			stair_index += 1
	var stairs := MultiMeshInstance3D.new()
	stairs.name = "AncientMonumentalStairFlights"
	stairs.multimesh = stair_multi
	stairs.material_override = _ancient_stone_material(Color("f5ecdf"))
	stairs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	path_detail_root.add_child(stairs)

func _ancient_stone_material(tint: Color) -> StandardMaterial3D:
	# V15.23 : pierre calcaire photo (ambientCG Rock051) projetée en coordonnées
	# monde pour les dalles, murets, bordures et marches ; la couleur d'instance
	# garde les variations de chaque bloc.
	var material := StandardMaterial3D.new()
	material.albedo_texture = TerrainSurface.ROCK_ALBEDO
	material.albedo_color = tint
	material.vertex_color_use_as_albedo = true
	material.normal_enabled = true
	material.normal_texture = TerrainSurface.ROCK_NORMAL
	material.roughness = 0.9
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3(0.7, 0.7, 0.7)
	return material

func _surface_height(world_z: float) -> float:
	return 0.6 + (1.0 - world_z) * tan(deg_to_rad(8.0))

const VALLEY_WIDTH := 165.0
# V15.31 : bord visible du chemin. La rampe physique garde 9 m de large, mais le
# terrain la recouvre au-delà de PATH_EDGE. V15.34 : 3,9 m (7,8 m visibles) pour
# laisser manœuvrer le rocher dirigé à Q/D (centre à |x| ≤ 2,5). Copie de la
# valeur dans scripts/stage_set.gd et dans shaders/mountain_terrain.gdshader.
const PATH_EDGE := 3.9
const VALLEY_DEPTH := 46.0

func _terrain_vertex_height(x: float, world_z: float, side: float, noise: FastNoiseLite, detail_noise: FastNoiseLite) -> float:
	if side < 0.0:
		return _valley_vertex_height(x, world_z, noise, detail_noise)
	var u := clampf((absf(x) - PATH_EDGE) / 32.7, 0.0, 1.0)
	var broad := noise.get_noise_2d(x, world_z)
	var detail := detail_noise.get_noise_2d(x, world_z)
	var blend := u * u * (3.0 - 2.0 * u)
	# Exact contact with the ramp lip at u=0, then gradually increasing geology.
	# V15.31 : le terrain rejoint le chemin à sa hauteur (avant : marche de
	# 0,6 m sous laquelle on voyait la masse rocheuse, une bande claire).
	var ridge_profile := 0.03 + 0.57 * smoothstep(0.0, 0.05, u) - u * 5.2 + sin(u * PI) * 7.2
	var broken_ridge := sin(world_z * 0.0018 + side * 1.7) * (0.28 + u * 0.52) * blend
	# V15.4 : ressaut rocheux au-delà des terrasses (x ≈ 22–27 m) pour former de
	# vraies parois de falaise ; les terrasses proches du chemin restent intactes.
	# V15.29 : paroi calcaire plus haute et plus franche côté montagne.
	# V15.31 : deux ressauts, le premier près du chemin (x ≈ 13 m), comme les
	# falaises calcaires qui dominent le sentier sur l'image de référence.
	# V15.49 : premier ressaut rapproché (x ≈ 10 m) ; le talus nu entre le chemin et
	# la paroi faisait une grande pente plate, loin des crêtes de la référence.
	var cliff_t := clampf((u - 0.18 - broad * 0.05) / 0.08, 0.0, 1.0)
	var cliff_step := cliff_t * cliff_t * (3.0 - 2.0 * cliff_t) * (12.0 + broad * 5.0 + detail * 1.4)
	var upper_t := clampf((u - 0.6 + broad * 0.05) / 0.1, 0.0, 1.0)
	var upper_step := upper_t * upper_t * (3.0 - 2.0 * upper_t) * (10.0 + broad * 4.0)
	return _surface_height(world_z) + ridge_profile + broad * (0.85 + u * 1.35) * blend + detail * 0.20 * blend + broken_ridge + cliff_step + upper_step

# V15.29 (DA « Une journée d'Hellade ») : côté gauche, le chemin longe le flanc
# de la montagne et le terrain plonge vers une vallée d'oliviers, puis remonte
# au loin. On voit enfin le paysage, comme sur l'image de référence.
func _valley_vertex_height(x: float, world_z: float, noise: FastNoiseLite, detail_noise: FastNoiseLite) -> float:
	var d := maxf(absf(x) - PATH_EDGE, 0.0)
	var broad := noise.get_noise_2d(x * 0.6, world_z)
	var detail := detail_noise.get_noise_2d(x, world_z)
	# Petit talus au bord du chemin (contact exact avec la rampe à d = 0).
	var lip := 0.03 + 0.57 * smoothstep(0.0, 1.6, d) + 0.55 * smoothstep(0.0, 1.5, d) * (1.0 - smoothstep(2.5, 6.0, d))
	var drop_t := smoothstep(3.0, 78.0, d + broad * 7.0)
	var drop := -VALLEY_DEPTH * drop_t
	# Terrasses douces sur la pente, où poussent les oliviers.
	var terraces := sin(d * 0.32 + broad * 2.0) * 1.3 * drop_t * (1.0 - drop_t) * 4.0
	# Fond de vallée ondulé, puis l'autre versant qui remonte au loin.
	var far_side := 34.0 * smoothstep(110.0, VALLEY_WIDTH, d) + broad * 6.0 * smoothstep(80.0, 140.0, d)
	var rough := broad * (0.7 + d * 0.05) * smoothstep(0.0, 6.0, d) + detail * 0.35 * smoothstep(0.0, 4.0, d)
	return _surface_height(world_z) + lip + drop + terraces + far_side + rough

func _terrain_height_at(x: float, world_z: float) -> float:
	if terrain_shape_noise == null or terrain_detail_noise == null:
		return _surface_height(world_z)
	return _terrain_vertex_height(x, world_z, -1.0 if x < 0.0 else 1.0, terrain_shape_noise, terrain_detail_noise)

func _terrain_column_x(side: float, u: float) -> float:
	# La première colonne déborde sur la rampe : pas de fente au bord du chemin.
	if side < 0.0:
		return -(PATH_EDGE - 0.08 + (VALLEY_WIDTH + 1.36) * pow(u, 1.65))
	return PATH_EDGE - 0.08 + u * 32.86

func _rebuild_cliff_faces(sliced := false) -> void:
	var arrays: Array
	if sliced:
		# V15.91 : 70 000 sommets bruités et leurs normales (280 ms) calculés sur un
		# fil de travail ; l'ancien terrain reste affiché jusqu'à l'échange.
		var generation := _rebuild_generation
		var result: Array = []
		var task := WorkerThreadPool.add_task(_cliff_face_arrays_into.bind(terrain_shape_noise, terrain_detail_noise, result))
		_terrain_tasks.append(task)
		while not WorkerThreadPool.is_task_completed(task):
			await get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(task)
		_terrain_tasks.erase(task)
		if generation != _rebuild_generation or result.is_empty():
			return
		arrays = result[0]
		_slice_start_us = Time.get_ticks_usec()
	else:
		arrays = _cliff_face_arrays(terrain_shape_noise, terrain_detail_noise)
	for child in cliff_root.get_children():
		child.queue_free()
	var terrain_surface_material := TerrainSurface.create_material(current_zone, 0.0, true)
	var terrain_mesh := MeshInstance3D.new()
	terrain_mesh.name = "ContinuousSmoothedMountainTerrain"
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	terrain_mesh.mesh = mesh
	terrain_mesh.material_override = terrain_surface_material
	terrain_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	terrain_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	cliff_root.add_child(terrain_mesh)


func _cliff_face_arrays_into(shape_noise: FastNoiseLite, detail_noise: FastNoiseLite, result: Array) -> void:
	result.append(_cliff_face_arrays(shape_noise, detail_noise))


## Nappe de terrain des deux côtés du chemin (sans nœud : appelable depuis un fil).
func _cliff_face_arrays(shape_noise: FastNoiseLite, detail_noise: FastNoiseLite) -> Array:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	# V15.29 : maillage deux fois plus fin le long du chemin (12 unités) ;
	# le côté vallée a plus de colonnes, resserrées près du chemin.
	var z_steps := 1010
	var vertex_base := 0
	for side_index in range(2):
		var side := -1.0 if side_index == 0 else 1.0
		var x_steps := 44 if side < 0.0 else 24
		for zi in range(z_steps + 1):
			var world_z := 120.0 - float(zi) * 12.0
			for xi in range(x_steps + 1):
				var u := float(xi) / float(x_steps)
				var x := _terrain_column_x(side, u)
				var point := Vector3(x, _terrain_vertex_height(x, world_z, side, shape_noise, detail_noise), world_z)
				# La couleur vient du shader de biome ; le sommet ne porte qu'une
				# occlusion douce vers les crêtes extérieures.
				var occlusion := 1.0 - (maxf(0.0, u - 0.72) / 0.28 * 0.22 if side > 0.0 else 0.0)
				var tint := Color(occlusion, occlusion, occlusion, 1.0)
				surface.set_uv(Vector2(x * 0.055, world_z * 0.012))
				surface.set_color(tint)
				surface.add_vertex(point)
		for zi in range(z_steps):
			for xi in range(x_steps):
				var i00 := vertex_base + zi * (x_steps + 1) + xi
				var i10 := i00 + 1
				var i01 := i00 + x_steps + 1
				var i11 := i01 + 1
				if side > 0.0:
					surface.add_index(i00)
					surface.add_index(i10)
					surface.add_index(i11)
					surface.add_index(i00)
					surface.add_index(i11)
					surface.add_index(i01)
				else:
					surface.add_index(i00)
					surface.add_index(i11)
					surface.add_index(i10)
					surface.add_index(i00)
					surface.add_index(i01)
					surface.add_index(i11)
		vertex_base += (z_steps + 1) * (x_steps + 1)
	surface.generate_normals()
	return surface.commit_to_arrays()

func _rebuild_cliff_skirts(sliced := false) -> void:
	# Ferme les bords de la nappe de terrain et les raccorde à la masse rocheuse
	# située sous la montagne. La géométrie suit le même profil que le plateau.
	# V15.91 : en montée, la géométrie se calcule sur un fil de travail.
	var arrays: Array
	if sliced:
		var generation := _rebuild_generation
		var result: Array = []
		var task := WorkerThreadPool.add_task(_cliff_skirt_arrays_into.bind(terrain_shape_noise, terrain_detail_noise, result))
		_terrain_tasks.append(task)
		while not WorkerThreadPool.is_task_completed(task):
			await get_tree().process_frame
		WorkerThreadPool.wait_for_task_completion(task)
		_terrain_tasks.erase(task)
		if generation != _rebuild_generation or result.is_empty():
			return
		arrays = result[0]
		_slice_start_us = Time.get_ticks_usec()
	else:
		arrays = _cliff_skirt_arrays(terrain_shape_noise, terrain_detail_noise)
	for child in cliff_root.get_children():
		if child.name == "RockyCliffSkirts":
			child.queue_free()
	var skirt_material := TerrainSurface.create_material(current_zone, 1.0, true)
	var skirts := MeshInstance3D.new()
	skirts.name = "RockyCliffSkirts"
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	skirts.mesh = mesh
	skirts.material_override = skirt_material
	skirts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	skirts.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	cliff_root.add_child(skirts)


func _cliff_skirt_arrays_into(shape_noise: FastNoiseLite, detail_noise: FastNoiseLite, result: Array) -> void:
	result.append(_cliff_skirt_arrays(shape_noise, detail_noise))


## Jupes rocheuses des deux bords (sans nœud : appelable depuis un fil).
func _cliff_skirt_arrays(shape_noise: FastNoiseLite, detail_noise: FastNoiseLite) -> Array:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var z_steps := 1010
	var depth_steps := 6
	var vertices_per_side := (z_steps + 1) * (depth_steps + 1)
	for side_index in range(2):
		var side := -1.0 if side_index == 0 else 1.0
		var vertex_base := side_index * vertices_per_side
		for zi in range(z_steps + 1):
			var world_z := 120.0 - float(zi) * 12.0
			var edge_x := _terrain_column_x(side, 1.0)
			var edge_y := _terrain_vertex_height(edge_x, world_z, side, shape_noise, detail_noise)
			var base_y := minf(edge_y, _surface_height(world_z)) - 25.0
			for depth_index in range(depth_steps + 1):
				var u := float(depth_index) / float(depth_steps)
				var x := lerpf(edge_x, edge_x + side * 6.0, u)
				var y := lerpf(edge_y, base_y, u)
				# Occlusion croissante vers le pied de la falaise.
				var shade := 1.0 - u * 0.5
				var tint := Color(shade, shade, shade, 1.0)
				surface.set_uv(Vector2(world_z * 0.012, u * 2.0))
				surface.set_color(tint)
				surface.add_vertex(Vector3(x, y, world_z))
		for zi in range(z_steps):
			for depth_index in range(depth_steps):
				var i00 := vertex_base + zi * (depth_steps + 1) + depth_index
				var i10 := i00 + 1
				var i01 := i00 + depth_steps + 1
				var i11 := i01 + 1
				if side > 0.0:
					surface.add_index(i00)
					surface.add_index(i10)
					surface.add_index(i11)
					surface.add_index(i00)
					surface.add_index(i11)
					surface.add_index(i01)
				else:
					surface.add_index(i00)
					surface.add_index(i11)
					surface.add_index(i10)
					surface.add_index(i00)
					surface.add_index(i01)
					surface.add_index(i11)
	surface.generate_normals()
	return surface.commit_to_arrays()

func _create_slope_rock_mesh() -> ArrayMesh:
	# Icosaèdre subdivisé une fois, déformé par sommet et à normales plates :
	# des silhouettes cassées plutôt que des sphères lisses répétées.
	var phi := (1.0 + sqrt(5.0)) * 0.5
	var points: Array[Vector3] = [
		Vector3(-1, phi, 0).normalized(), Vector3(1, phi, 0).normalized(),
		Vector3(-1, -phi, 0).normalized(), Vector3(1, -phi, 0).normalized(),
		Vector3(0, -1, phi).normalized(), Vector3(0, 1, phi).normalized(),
		Vector3(0, -1, -phi).normalized(), Vector3(0, 1, -phi).normalized(),
		Vector3(phi, 0, -1).normalized(), Vector3(phi, 0, 1).normalized(),
		Vector3(-phi, 0, -1).normalized(), Vector3(-phi, 0, 1).normalized()
	]
	var faces: Array[Vector3i] = [
		Vector3i(0, 11, 5), Vector3i(0, 5, 1), Vector3i(0, 1, 7), Vector3i(0, 7, 10), Vector3i(0, 10, 11),
		Vector3i(1, 5, 9), Vector3i(5, 11, 4), Vector3i(11, 10, 2), Vector3i(10, 7, 6), Vector3i(7, 1, 8),
		Vector3i(3, 9, 4), Vector3i(3, 4, 2), Vector3i(3, 2, 6), Vector3i(3, 6, 8), Vector3i(3, 8, 9),
		Vector3i(4, 9, 5), Vector3i(2, 4, 11), Vector3i(6, 2, 10), Vector3i(8, 6, 7), Vector3i(9, 8, 1)
	]
	var refined: Array[Vector3i] = []
	for face in faces:
		var ab_index := points.size()
		points.append((points[face.x] + points[face.y]).normalized())
		var bc_index := points.size()
		points.append((points[face.y] + points[face.z]).normalized())
		var ca_index := points.size()
		points.append((points[face.z] + points[face.x]).normalized())
		refined.append(Vector3i(face.x, ab_index, ca_index))
		refined.append(Vector3i(face.y, bc_index, ab_index))
		refined.append(Vector3i(face.z, ca_index, bc_index))
		refined.append(Vector3i(ab_index, bc_index, ca_index))
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for face in refined:
		var a := points[face.x]
		var b := points[face.y]
		var c := points[face.z]
		if (b - a).cross(c - a).dot(a + b + c) < 0.0:
			var swap := b
			b = c
			c = swap
		var va := _distort_slope_rock_vertex(a)
		var vb := _distort_slope_rock_vertex(b)
		var vc := _distort_slope_rock_vertex(c)
		var normal := (vb - va).cross(vc - va).normalized()
		surface.set_normal(normal)
		surface.add_vertex(va)
		surface.set_normal(normal)
		surface.add_vertex(vb)
		surface.set_normal(normal)
		surface.add_vertex(vc)
	return surface.commit()

func _distort_slope_rock_vertex(direction: Vector3) -> Vector3:
	var primary := sin(direction.x * 17.0 + direction.y * 11.0 + direction.z * 19.0) * 0.12
	var secondary := cos(direction.x * 9.0 - direction.y * 15.0 + direction.z * 7.0) * 0.065
	var vertical_bias := direction.y * 0.045
	return direction.normalized() * 0.72 * (1.0 + primary + secondary + vertical_bias)


func _rebuild_slope_rocks(sliced := false) -> void:
	# V15.17 : rochers et parois scannés (Poly Haven, CC0, allégés à 3 500–6 000
	# triangles). Répartis par tronçons de 400 m : chaque tronçon est un
	# MultiMesh séparé, donc les tronçons hors champ ou au-delà de 230 m ne sont
	# pas dessinés.
	# V15.91 : en montée, tronçon par tronçon dans une racine cachée, échangée à la fin.
	var generation := _rebuild_generation
	var target := slope_rock_root
	if sliced:
		target = Node3D.new()
		target.name = "InstancedSlopeRocks"
		target.visible = false
		add_child(target)
	else:
		for child in slope_rock_root.get_children():
			child.queue_free()
	_rock_build = target
	var rng := RandomNumberGenerator.new()
	rng.seed = 110066 + current_zone * 7919
	var boulder_models := ["namaqualand_boulder_02", "namaqualand_boulder_04"]
	var chunk_length := 400.0
	var chunk_count := 31
	for chunk in range(chunk_count):
		var chunk_start := 80.0 - float(chunk) * chunk_length
		var transforms := {"namaqualand_boulder_02": [], "namaqualand_boulder_04": [], "rock_face_01": [], "rock_face_02": []}
		# Blocs épars sur les terrasses et au pied des parois.
		for index in range(70):
			var side := -1.0 if index % 2 == 0 else 1.0
			var world_z := chunk_start - rng.randf() * chunk_length
			# Plus dense près du chemin, comme les éboulis de l'image de référence.
			var x := side * (PATH_EDGE + 1.1 + pow(rng.randf(), 1.8) * 27.0)
			var scale := rng.randf_range(0.3, 1.1) * (1.5 if absf(x) > 14.0 else 1.0)
			var ground_y := _terrain_vertex_height(x, world_z, side, terrain_shape_noise, terrain_detail_noise)
			var basis := Basis.IDENTITY.rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(scale, scale * rng.randf_range(0.75, 1.15), scale))
			transforms[boulder_models[index % 2]].append(Transform3D(basis, Vector3(x, ground_y - 0.12 * scale, world_z)))
		# Parois rocheuses le long du ressaut de falaise, tournées vers le chemin.
		var face_z := chunk_start - rng.randf_range(0.0, 10.0)
		while face_z > chunk_start - chunk_length:
			for side in [-1.0, 1.0]:
				if rng.randf() < 0.35:
					continue
				# V15.29 : côté vallée, les parois flotteraient au-dessus de la pente.
				if side < 0.0:
					continue
				# Affleurements au pied du premier ressaut et sur le second (V15.31 :
				# plus grands, ils forment la paroi calcaire au-dessus du chemin).
				var upper := rng.randf() < 0.35
				var x: float = side * (rng.randf_range(21.5, 24.5) if upper else rng.randf_range(8.4, 11.0))
				var ground_y := _terrain_vertex_height(x, face_z, side, terrain_shape_noise, terrain_detail_noise) - 0.6
				var scale := rng.randf_range(1.6, 2.8)
				var yaw: float = (PI * 0.5 if side < 0.0 else -PI * 0.5) + rng.randf_range(-0.5, 0.5)
				var basis := Basis.IDENTITY.rotated(Vector3.UP, yaw).scaled(Vector3(scale, scale * rng.randf_range(0.9, 1.5), scale))
				var model := "rock_face_01" if rng.randf() < 0.5 else "rock_face_02"
				transforms[model].append(Transform3D(basis, Vector3(x, ground_y - 0.4, face_z)))
			face_z -= rng.randf_range(9.0, 17.0)
		# V15.49 : crêtes rocheuses au bord du chemin, côté montagne : une rangée
		# d'affleurements à demi enterrés casse la pente herbeuse, comme les rochers
		# calcaires qui bordent le sentier sur l'image de référence.
		var crag_z := chunk_start - rng.randf_range(0.0, 8.0)
		while crag_z > chunk_start - chunk_length:
			if rng.randf() < 0.62:
				var crag_x := rng.randf_range(6.2, 8.2)
				var crag_y := _terrain_vertex_height(crag_x, crag_z, 1.0, terrain_shape_noise, terrain_detail_noise)
				var crag_scale := rng.randf_range(0.95, 1.7)
				var crag_yaw := -PI * 0.5 + rng.randf_range(-0.7, 0.7)
				var crag_basis := Basis.IDENTITY.rotated(Vector3.UP, crag_yaw).scaled(Vector3(crag_scale, crag_scale * rng.randf_range(0.8, 1.3), crag_scale))
				var crag_model := "rock_face_02" if rng.randf() < 0.6 else "namaqualand_boulder_04"
				transforms[crag_model].append(Transform3D(crag_basis, Vector3(crag_x, crag_y - 0.5 * crag_scale, crag_z)))
			crag_z -= rng.randf_range(7.0, 15.0)
		# V15.58 : pierres à demi enterrées à cheval sur le bord du chemin, des deux
		# côtés, par petits groupes : le bord n'est plus une ligne droite. Elles
		# restent au-delà de x = 3,7 m (rocher dirigé : centre à |x| ≤ 2,5 m).
		var edge_z := chunk_start - rng.randf_range(0.0, 4.0)
		while edge_z > chunk_start - chunk_length:
			var edge_side := -1.0 if rng.randf() < 0.5 else 1.0
			for member in range(rng.randi_range(1, 3)):
				var ex := edge_side * (PATH_EDGE + rng.randf_range(-0.1, 0.7))
				var ez := edge_z + rng.randf_range(-1.2, 1.2)
				var e_scale := rng.randf_range(0.26, 0.55)
				var e_y := _terrain_vertex_height(ex, ez, edge_side, terrain_shape_noise, terrain_detail_noise)
				var e_basis := Basis.IDENTITY.rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(e_scale, e_scale * rng.randf_range(0.55, 0.9), e_scale))
				transforms[boulder_models[member % 2]].append(Transform3D(e_basis, Vector3(ex, e_y - 0.3 * e_scale, ez)))
			edge_z -= rng.randf_range(2.5, 6.0)
		_add_cliff_chunk(chunk, chunk_start, chunk_length)
		_emit_rock_bins(transforms, "ScannedRocks", chunk, chunk_start, 230.0, true)
		if _slice_due(sliced):
			await _next_slice()
			if generation != _rebuild_generation:
				if _rock_build == target:
					_rock_build = null
				target.queue_free()
				return
	_rock_build = null
	if sliced:
		slope_rock_root.queue_free()
		slope_rock_root = target
		target.visible = true

# V15.66 — Vraies falaises (retour de mARIUS : « pas de falaises ») : les deux
# ressauts du versant (x ≈ 10 m et x ≈ 24 m, 10 à 12 m de haut) sont couverts
# d'une paroi continue de grandes faces rocheuses scannées, qui se chevauchent ;
# au-dessus, des aiguilles calcaires de 15 à 25 m, comme les pitons de l'image
# de référence (pas sur l'autre versant : le terrain lointain les laissait flotter). Tirage à part
# (graine propre) : les rochers déjà placés ne bougent pas.
const CLIFF_FACE_MODELS := ["rock_face_01", "rock_face_02"]

func _add_cliff_chunk(chunk: int, chunk_start: float, chunk_length: float) -> void:
	var placed := cliff_transforms(chunk, chunk_start, chunk_length)
	_emit_rock_bins(placed.walls, "CliffWall", chunk, chunk_start, 420.0, true)
	_emit_rock_bins(placed.spires, "Spires", chunk, chunk_start, 1100.0, false)

# V15.67 (perf des zones hautes) : un MultiMesh dessine toutes ses instances et
# choisit un seul niveau de détail pour tout le lot. Les tronçons de 400 m sont
# coupés en lots de 100 m : la portée de visibilité, le cadrage et les niveaux de
# détail des rochers scannés (générés à l'import) agissent enfin lot par lot ;
# pendant la chute, la caméra qui plonge vers la vallée ne dessine plus 400 m de
# rochers en pleine définition.
const ROCK_BIN_M := 100.0

func _emit_rock_bins(lists: Dictionary, prefix: String, chunk: int, chunk_start: float, visible_range: float, shadows: bool) -> void:
	for model in lists.keys():
		var bins := {}
		for xf in lists[model]:
			var b := int(floor((chunk_start - (xf as Transform3D).origin.z) / ROCK_BIN_M))
			if not bins.has(b):
				bins[b] = []
			bins[b].append(xf)
		for b in bins.keys():
			var list: Array = bins[b]
			var multimesh := MultiMesh.new()
			multimesh.transform_format = MultiMesh.TRANSFORM_3D
			multimesh.mesh = _scanned_rock_mesh(model)
			multimesh.instance_count = list.size()
			for i in range(list.size()):
				multimesh.set_instance_transform(i, list[i])
			var rocks := MultiMeshInstance3D.new()
			rocks.name = "%s_%s_%02d_%d" % [prefix, model, chunk, b]
			rocks.multimesh = multimesh
			rocks.material_override = _scanned_rock_material(model)
			rocks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			rocks.visibility_range_end = visible_range
			(_rock_build if is_instance_valid(_rock_build) else slope_rock_root).add_child(rocks)

## Positions des parois et des aiguilles d'un tronçon (séparé pour les tests).
func cliff_transforms(chunk: int, chunk_start: float, chunk_length: float) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 520031 + current_zone * 104729 + chunk * 7
	var walls := {"rock_face_01": [], "rock_face_02": []}
	var spires := {"rock_face_01": [], "rock_face_02": []}
	# Paroi du premier ressaut (pied vers x = 9,8 m) puis du second (x ≈ 23,5 m).
	for band in [[10.6, 3.4, 4.4, 11.0, 15.0], [24.6, 3.0, 4.0, 13.0, 19.0]]:
		var z := chunk_start - rng.randf_range(0.0, 6.0)
		while z > chunk_start - chunk_length:
			var model: String = CLIFF_FACE_MODELS[0] if rng.randf() < 0.7 else CLIFF_FACE_MODELS[1]
			# rock_face_02 est deux fois plus petit : on le grandit d'autant.
			var size: float = rng.randf_range(band[1], band[2]) * (1.0 if model == "rock_face_01" else 1.7)
			var x: float = band[0] + rng.randf_range(-0.6, 0.8)
			var foot := _terrain_vertex_height(x - 1.2, z, 1.0, terrain_shape_noise, terrain_detail_noise)
			var yaw := -PI * 0.5 + rng.randf_range(-0.32, 0.32)
			var basis := Basis.IDENTITY.rotated(Vector3.UP, yaw).scaled(Vector3(size, size * rng.randf_range(0.95, 1.3), size))
			walls[model].append(Transform3D(basis, Vector3(x, foot - 1.4, z)))
			z -= rng.randf_range(band[3], band[4])
	# Aiguilles : faces étirées en hauteur, deux par piton, tournées l'une contre l'autre.
	var spire_z := chunk_start - rng.randf_range(10.0, 60.0)
	while spire_z > chunk_start - chunk_length:
		var far_side := false
		var x := rng.randf_range(30.0, 35.5)
		var foot := _terrain_vertex_height(x, spire_z, -1.0 if x < 0.0 else 1.0, terrain_shape_noise, terrain_detail_noise)
		var height := rng.randf_range(7.0, 10.5) * (1.4 if far_side else 1.0)
		var width := rng.randf_range(2.6, 3.6) * (1.4 if far_side else 1.0)
		for piece in 2:
			var yaw := rng.randf_range(0.0, TAU) + float(piece) * 2.4
			var basis := Basis.IDENTITY.rotated(Vector3.UP, yaw).scaled(Vector3(width, height * (1.0 - 0.28 * piece), width))
			var offset := Vector3(rng.randf_range(-1.5, 1.5), -1.5, rng.randf_range(-1.5, 1.5)) * (1.0 + float(piece))
			spires["rock_face_02"].append(Transform3D(basis, Vector3(x, foot, spire_z) + offset))
		spire_z -= rng.randf_range(45.0, 110.0)
	return {"walls": walls, "spires": spires}

static var _scanned_mesh_cache: Dictionary = {}
static var _contact_shadow_mesh: ArrayMesh
static var _contact_shadow_material: StandardMaterial3D

# V15.34 — Lisibilité des objets de jeu posés sur le sentier (éboulis à
# éviter, offrandes) : roche à liseré chaud et ombre de contact franche.
func hazard_rock_material(model: String) -> ShaderMaterial:
	var key := "hazard_" + model
	if not shared_materials.has(key):
		var material := _scanned_rock_material(model).duplicate() as ShaderMaterial
		material.set_shader_parameter("rim_strength", 0.22)
		material.set_shader_parameter("brightness", 0.92)
		shared_materials[key] = material
	return shared_materials[key]

# Disque d'ombre douce couché sur le sentier (pente de 8°), sans primitive.
func add_contact_shadow(parent: Node3D, radius: float, strength: float = 0.78) -> MeshInstance3D:
	if _contact_shadow_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var sides := 28
		var rings := [[0.0, 1.0], [0.45, 0.82], [0.75, 0.42], [1.0, 0.0]]
		for ring_index in range(rings.size() - 1):
			var r0: float = rings[ring_index][0]
			var a0: float = rings[ring_index][1]
			var r1: float = rings[ring_index + 1][0]
			var a1: float = rings[ring_index + 1][1]
			for i in range(sides):
				var t0 := TAU * float(i) / float(sides)
				var t1 := TAU * float(i + 1) / float(sides)
				var p00 := Vector3(cos(t0) * r0, 0.0, sin(t0) * r0)
				var p01 := Vector3(cos(t1) * r0, 0.0, sin(t1) * r0)
				var p10 := Vector3(cos(t0) * r1, 0.0, sin(t0) * r1)
				var p11 := Vector3(cos(t1) * r1, 0.0, sin(t1) * r1)
				for v in [[p00, a0], [p11, a1], [p10, a1], [p00, a0], [p01, a0], [p11, a1]]:
					st.set_color(Color(0.0, 0.0, 0.0, v[1]))
					st.set_normal(Vector3.UP)
					st.add_vertex(v[0])
		_contact_shadow_mesh = st.commit()
		_contact_shadow_material = StandardMaterial3D.new()
		_contact_shadow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_contact_shadow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_contact_shadow_material.vertex_color_use_as_albedo = true
		_contact_shadow_material.albedo_color = Color(0.12, 0.07, 0.03, 1.0)
		_contact_shadow_material.cull_mode = BaseMaterial3D.CULL_DISABLED
		_contact_shadow_material.render_priority = -1
	var shadow := MeshInstance3D.new()
	shadow.name = "ContactShadow"
	shadow.mesh = _contact_shadow_mesh
	var material := _contact_shadow_material.duplicate() as StandardMaterial3D
	material.albedo_color.a = strength
	shadow.material_override = material
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shadow.position = Vector3(0.0, 0.035, 0.0)
	shadow.rotation.x = deg_to_rad(8.0)
	shadow.scale = Vector3(radius, 1.0, radius)
	parent.add_child(shadow)
	return shadow
# Luminance moyenne des photos scannées (mesurée sur *_diff_1k.jpg) :
# [valeurs linéaires (Forward+), valeurs sRGB (Compatibility)].
const SCANNED_ROCK_LUMINANCE := {"namaqualand_boulder_02": [0.101, 0.326], "namaqualand_boulder_04": [0.117, 0.354], "rock_face_01": [0.134, 0.374], "rock_face_02": [0.147, 0.402]}

func _scanned_rock_mesh(model: String) -> Mesh:
	if not _scanned_mesh_cache.has(model):
		_scanned_mesh_cache[model] = load("res://assets/models/%s/%s.obj" % [model, model])
	return _scanned_mesh_cache[model]

func _scanned_rock_material(model: String) -> ShaderMaterial:
	var key := "scan_" + model
	if shared_materials.has(key):
		return shared_materials[key]
	var base := "res://assets/models/%s/%s_" % [model, model]
	var material := ShaderMaterial.new()
	material.shader = SCANNED_ROCK_SHADER
	material.set_shader_parameter("albedo_tex", load(base + "diff_1k.jpg"))
	material.set_shader_parameter("normal_tex", load(base + "nor_gl_1k.jpg"))
	material.set_shader_parameter("arm_tex", load(base + "arm_1k.jpg"))
	# Même roche que les falaises du biome : les scans orangés deviennent calcaire.
	var palette: Dictionary = TerrainSurface.BIOME_SURFACES[current_zone]
	material.set_shader_parameter("tint", palette.rock)
	material.set_shader_parameter("recolor", 0.8)
	var luminance: Array = SCANNED_ROCK_LUMINANCE.get(model, [0.12, 0.35])
	material.set_shader_parameter("lum_ref", luminance[0])
	material.set_shader_parameter("lum_ref_srgb", luminance[1])
	shared_materials[key] = material
	return material

func _add_chunked_vegetation(rng: RandomNumberGenerator, sliced := false) -> void:
	var generation := _rebuild_generation
	# V15.22 : oliviers (ou cyprès, arbres brûlés selon le biome), arbustes et
	# herbes sèches en cartes de feuillage. Tronçons courts pour que seuls les
	# abords de la caméra soient dessinés (herbes : 80 m, arbres : 400 m).
	var tree_meshes: Array[Mesh] = [Vegetation.build_tree(current_zone, 4101 + current_zone * 31), Vegetation.build_tree(current_zone, 7703 + current_zone * 31), Vegetation.build_tree(current_zone, 9907 + current_zone * 31)]
	var bark := Vegetation.bark_material(current_zone)
	var leaf := Vegetation.leaf_material(current_zone)
	for mesh in tree_meshes:
		mesh.surface_set_material(0, bark)
		if mesh.get_surface_count() > 1:
			mesh.surface_set_material(1, leaf)
	var shrub_mesh := Vegetation.build_shrub(5150 + current_zone)
	shrub_mesh.surface_set_material(0, Vegetation.shrub_material(current_zone))
	var grass_mesh := Vegetation.build_grass_tuft()
	grass_mesh.surface_set_material(0, Vegetation.grass_material(current_zone))
	var palette := Vegetation.palette(current_zone)
	var chunk_length := 400.0
	for chunk in range(31):
		var chunk_start := 80.0 - float(chunk) * chunk_length
		var per_mesh: Array = [[], [], []]
		for index in range(12):
			var side := -1.0 if index % 2 == 0 else 1.0
			var world_z := chunk_start - rng.randf() * chunk_length
			var x := side * rng.randf_range(7.0, 30.0)
			var scale := rng.randf_range(0.85, 1.3)
			var basis := Basis.IDENTITY.rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * scale)
			per_mesh[index % 3].append(Transform3D(basis, Vector3(x, _terrain_height_at(x, world_z) - 0.1, world_z)))
		for m in range(3):
			_add_vegetation_multimesh(tree_meshes[m], per_mesh[m], "Trees_%02d_%d" % [chunk, m], 260.0, true)
		# V15.29 : oliveraies sur les terrasses et au fond de la vallée.
		var grove: Array = [[], [], []]
		for index in range(36):
			var world_z := chunk_start - rng.randf() * chunk_length
			var x := -rng.randf_range(14.0, 125.0)
			var scale := rng.randf_range(0.9, 1.4)
			var basis := Basis.IDENTITY.rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * scale)
			grove[index % 3].append(Transform3D(basis, Vector3(x, _terrain_height_at(x, world_z) - 0.1, world_z)))
		for m in range(3):
			_add_vegetation_multimesh(tree_meshes[m], grove[m], "ValleyGrove_%02d_%d" % [chunk, m], 320.0, false)
		# V15.32 : buissons par bosquets de 2 à 4, plus nombreux près du chemin.
		var shrubs: Array = []
		for index in range(22):
			var side := -1.0 if index % 2 == 0 else 1.0
			var world_z := chunk_start - rng.randf() * chunk_length
			var x := side * (PATH_EDGE + 0.7 + pow(rng.randf(), 1.7) * 24.0)
			for member in range(rng.randi_range(2, 4)):
				var mx := x + rng.randf_range(-1.3, 1.3)
				var mz := world_z + rng.randf_range(-1.3, 1.3)
				if absf(mx) < PATH_EDGE + 0.4:
					continue
				var basis := Basis.IDENTITY.rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.7, 1.45))
				shrubs.append(Transform3D(basis, Vector3(mx, _terrain_height_at(mx, mz) - 0.08, mz)))
		_add_vegetation_multimesh(shrub_mesh, shrubs, "Shrubs_%02d" % chunk, 160.0, false)
		if _slice_due(sliced):
			await _next_slice()
			if generation != _rebuild_generation:
				return
	# V15.32 (DA, lot 5) : l'herbe pousse en touffes groupées, serrées le long du
	# chemin et au pied des pierres, au lieu d'un semis régulier ; une touffe sur
	# trois est plus verte (couleur par instance).
	var grass_chunk := 80.0
	var clusters_per_chunk := int(105.0 * float(palette.grass_density))
	for chunk in range(int(12000.0 / grass_chunk)):
		var chunk_start := 80.0 - float(chunk) * grass_chunk
		var tufts: Array = []
		var tints: Array = []
		for index in range(clusters_per_chunk):
			var side := -1.0 if index % 2 == 0 else 1.0
			var world_z := chunk_start - rng.randf() * grass_chunk
			var x := side * (PATH_EDGE + 0.15 + pow(rng.randf(), 1.9) * 21.0)
			var green := rng.randf() < 0.36
			var cluster_tint := Color(0.74, 0.98, 0.78) if green else Color(1.0, rng.randf_range(0.92, 1.0), rng.randf_range(0.85, 1.0))
			var radius := rng.randf_range(0.6, 1.8)
			for member in range(rng.randi_range(4, 9)):
				var angle := rng.randf_range(0.0, TAU)
				var r := sqrt(rng.randf()) * radius
				var tx := x + cos(angle) * r
				var tz := world_z + sin(angle) * r
				if absf(tx) < PATH_EDGE - 0.1:
					continue
				var s := rng.randf_range(0.75, 1.55) * (1.0 - 0.35 * r / maxf(radius, 0.01))
				var basis := Basis.IDENTITY.rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s * rng.randf_range(0.85, 1.35), s))
				tufts.append(Transform3D(basis, Vector3(tx, _terrain_height_at(tx, tz) - 0.04, tz)))
				tints.append(cluster_tint)
		# V15.58 : touffes à cheval sur le bord du chemin, qui débordent un peu sur
		# la terre battue : le bord se lit comme un sentier, pas comme une ligne.
		for edge_index in range(int(14.0 * float(palette.grass_density))):
			var edge_side := -1.0 if edge_index % 2 == 0 else 1.0
			var edge_z := chunk_start - rng.randf() * grass_chunk
			var edge_x := edge_side * (PATH_EDGE + rng.randf_range(-0.3, 0.5))
			var edge_radius := rng.randf_range(0.35, 0.85)
			var edge_tint := Color(1.0, rng.randf_range(0.92, 1.0), rng.randf_range(0.85, 1.0))
			for member in range(rng.randi_range(3, 6)):
				var angle := rng.randf_range(0.0, TAU)
				var r := sqrt(rng.randf()) * edge_radius
				var tx := edge_x + cos(angle) * r
				var tz := edge_z + sin(angle) * r
				if absf(tx) < PATH_EDGE - 0.45:
					continue
				var s := rng.randf_range(0.6, 1.2)
				var basis := Basis.IDENTITY.rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s * rng.randf_range(0.85, 1.3), s))
				tufts.append(Transform3D(basis, Vector3(tx, maxf(_terrain_height_at(tx, tz), _surface_height(tz)) - 0.04, tz)))
				tints.append(edge_tint)
		_add_vegetation_multimesh(grass_mesh, tufts, "Grass_%03d" % chunk, 110.0, false, tints)
		if _slice_due(sliced):
			await _next_slice()
			if generation != _rebuild_generation:
				return

func _add_vegetation_multimesh(mesh: Mesh, transforms: Array, node_name: String, visible_range: float, shadows: bool, colors: Array = []) -> void:
	if transforms.is_empty():
		return
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = not colors.is_empty()
	multimesh.mesh = mesh
	multimesh.instance_count = transforms.size()
	for i in range(transforms.size()):
		multimesh.set_instance_transform(i, transforms[i])
		if multimesh.use_colors:
			multimesh.set_instance_color(i, colors[i])
	var instance := MultiMeshInstance3D.new()
	instance.name = node_name
	instance.multimesh = multimesh
	instance.visibility_range_end = visible_range
	instance.visibility_range_end_margin = 12.0
	instance.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_dressing_build.add_child(instance)

func _build_olive_canopy_mesh() -> Mesh:
	# Couronne d'olivier composée de bouquets asymétriques, instanciable en MultiMesh.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cluster_mesh := SphereMesh.new()
	cluster_mesh.radius = 0.58
	cluster_mesh.height = 0.72
	cluster_mesh.radial_segments = 9
	cluster_mesh.rings = 5
	var offsets := [Vector3(-0.42, 0.02, 0.0), Vector3(0.34, 0.08, 0.08), Vector3(-0.05, 0.38, -0.24), Vector3(0.48, -0.12, -0.28), Vector3(-0.48, -0.18, 0.28)]
	var scales := [Vector3(1.05, 0.72, 0.82), Vector3(1.12, 0.78, 0.88), Vector3(0.88, 0.82, 0.76), Vector3(0.78, 0.68, 0.72), Vector3(0.76, 0.66, 0.74)]
	for i in range(offsets.size()):
		var basis := Basis.IDENTITY.scaled(scales[i]).rotated(Vector3.UP, float(i) * 0.71)
		surface.append_from(cluster_mesh, 0, Transform3D(basis, offsets[i]))
	return surface.commit()


func _build_dry_shrub_mesh() -> Mesh:
	# Touffes basses séparées pour casser la répétition des buissons sphériques.
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tuft := SphereMesh.new()
	tuft.radius = 0.48
	tuft.height = 0.78
	tuft.radial_segments = 8
	tuft.rings = 4
	var offsets := [Vector3(0.0, 0.18, 0.0), Vector3(-0.48, 0.22, 0.12), Vector3(0.42, 0.28, -0.16), Vector3(0.08, 0.42, 0.42), Vector3(-0.16, 0.34, -0.42)]
	var scales := [Vector3(0.78, 0.62, 0.78), Vector3(0.72, 0.48, 0.66), Vector3(0.68, 0.56, 0.72), Vector3(0.62, 0.52, 0.62), Vector3(0.66, 0.46, 0.58)]
	for i in range(offsets.size()):
		surface.append_from(tuft, 0, Transform3D(Basis.IDENTITY.scaled(scales[i]), offsets[i]))
	return surface.commit()


func _rebuild_environment_dressing(sliced := false) -> void:
	# La végétation et les vestiges sont instanciés : des centaines de silhouettes
	# pour quelques appels de rendu, sans créer des milliers de Nodes.
	# V15.91 : construit dans _dressing_build (caché), échangé par _step_dressing.
	var generation := _rebuild_generation
	var rng := RandomNumberGenerator.new()
	rng.seed = 713000 + current_zone * 7919

	# V15.30 : fûts de colonnes brisés (kit de pierre) au lieu de cônes.
	var ruin_mesh := RuinsKit.column(1.0, 0.42, 0.37, 0.9, 3)
	var fallen_mesh := BoxMesh.new()
	fallen_mesh.size = Vector3(1.0, 0.42, 0.72)

	var ruins := MultiMesh.new()
	ruins.transform_format = MultiMesh.TRANSFORM_3D
	ruins.use_colors = true
	ruins.mesh = ruin_mesh
	ruins.instance_count = 64
	var fallen := MultiMesh.new()
	fallen.transform_format = MultiMesh.TRANSFORM_3D
	fallen.use_colors = true
	fallen.mesh = fallen_mesh
	fallen.instance_count = 128

	var stone_tint := _palette("ridge_light")
	for index in range(ruins.instance_count):
		var side := -1.0 if index % 2 == 0 else 1.0
		var world_z := rng.randf_range(-11800.0, 0.0)
		var x := side * rng.randf_range(8.5, 31.0)
		var ground_y := _terrain_height_at(x, world_z)
		var height := rng.randf_range(1.8, 4.8)
		var scale := Vector3(rng.randf_range(0.72, 1.25), height, rng.randf_range(0.72, 1.25))
		var basis := Basis.IDENTITY.scaled(scale).rotated(Vector3.UP, rng.randf_range(0.0, TAU))
		ruins.set_instance_transform(index, Transform3D(basis, Vector3(x, ground_y + height * 0.5, world_z)))
		var tone := rng.randf_range(0.78, 1.16)
		ruins.set_instance_color(index, Color(stone_tint.r * tone, stone_tint.g * tone, stone_tint.b * tone, 1.0))

	for index in range(fallen.instance_count):
		var side := -1.0 if index % 2 == 0 else 1.0
		var world_z := rng.randf_range(-11900.0, 70.0)
		var x := side * rng.randf_range(8.0, 32.5)
		var ground_y := _terrain_height_at(x, world_z)
		var scale := Vector3(rng.randf_range(0.8, 2.2), rng.randf_range(0.7, 1.5), rng.randf_range(0.8, 2.0))
		var basis := Basis.IDENTITY.scaled(scale).rotated(Vector3.UP, rng.randf_range(0.0, TAU))
		fallen.set_instance_transform(index, Transform3D(basis, Vector3(x, ground_y + 0.18 * scale.y, world_z)))
		var tone := rng.randf_range(0.72, 1.12)
		fallen.set_instance_color(index, Color(stone_tint.r * tone, stone_tint.g * tone, stone_tint.b * tone, 1.0))

	for entry in [
		{"multi":ruins, "name":"BrokenHilltopSteles", "material":_shared_material("stone"), "shadow":true},
		{"multi":fallen, "name":"ScatteredRuinBlocks", "material":_shared_material("ridge_light"), "shadow":false}
	]:
		var instance := MultiMeshInstance3D.new()
		instance.name = str(entry.name)
		instance.multimesh = entry.multi
		instance.material_override = entry.material
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if bool(entry.shadow) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var dressing_material := (entry.material as StandardMaterial3D).duplicate() as StandardMaterial3D
		dressing_material.vertex_color_use_as_albedo = true
		instance.material_override = dressing_material
		_dressing_build.add_child(instance)

	await _add_chunked_vegetation(rng, sliced)
	if generation != _rebuild_generation:
		return

	# Temples en ruine : de vrais points focaux architecturaux, pas seulement des stèles.
	for temple_index in range(6):
		var temple_z := -260.0 - float(temple_index) * 1880.0
		var temple_side := -1.0 if temple_index % 2 == 0 else 1.0
		# V15.29 : à gauche, le sanctuaire se dresse en contrebas, dans la vallée.
		var temple_x := temple_side * rng.randf_range(13.5, 19.0) if temple_side > 0.0 else -rng.randf_range(38.0, 52.0)
		var temple := Node3D.new()
		temple.name = "RuinedSanctuary_%02d" % temple_index
		temple.position = Vector3(temple_x, _terrain_height_at(temple_x, temple_z), temple_z)
		temple.rotation.y = deg_to_rad(90.0 if temple_side < 0.0 else -90.0)
		_dressing_build.add_child(temple)
		_add_ruined_temple(temple, rng, temple_index)
		if _slice_due(sliced):
			await _next_slice()
			if generation != _rebuild_generation:
				return

	# Des foyers espacés ponctuent la route sans multiplier les sources lumineuses.
	for fire_index in range(12):
		var world_z := -180.0 - float(fire_index) * 930.0
		var side := -1.0 if fire_index % 2 == 0 else 1.0
		var x := side * (PATH_EDGE + 0.85)
		var fire := Node3D.new()
		fire.name = "RoadsideBrazier_%02d" % fire_index
		fire.position = Vector3(x, _terrain_height_at(x, world_z), world_z)
		_dressing_build.add_child(fire)
		_add_brazier(fire, Vector3.ZERO)


func _rebuild_road_details() -> void:
	for child in road_detail_root.get_children():
		child.queue_free()
	# V15.31 : les bordures continues sont retirées ; le talus d'herbe sèche, les
	# murets et les ruines mises en scène dessinent le bord du sentier.

func _palette(role: String) -> Color:
	# V15.58 (DA) : pierre calcaire et feux chauds à toutes les altitudes ; la
	# zone se lit à la teinte de la pierre (brune, cendrée, marbre), plus en vert,
	# violet ou bleu. Seul le feu dépasse 45 % de saturation.
	match current_zone:
		1:
			match role:
				"paving_a": return Color("7d6f60")
				"paving_b": return Color("66594c")
				"curb": return Color("857565")
				"ridge": return Color("4d443b")
				"ridge_light": return Color("74675a")
				"stone": return Color("857565")
				"dark": return Color("463e36")
				"wood": return Color("4a3c30")
				"flame": return Color("ffa95a")
				"foliage": return Color("626c48")
		2:
			match role:
				"paving_a": return Color("6e625c")
				"paving_b": return Color("5a4f4a")
				"curb": return Color("77695f")
				"ridge": return Color("453b38")
				"ridge_light": return Color("6c5d56")
				"stone": return Color("756a63")
				"dark": return Color("3a3230")
				"wood": return Color("3e3230")
				"flame": return Color("ff8a45")
				"foliage": return Color("5e5040")
		3:
			match role:
				"paving_a": return Color("b9b3a8")
				"paving_b": return Color("a39d92")
				"curb": return Color("c4bdb1")
				"ridge": return Color("6a6860")
				"ridge_light": return Color("aaa49a")
				"stone": return Color("cdc7bc")
				"dark": return Color("7a756d")
				"wood": return Color("8a8278")
				"flame": return Color("ffc27a")
				"foliage": return Color("7e8670")
	if role == "paving_a": return Color("827365")
	if role == "paving_b": return Color("6c6055")
	if role == "curb": return Color("8b7b6a")
	if role == "ridge": return Color("51483f")
	if role == "ridge_light": return Color("75685b")
	if role == "foliage": return Color("68734d")
	return Color("8a7767") if role == "stone" else Color("49443f") if role == "dark" else Color("514237") if role == "wood" else Color("ff9b52")

func _add_ruined_temple(parent: Node3D, rng: RandomNumberGenerator, variant: int) -> void:
	var stone := _shared_material("ridge_light")
	var shadow_stone := _shared_material("stone")
	var dark_stone := _shared_material("dark")
	# Socle à degrés : le sanctuaire doit sembler construit dans la montagne.
	for tier in range(3):
		var platform := MeshInstance3D.new()
		var platform_mesh := BoxMesh.new()
		platform_mesh.size = Vector3(8.7 - float(tier) * 0.48, 0.24, 6.35 - float(tier) * 0.42)
		platform.mesh = platform_mesh
		platform.position.y = 0.12 + float(tier) * 0.24
		platform.material_override = shadow_stone if tier == 0 else stone
		parent.add_child(platform)
	# Dalles de seuil et marches frontales, avec une profondeur régulière.
	for step in range(4):
		var stair := MeshInstance3D.new()
		var stair_mesh := BoxMesh.new()
		stair_mesh.size = Vector3(4.0 - float(step) * 0.18, 0.18, 0.58)
		stair.mesh = stair_mesh
		stair.position = Vector3(0.0, 0.42 + float(step) * 0.18, 3.15 + float(step) * 0.48)
		stair.material_override = shadow_stone
		parent.add_child(stair)
	# Colonnes doriques : bases, fûts légèrement galbés et chapiteaux en deux pièces.
	var column_tops: Array[Vector2] = []
	for row in range(2):
		for column in range(4):
			if (variant + row * 3 + column) % 7 == 0:
				continue
			var x := -2.65 + float(column) * 1.76
			var z := -1.55 if row == 0 else 1.55
			var height := rng.randf_range(2.85, 3.28)
			var base_ring := MeshInstance3D.new()
			var base_mesh := CylinderMesh.new()
			base_mesh.top_radius = 0.34
			base_mesh.bottom_radius = 0.39
			base_mesh.height = 0.18
			base_mesh.radial_segments = 12
			base_ring.mesh = base_mesh
			base_ring.position = Vector3(x, 0.62, z)
			base_ring.material_override = shadow_stone
			parent.add_child(base_ring)
			var shaft := MeshInstance3D.new()
			var shaft_mesh := CylinderMesh.new()
			shaft_mesh.top_radius = 0.25
			shaft_mesh.bottom_radius = 0.34
			shaft_mesh.height = height
			shaft_mesh.radial_segments = 14
			shaft_mesh.rings = 4
			shaft.mesh = shaft_mesh
			shaft.position = Vector3(x, 0.78 + height * 0.5, z)
			shaft.material_override = stone
			parent.add_child(shaft)
			var echinus := MeshInstance3D.new()
			var echinus_mesh := CylinderMesh.new()
			echinus_mesh.top_radius = 0.39
			echinus_mesh.bottom_radius = 0.27
			echinus_mesh.height = 0.22
			echinus_mesh.radial_segments = 12
			echinus.mesh = echinus_mesh
			echinus.position = Vector3(x, 0.78 + height + 0.11, z)
			echinus.material_override = shadow_stone
			parent.add_child(echinus)
			var abacus := MeshInstance3D.new()
			var abacus_mesh := BoxMesh.new()
			abacus_mesh.size = Vector3(0.82, 0.18, 0.82)
			abacus.mesh = abacus_mesh
			abacus.position = Vector3(x, 0.78 + height + 0.29, z)
			abacus.material_override = stone
			parent.add_child(abacus)
			column_tops.append(Vector2(x, 0.78 + height + 0.38))
	# Linteaux périphériques : segments séparés et quelques ruptures visibles.
	for row in range(2):
		var beam := MeshInstance3D.new()
		var beam_mesh := BoxMesh.new()
		beam_mesh.size = Vector3(7.1, 0.34, 0.48)
		beam.mesh = beam_mesh
		beam.position = Vector3(0.0, 4.45, -1.55 if row == 0 else 1.55)
		beam.material_override = shadow_stone
		parent.add_child(beam)
	for side in [-1.0, 1.0]:
		var side_beam := MeshInstance3D.new()
		var side_mesh := BoxMesh.new()
		side_mesh.size = Vector3(0.42, 0.32, 3.1)
		side_beam.mesh = side_mesh
		side_beam.position = Vector3(side * 3.35, 4.42, 0.0)
		side_beam.material_override = stone
		parent.add_child(side_beam)
	# Fronton triangulaire en géométrie réelle, ouvert vers l'approche du temple.
	var pediment_surface := SurfaceTool.new()
	pediment_surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	pediment_surface.add_vertex(Vector3(-3.55, 4.66, 1.82))
	pediment_surface.add_vertex(Vector3(3.55, 4.66, 1.82))
	pediment_surface.add_vertex(Vector3(0.0, 6.18, 1.82))
	pediment_surface.generate_normals()
	var pediment := MeshInstance3D.new()
	pediment.mesh = pediment_surface.commit()
	pediment.material_override = stone
	parent.add_child(pediment)
	# Tympan : disque solaire sculptural et petite statue votive stylisée.
	var relief := MeshInstance3D.new()
	var relief_mesh := CylinderMesh.new()
	relief_mesh.top_radius = 0.48
	relief_mesh.bottom_radius = 0.48
	relief_mesh.height = 0.13
	relief_mesh.radial_segments = 20
	relief.mesh = relief_mesh
	relief.position = Vector3(0.0, 5.12, 1.91)
	relief.rotation.x = deg_to_rad(90.0)
	relief.material_override = dark_stone
	parent.add_child(relief)
	var votive := Node3D.new()
	votive.position = Vector3(0.0, 5.13, 2.04)
	parent.add_child(votive)
	var torso := MeshInstance3D.new()
	var torso_mesh := CapsuleMesh.new()
	torso_mesh.radius = 0.19
	torso_mesh.height = 0.82
	torso.mesh = torso_mesh
	torso.position.y = 0.18
	torso.material_override = shadow_stone
	votive.add_child(torso)
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.17
	head_mesh.height = 0.34
	head.mesh = head_mesh
	head.position.y = 0.73
	head.material_override = stone
	votive.add_child(head)
	for arm_side in [-1.0, 1.0]:
		var arm := MeshInstance3D.new()
		var arm_mesh := CylinderMesh.new()
		arm_mesh.top_radius = 0.065
		arm_mesh.bottom_radius = 0.09
		arm_mesh.height = 0.48
		arm.mesh = arm_mesh
		arm.position = Vector3(arm_side * 0.23, 0.31, 0.0)
		arm.rotation.z = deg_to_rad(arm_side * -28.0)
		arm.material_override = shadow_stone
		votive.add_child(arm)
	# Fragments effondrés au sol : une colonne et des blocs de corniche.
	var fallen_column := MeshInstance3D.new()
	var fallen_mesh := CylinderMesh.new()
	fallen_mesh.top_radius = 0.30
	fallen_mesh.bottom_radius = 0.34
	fallen_mesh.height = 2.7
	fallen_mesh.radial_segments = 12
	fallen_column.mesh = fallen_mesh
	fallen_column.position = Vector3(rng.randf_range(-4.4, 4.4), 0.55, rng.randf_range(-3.7, 3.7))
	fallen_column.rotation.z = deg_to_rad(82.0)
	fallen_column.rotation.x = rng.randf_range(-0.12, 0.12)
	fallen_column.material_override = stone
	parent.add_child(fallen_column)
	for fragment_index in range(3):
		var fragment := MeshInstance3D.new()
		var fragment_mesh := BoxMesh.new()
		fragment_mesh.size = Vector3(rng.randf_range(0.8, 1.6), 0.28, 0.42)
		fragment.mesh = fragment_mesh
		fragment.position = Vector3(rng.randf_range(-3.8, 3.8), 0.58, rng.randf_range(-2.8, 2.8))
		fragment.rotation.y = rng.randf_range(-0.8, 0.8)
		fragment.rotation.z = rng.randf_range(-0.12, 0.12)
		fragment.material_override = shadow_stone
		parent.add_child(fragment)

func _add_brazier(parent: Node3D, local_position: Vector3) -> void:
	var dark_stone := _shared_material("dark")
	var bronze := _shared_material("wood")
	var pedestal := MeshInstance3D.new()
	var pedestal_mesh := CylinderMesh.new()
	pedestal_mesh.top_radius = 0.16
	pedestal_mesh.bottom_radius = 0.25
	pedestal_mesh.height = 0.62
	pedestal_mesh.radial_segments = 12
	pedestal.mesh = pedestal_mesh
	pedestal.position = local_position + Vector3(0.0, 0.31, 0.0)
	pedestal.material_override = dark_stone
	parent.add_child(pedestal)
	var bowl := MeshInstance3D.new()
	bowl.mesh = RuinsKit.bowl(0.36, 0.19, 0.26)
	bowl.position = local_position + Vector3(0.0, 0.72, 0.0)
	bowl.material_override = bronze
	parent.add_child(bowl)
	var ember := GPUParticles3D.new()
	ember.name = "LivingBrazierFlame"
	ember.amount = 12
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
	particle_material.scale_min = 0.2
	particle_material.scale_max = 0.45
	particle_material.color = _palette("flame")
	ember.process_material = particle_material
	# Finitions DA : des étincelles fines au lieu de sphères lumineuses ; la flamme
	# elle-même est une carte vivante (RuinsKit.flame).
	var ember_mesh := SphereMesh.new()
	ember_mesh.radius = 0.03
	ember_mesh.height = 0.06
	ember_mesh.radial_segments = 6
	ember_mesh.rings = 3
	ember.draw_pass_1 = ember_mesh
	var fire_card := RuinsKit.flame(0.5, 0.72, local_position.x * 0.37 + local_position.z * 0.11, 1.4)
	fire_card.position = local_position + Vector3(0.0, 0.76, 0.0)
	parent.add_child(fire_card)
	ember.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ember)
	_add_omni_glow(parent, local_position + Vector3(0.0, 0.95, 0.0), _palette("flame"), 0.48, 5.5)

func _add_olive_tree(parent: Node3D, local_position: Vector3, tree_scale: float) -> void:
	# V15.22 : même olivier noueux à feuillage découpé que la végétation instanciée.
	var key := "landmark_tree"
	if not shared_materials.has(key):
		var mesh := Vegetation.build_tree(current_zone, 1201 + current_zone * 31)
		mesh.surface_set_material(0, Vegetation.bark_material(current_zone))
		if mesh.get_surface_count() > 1:
			mesh.surface_set_material(1, Vegetation.leaf_material(current_zone))
		shared_materials[key] = mesh
	var tree := MeshInstance3D.new()
	tree.mesh = shared_materials[key]
	tree.position = local_position
	tree.rotation.y = local_position.x * 1.7
	tree.scale = Vector3.ONE * tree_scale * 1.15
	parent.add_child(tree)

func _add_dry_shrub(parent: Node3D, local_position: Vector3) -> void:
	var key := "landmark_shrub"
	if not shared_materials.has(key):
		var mesh := Vegetation.build_shrub(611 + current_zone)
		mesh.surface_set_material(0, Vegetation.shrub_material(current_zone))
		shared_materials[key] = mesh
	var shrub := MeshInstance3D.new()
	shrub.mesh = shared_materials[key]
	shrub.position = local_position
	parent.add_child(shrub)

func _add_landmark(index: int) -> void:
	var root := Node3D.new()
	var landmark_z := -index * 7.5 - 2.0
	var landmark_x := -(PATH_EDGE + 0.9) if index % 2 == 0 else PATH_EDGE + 0.9
	root.position = Vector3(landmark_x, _terrain_height_at(landmark_x, landmark_z), landmark_z)
	landmark_root.add_child(root)
	var stone_mat := _shared_material("stone")
	if index % 4 == 1:
		var tree_side := -1.0 if landmark_x < 0.0 else 1.0
		# V15.31 : l'olivier recule du bord pour ne pas boucher le premier plan.
		var tree_x := tree_side * 3.6
		var tree_y := _terrain_height_at(landmark_x + tree_x, landmark_z) - root.position.y
		_add_olive_tree(root, Vector3(tree_x, tree_y, 0.0), 0.9 + float(index % 3) * 0.12)
	if index % 4 == 2:
		_add_dry_shrub(root, Vector3.ZERO)
	# V15.31 : les portiques, stèles à relique, obélisques et piliers génériques
	# sont remplacés par les ruines mises en scène (scripts/stage_set.gd).
	# Chaque biome possède des silhouettes propres, pas seulement une teinte.
	if current_zone == 1 and index % 4 == 1:
		# V15.25 : cyprès des Bois de l'Oubli (même maillage que la végétation).
		_add_olive_tree(root, Vector3(-0.6, 0.0, 0.5), 1.25)
		return

	if current_zone == 2 and index % 4 != 3:
		# V15.25 : blocs de roche scannés et brûlés au lieu de cônes.
		var shard_models := ["rock_face_01", "rock_face_02", "namaqualand_boulder_04"]
		for shard_index in range(3):
			var model: String = shard_models[(shard_index + index) % 3]
			var shard := MeshInstance3D.new()
			shard.mesh = _scanned_rock_mesh(model)
			shard.material_override = _scanned_rock_material(model)
			var shard_scale := 0.55 + float((shard_index + index) % 3) * 0.2
			shard.scale = Vector3(shard_scale, shard_scale * 1.2, shard_scale)
			shard.position = Vector3(-0.9 + float(shard_index) * 0.9, -0.15, float(shard_index % 2) * 0.4)
			shard.rotation.y = float(index * 3 + shard_index) * 1.3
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
	# V15.23 : pierre et bois des temples, stèles et repères en textures photo
	# (calcaire Rock051, écorce Bark015), projetées en coordonnées monde.
	if role in ["stone", "curb", "ridge", "ridge_light", "dark", "paving_a", "paving_b"]:
		material.albedo_texture = TerrainSurface.ROCK_ALBEDO
		material.normal_texture = TerrainSurface.ROCK_NORMAL
		material.normal_scale = 1.0
		material.albedo_color = (_palette(role) * 1.55).clamp()
		material.uv1_triplanar = true
		material.uv1_world_triplanar = true
		material.uv1_scale = Vector3(0.55, 0.55, 0.55)
		material.roughness = 0.9
	elif role == "wood":
		material.albedo_texture = Vegetation.BARK_ALBEDO
		material.normal_texture = Vegetation.BARK_NORMAL
		material.normal_scale = 1.0
		material.albedo_color = (_palette(role) * 1.8).clamp()
		material.uv1_triplanar = true
		material.uv1_scale = Vector3(1.2, 1.2, 1.2)
	if role == "flame":
		material.emission_enabled = true
		material.emission = _palette("flame")
		material.emission_energy_multiplier = 1.4
	shared_materials[role] = material
	return material

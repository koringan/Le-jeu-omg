extends RefCounted

# V16.0 — Textures procédurales raccordables et matériaux de terrain par biome.
# Les anciennes textures 128 px n'étaient pas raccordables : chaque répétition
# laissait une couture visible. Ici, chaque canal est généré sans couture
# (Noise.get_seamless_image) puis regroupé dans une seule texture RGBA :
#   R : grain du sol, G : fissures (cellulaire), B : grain fin, A : variation large.

const TERRAIN_SHADER := preload("res://shaders/mountain_terrain.gdshader")
const TEXTURE_SIZE := 256
# V15.9 : textures photo CC0 (ambientCG) — voir assets/CREDITS.md.
const SOIL_ALBEDO := preload("res://assets/textures/Ground102_1K-JPG_Color.jpg")
const SOIL_NORMAL := preload("res://assets/textures/Ground102_1K-JPG_NormalGL.jpg")
const ROCK_ALBEDO := preload("res://assets/textures/Rock051_1K-JPG_Color.jpg")
const ROCK_NORMAL := preload("res://assets/textures/Rock051_1K-JPG_NormalGL.jpg")
# Part de recoloration vers la palette : le Sentier garde la photo d'origine.
const PHOTO_RECOLOR := [0.2, 0.8, 0.9, 0.75]

# Palettes de surface par biome : poussière ocre, humus et mousse,
# basalte et braises, marbre et neige.
const BIOME_SURFACES := [
	{
		# Référence : chemin de terre battue, herbes sèches dorées, calcaire gris-beige.
		"soil": Color("675847"), "dust": Color("948270"), "rock": Color("a39885"),
		"rock_dark": Color("4a4038"), "strata": Color("b3a895"), "vegetation": Color("7d7244"),
		"vegetation_amount": 0.8, "snow_amount": 0.0, "ember_strength": 0.0
	},
	{
		# V15.52 : herbe sèche olive-or (DA : jamais de vert vif ; le cyprès seul est sombre).
		"soil": Color("5c4e3b"), "dust": Color("877862"), "rock": Color("8b8677"),
		"rock_dark": Color("3f362d"), "strata": Color("a59c86"), "vegetation": Color("757042"),
		"vegetation_amount": 0.6, "snow_amount": 0.0, "ember_strength": 0.0
	},
	{
		# V15.52 : calcaire brûlé et cendre au lieu du basalte noir ; quelques braises
		# dans les fissures, plus de veines de lave (DA : fumée grise, braises).
		"soil": Color("4f4440"), "dust": Color("736862"), "rock": Color("6e645e"),
		"rock_dark": Color("33292a"), "strata": Color("8a7d76"), "vegetation": Color("5a4a3a"),
		"vegetation_amount": 0.12, "snow_amount": 0.0, "ember_strength": 0.32
	},
	{
		# V15.52 : marbre clair et calcaire pâle (DA), un peu de givre seulement.
		"soil": Color("7a766f"), "dust": Color("a29d94"), "rock": Color("b4b0a7"),
		"rock_dark": Color("575660"), "strata": Color("d0cbc0"), "vegetation": Color("7b8068"),
		"vegetation_amount": 0.22, "snow_amount": 0.12, "ember_strength": 0.0
	}
]

static var _cache: Dictionary = {}

static func get_textures(zone_index: int) -> Dictionary:
	if _cache.has(zone_index):
		return _cache[zone_index]
	return store_images(zone_index, build_images(zone_index))


static func has_textures(zone_index: int) -> bool:
	return _cache.has(zone_index)


## V15.91 : textures du biome à partir des images de build_images (fil principal).
static func store_images(zone_index: int, images: Dictionary) -> Dictionary:
	if _cache.has(zone_index):
		return _cache[zone_index]
	var result := {
		"detail": ImageTexture.create_from_image(images.detail),
		"albedo": ImageTexture.create_from_image(images.albedo),
		"normal": ImageTexture.create_from_image(images.normal)
	}
	_cache[zone_index] = result
	return result


## V15.91 : images du biome, sans ressource de rendu : appelable depuis un fil.
static func build_images(zone_index: int) -> Dictionary:
	var seed_base := 110700 + zone_index * 7919
	var soil := _seamless_channel(_noise(seed_base, FastNoiseLite.TYPE_SIMPLEX, 0.03, 4))
	var crack_noise := _noise(seed_base + 11, FastNoiseLite.TYPE_CELLULAR, 0.028, 1)
	crack_noise.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	crack_noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	crack_noise.cellular_jitter = 0.9
	var cracks := _seamless_channel(crack_noise)
	var grain := _seamless_channel(_noise(seed_base + 23, FastNoiseLite.TYPE_SIMPLEX, 0.14, 2))
	var macro := _seamless_channel(_noise(seed_base + 37, FastNoiseLite.TYPE_SIMPLEX, 0.009, 3))
	var pixel_count := TEXTURE_SIZE * TEXTURE_SIZE
	var packed := PackedByteArray()
	packed.resize(pixel_count * 4)
	var gray := PackedByteArray()
	gray.resize(pixel_count * 4)
	var heights := PackedFloat32Array()
	heights.resize(pixel_count)
	for i in range(pixel_count):
		var r := soil[i]
		# Fissures fines : la distance cellulaire est courbée pour garder des
		# arêtes nettes et de larges plaques rocheuses.
		var crack := int(clampf(pow(float(cracks[i]) / 255.0, 0.55) * 255.0, 0.0, 255.0))
		var b := grain[i]
		var a := macro[i]
		var o := i * 4
		packed[o] = r
		packed[o + 1] = crack
		packed[o + 2] = b
		packed[o + 3] = a
		# Texture grise historique (pavés, pierres, bois) : même rendu tonal qu'avant,
		# mais désormais raccordable.
		var value := clampf(0.68 + (float(r) / 255.0 - 0.5) * 0.42 + (float(b) / 255.0 - 0.5) * 0.1, 0.28, 1.0)
		gray[o] = int(value * 255.0)
		gray[o + 1] = int(value * 0.985 * 255.0)
		gray[o + 2] = int(value * 0.96 * 255.0)
		gray[o + 3] = 255
		heights[i] = float(crack) / 255.0 * 0.6 + float(r) / 255.0 * 0.25 + float(b) / 255.0 * 0.15
	var detail_image := Image.create_from_data(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8, packed)
	detail_image.generate_mipmaps()
	var gray_image := Image.create_from_data(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8, gray)
	gray_image.generate_mipmaps()
	var normal_image := _normal_from_heights(heights, 5.5)
	normal_image.generate_mipmaps(true)
	return {"detail": detail_image, "albedo": gray_image, "normal": normal_image}

static func create_material(zone_index: int, rock_bias: float, use_vertex_tint: bool) -> ShaderMaterial:
	var textures := get_textures(zone_index)
	var palette: Dictionary = BIOME_SURFACES[clampi(zone_index, 0, BIOME_SURFACES.size() - 1)]
	var material := ShaderMaterial.new()
	material.shader = TERRAIN_SHADER
	material.set_shader_parameter("detail_tex", textures.detail)
	material.set_shader_parameter("detail_normal", textures.normal)
	material.set_shader_parameter("soil_color", palette.soil)
	material.set_shader_parameter("dust_color", palette.dust)
	material.set_shader_parameter("rock_color", palette.rock)
	material.set_shader_parameter("rock_dark_color", palette.rock_dark)
	material.set_shader_parameter("strata_color", palette.strata)
	material.set_shader_parameter("vegetation_color", palette.vegetation)
	material.set_shader_parameter("vegetation_amount", palette.vegetation_amount)
	material.set_shader_parameter("snow_amount", palette.snow_amount)
	material.set_shader_parameter("ember_strength", palette.ember_strength)
	material.set_shader_parameter("rock_bias", rock_bias)
	material.set_shader_parameter("use_vertex_tint", 1.0 if use_vertex_tint else 0.0)
	material.set_shader_parameter("soil_albedo", SOIL_ALBEDO)
	material.set_shader_parameter("soil_normal", SOIL_NORMAL)
	material.set_shader_parameter("rock_albedo", ROCK_ALBEDO)
	material.set_shader_parameter("rock_normal", ROCK_NORMAL)
	material.set_shader_parameter("photo_recolor", PHOTO_RECOLOR[clampi(zone_index, 0, PHOTO_RECOLOR.size() - 1)])
	return material

static func _noise(noise_seed: int, noise_type: int, frequency: float, octaves: int) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = noise_seed
	noise.noise_type = noise_type
	noise.frequency = frequency
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM if octaves > 1 else FastNoiseLite.FRACTAL_NONE
	noise.fractal_octaves = maxi(octaves, 1)
	noise.fractal_gain = 0.5
	noise.fractal_lacunarity = 2.0
	return noise

static func _seamless_channel(noise: FastNoiseLite) -> PackedByteArray:
	var image := noise.get_seamless_image(TEXTURE_SIZE, TEXTURE_SIZE, false, false, 0.12, true)
	if image.get_format() != Image.FORMAT_L8:
		image.convert(Image.FORMAT_L8)
	return image.get_data()

static func _normal_from_heights(heights: PackedFloat32Array, strength: float) -> Image:
	var size := TEXTURE_SIZE
	var data := PackedByteArray()
	data.resize(size * size * 4)
	for y in range(size):
		var row := y * size
		var up := ((y - 1 + size) % size) * size
		var down := ((y + 1) % size) * size
		for x in range(size):
			var left := (x - 1 + size) % size
			var right := (x + 1) % size
			var dx := heights[row + right] - heights[row + left]
			var dy := heights[down + x] - heights[up + x]
			var normal := Vector3(-dx * strength, -dy * strength, 1.0).normalized()
			var o := (row + x) * 4
			data[o] = int((normal.x * 0.5 + 0.5) * 255.0)
			data[o + 1] = int((normal.y * 0.5 + 0.5) * 255.0)
			data[o + 2] = int((normal.z * 0.5 + 0.5) * 255.0)
			data[o + 3] = 255
	return Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, data)

extends RefCounted
## V15.90 : le Dévers se lit sur le chemin (DA « Une journée d'Hellade »).
##
## Depuis le Dévers (slope_devers.gd), pentes et raidillons penchent d'un côté,
## mais rien ne le montrait : le joueur découvrait la dérive en la subissant.
## Comme sur un vrai sentier de montagne, l'eau d'orage a creusé en travers du
## chemin des rigoles en biais qui descendent vers le côté bas, la terre y est
## lavée et le gravier s'y amasse au bord. Le joueur voit à l'avance de quel côté
## le prochain tronçon penche, et de combien.
##
## Une texture d'une ligne (R = force du dévers 0..1, G = côté : 0 vallée, 1 paroi),
## une tranche de SLICE_M mètres de jeu par texel, lue par shaders/path_ground.gdshader.
## Purement visuel : aucune clé de sauvegarde, rien ne change à la dérive.

const SlopeDevers = preload("res://scripts/slope_devers.gd")

const SLICE_M := 5.0
const WINDOW := 256
## Mètres gardés derrière le rocher ; la fenêtre est refaite à REBUILD_AHEAD_M de sa fin.
const BEHIND_M := 200.0
const REBUILD_AHEAD_M := 700.0
## Dérive (m/s) qui donne la marque la plus forte : celle d'un raidillon.
const FULL_DRIFT := 0.5

var origin_m := -1.0
var ramp := -1.0
var summit_m := -1.0
var _image: Image
var _texture: ImageTexture


## Force (0..1) et côté (-1 vallée, +1 paroi) du dévers à la position donnée.
static func mark_at(position_m: float, summit_count: int, band_summit_m: float = 0.0) -> Vector2:
	# V15.9x : le côté suit les bascules par douzième de montée (slope_devers.band_side).
	var drift := SlopeDevers.drift_at(position_m, band_summit_m) * SlopeDevers.ramp(summit_count)
	return Vector2(clampf(absf(drift) / FULL_DRIFT, 0.0, 1.0), 1.0 if drift > 0.0 else -1.0)


## Refait la fenêtre si le rocher approche de sa fin ou si le rampage a changé.
## Renvoie true quand la texture a été refaite.
func update(material: ShaderMaterial, position_m: float, summit_count: int, new_summit_m: float = 0.0) -> bool:
	var new_ramp := SlopeDevers.ramp(summit_count)
	var end_m := origin_m + SLICE_M * WINDOW
	if origin_m >= 0.0 and is_equal_approx(new_ramp, ramp) and is_equal_approx(new_summit_m, summit_m) and position_m >= origin_m + BEHIND_M * 0.5 and position_m <= end_m - REBUILD_AHEAD_M:
		return false
	ramp = new_ramp
	summit_m = new_summit_m
	origin_m = maxf(0.0, floorf((position_m - BEHIND_M) / SLICE_M) * SLICE_M)
	if _image == null:
		_image = Image.create(WINDOW, 1, false, Image.FORMAT_RG8)
	for k in WINDOW:
		# Milieu de la tranche, pour ne pas mordre sur le tronçon voisin.
		var mark := mark_at(origin_m + (float(k) + 0.5) * SLICE_M, summit_count, summit_m)
		_image.set_pixel(k, 0, Color(mark.x, 1.0 if mark.y > 0.0 else 0.0, 0.0))
	if _texture == null:
		_texture = ImageTexture.create_from_image(_image)
	else:
		_texture.update(_image)
	if material != null:
		material.set_shader_parameter("devers_tex", _texture)
		material.set_shader_parameter("devers_origin_m", origin_m)
		material.set_shader_parameter("devers_slice_m", SLICE_M)
		material.set_shader_parameter("devers_slices", float(WINDOW))
	return true


func texture() -> ImageTexture:
	return _texture

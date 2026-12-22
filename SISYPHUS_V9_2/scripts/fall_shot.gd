extends RefCounted
## Plan sur Sisyphe pendant la chute : une fois le rocher écrasé en bas, la caméra coupe
## sur lui, resté au sommet, pour les dernières images du temps d'arrêt. La chute ne dure
## pas plus longtemps : le plan prend la fin de FALL_IMPACT_HOLD. main.gd le cadre.

const AscentCycle = preload("res://scripts/ascent_cycle.gd")

## Temps laissé au choc du rocher avant de couper (s).
const AFTER_IMPACT := 0.6
const DURATION := AscentCycle.FALL_IMPACT_HOLD - AFTER_IMPACT
## Place de la caméra (m, depuis les pieds) : en contrebas, un peu de côté, face à lui.
const FROM := Vector3(1.25, 0.95, 3.75)
const TO := Vector3(1.0, 1.05, 3.15)
## Ce que la caméra vise au-dessus des pieds (m).
const AIM := Vector3(0.0, 1.05, 0.0)
const FOV := 38.0
## La caméra ne descend jamais plus près du chemin (m).
const CLEARANCE := 0.45
## Lumière d'appoint du plan : la nuit, la lune est dans son dos et on ne verrait qu'une ombre.
const LAMP_PLACE := Vector3(-1.5, 0.9, 0.6)
const LAMP_NIGHT := 4.5
const LAMP_DAY := 1.2


## Avancement du plan (0-1) ; négatif tant que le rocher n'a pas fini de s'écraser.
static func progress(phase_timer: float, roll_time: float) -> float:
	return (phase_timer - AscentCycle.FALL_TEETER - roll_time - AFTER_IMPACT) / DURATION


## Position de la caméra, depuis les pieds de Sisyphe : elle se rapproche doucement.
static func eye(feet: Vector3, u: float) -> Vector3:
	return feet + FROM.lerp(TO, smoothstep(0.0, 1.0, clampf(u, 0.0, 1.0)))


## Lampe accrochée à la caméra, éteinte hors du plan ; sans ombre, elle ne porte qu'à lui.
static func make_lamp() -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.name = "FallShotLamp"
	lamp.position = LAMP_PLACE
	lamp.omni_range = 7.0
	lamp.light_color = Color("c3d0ee")
	lamp.light_specular = 0.2
	lamp.shadow_enabled = false
	lamp.visible = false
	return lamp


static func light(lamp: OmniLight3D, night: float) -> void:
	lamp.light_color = Color("ffdcae").lerp(Color("c3d0ee"), night)
	lamp.light_energy = lerpf(LAMP_DAY, LAMP_NIGHT, night)

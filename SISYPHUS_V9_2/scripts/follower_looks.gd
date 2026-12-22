extends RefCounted
## Dix personnes pour la procession : traits, âge, peau, cheveux et coiffe de chaque Fidèle.
## tools/couture/visages.gd en tire un maillage de tête par personne
## (assets/characters/visages/fidele_<n>.res) ; follower_figure.gd choisit les couleurs.
## Après une modification des traits ou des coiffes : relancer tools/couture/visages.sh.
##
## Traits, en proportion : width (visage), jaw (mâchoire), cheek (joues, négatif = creusées),
## nose (saillie, mm), hook (nez busqué, mm), wide (ailes du nez), chin (menton, mm),
## brow (arcade, mm), tall (hauteur du crâne), age (traits qui tombent).

const COUNT := 10
const LOOKS := [
	# 0 : homme mûr, large, barbe courte.
	{"female": false, "hair": "Buzzed", "beard": 0.55, "headgear": "", "tone": Color("4a3a2e"), "skin": Color(0.97, 0.92, 0.88), "rough": 1.0,
		"width": 0.05, "jaw": 0.12, "cheek": 0.05, "nose": 2.0, "hook": 0.0, "wide": 0.2, "chin": 0.0, "brow": 2.0, "tall": -0.03, "age": 0.4},
	# 1 : jeune femme aux cheveux longs, bandeau de laine.
	{"female": true, "hair": "Long", "beard": 0.0, "headgear": "band", "gear": Color("9c3f2e"), "tone": Color("6b4a30"), "skin": Color(1.0, 0.97, 0.94), "rough": 1.0,
		"width": -0.04, "jaw": -0.05, "cheek": 0.0, "nose": -1.0, "hook": 0.0, "wide": -0.05, "chin": 1.0, "brow": -1.0, "tall": 0.0, "age": 0.0},
	# 2 : femme au visage rond, chignon noir.
	{"female": true, "hair": "Chignon", "beard": 0.0, "headgear": "", "tone": Color("251b16"), "skin": Color(0.84, 0.74, 0.66), "rough": 0.95,
		"width": 0.07, "jaw": 0.08, "cheek": 0.12, "nose": -2.0, "hook": 0.0, "wide": 0.22, "chin": -4.0, "brow": -1.0, "tall": -0.02, "age": 0.15},
	# 3 : jeune homme mince, sans barbe.
	{"female": false, "hair": "SimpleParted", "beard": 0.0, "headgear": "", "tone": Color("7a5636"), "skin": Color(1.0, 0.98, 0.96), "rough": 0.92,
		"width": -0.06, "jaw": -0.1, "cheek": -0.03, "nose": 1.0, "hook": -1.0, "wide": -0.1, "chin": 2.0, "brow": -2.0, "tall": 0.02, "age": 0.0},
	# 4 : vieux sage chauve à longue barbe blanche.
	{"female": false, "hair": "", "beard": 1.7, "headgear": "", "tone": Color("cfc8ba"), "skin": Color(0.95, 0.88, 0.84), "rough": 1.1,
		"width": -0.03, "jaw": -0.06, "cheek": -0.14, "nose": 5.0, "hook": 3.0, "wide": 0.2, "chin": 0.0, "brow": 3.0, "tall": 0.03, "age": 1.0},
	# 5 : femme âgée, voile de laine sur des cheveux gris.
	{"female": true, "hair": "Chignon", "beard": 0.0, "headgear": "veil", "gear": Color("a89a80"), "tone": Color("a39a8e"), "skin": Color(0.95, 0.88, 0.83), "rough": 1.1,
		"width": 0.0, "jaw": -0.04, "cheek": -0.12, "nose": 3.0, "hook": 2.0, "wide": 0.14, "chin": 2.0, "brow": 1.0, "tall": 0.0, "age": 1.0},
	# 6 : femme au chignon châtain, bandeau clair.
	{"female": true, "hair": "Chignon", "beard": 0.0, "headgear": "band", "gear": Color("d8c9a6"), "tone": Color("6e4327"), "skin": Color(0.94, 0.87, 0.81), "rough": 1.0,
		"width": -0.01, "jaw": 0.04, "cheek": 0.03, "nose": 2.0, "hook": 1.5, "wide": 0.05, "chin": 3.0, "brow": 0.0, "tall": 0.02, "age": 0.25},
	# 7 : berger hâlé sous son chapeau de paille.
	{"female": false, "hair": "Buzzed", "beard": 0.35, "headgear": "petasos", "gear": Color("c6a766"), "tone": Color("3a2a1e"), "skin": Color(0.8, 0.69, 0.6), "rough": 1.1,
		"width": 0.02, "jaw": 0.02, "cheek": -0.08, "nose": 3.0, "hook": 0.0, "wide": 0.3, "chin": -2.0, "brow": 2.0, "tall": 0.0, "age": 0.6},
	# 8 : homme au nez busqué, barbe noire pleine.
	{"female": false, "hair": "SimpleParted", "beard": 1.2, "headgear": "", "tone": Color("211915"), "skin": Color(0.87, 0.77, 0.69), "rough": 1.0,
		"width": 0.0, "jaw": 0.05, "cheek": 0.0, "nose": 5.0, "hook": 4.0, "wide": 0.1, "chin": 0.0, "brow": 1.0, "tall": 0.03, "age": 0.3},
	# 9 : femme à la peau brune, voile rouge sombre.
	{"female": true, "hair": "Long", "beard": 0.0, "headgear": "veil", "gear": Color("7a4038"), "tone": Color("2a1f19"), "skin": Color(0.74, 0.62, 0.53), "rough": 0.95,
		"width": 0.02, "jaw": -0.02, "cheek": 0.06, "nose": 0.0, "hook": 0.0, "wide": 0.2, "chin": -1.0, "brow": 0.0, "tall": 0.0, "age": 0.1},
]
const EYE_MALE := 1.698
const EYE_FEMALE := 1.656
## Au-dessous (depuis les yeux), le cou est commun à tous : la tête s'y raccorde.
const NECK := -0.165


## Fidèle d'un rang donné : une femme sur deux, des deux côtés du chemin.
static func look_index(index: int) -> int:
	var female := (index + index / 2) % 2 == 1
	var found := index % COUNT
	while bool(LOOKS[found].female) != female:
		found = (found + 1) % COUNT
	return found


## Déplace un point de la tête (repos) selon les traits. La même fonction sert à la peau,
## aux yeux, aux sourcils, aux cheveux et à la barbe : tout reste ajusté.
static func shape(p: Vector3, look: Dictionary) -> Vector3:
	var eye := EYE_FEMALE if bool(look.female) else EYE_MALE
	var y := p.y - eye
	var on := smoothstep(NECK + 0.01, NECK + 0.055, y)
	if on <= 0.0:
		return p
	var front := smoothstep(-0.01, 0.06, p.z)
	var age := float(look.age)
	var out := p
	var widen := float(look.width) + float(look.jaw) * _bell(y, -0.085, 0.045) * lerpf(0.35, 1.0, front)
	widen += float(look.cheek) * _bell(y, -0.048, 0.03) * front * smoothstep(0.02, 0.045, absf(p.x))
	widen -= 0.05 * age * _bell(y, 0.02, 0.03) * front
	out.x += p.x * widen * on
	# Joues creusées ou pleines : aussi en profondeur.
	out.z += float(look.cheek) * 0.05 * _bell(absf(p.x), 0.042, 0.018) * _bell(y, -0.05, 0.03) * front
	# Nez : arête, pointe, ailes.
	var ridge := smoothstep(0.07, 0.1, p.z) * exp(-pow(p.x / 0.02, 2.0))
	out.z += (float(look.nose) * _bell(y, -0.04, 0.022) + float(look.hook) * _bell(y, -0.022, 0.012)) * 0.001 * ridge
	out.y -= (float(look.hook) * 0.5 + 3.0 * age) * 0.001 * ridge * _bell(y, -0.045, 0.014)
	out.x += p.x * float(look.wide) * smoothstep(0.07, 0.09, p.z) * _bell(y, -0.05, 0.012) * exp(-pow(p.x / 0.03, 2.0))
	# Menton et arcade.
	var chin := _bell(y, -0.115, 0.025) * exp(-pow(p.x / 0.04, 2.0)) * front
	out.y -= float(look.chin) * 0.001 * chin
	out.z += float(look.chin) * 0.0008 * chin
	out.z += float(look.brow) * 0.001 * _bell(y, 0.016, 0.012) * front * exp(-pow(p.x / 0.05, 2.0))
	# L'âge : joues et coins de la bouche qui tombent.
	out.y -= 0.004 * age * _bell(absf(p.x), 0.035, 0.016) * _bell(y, -0.075, 0.025) * front
	out.y += maxf(0.0, y) * float(look.tall) * on
	return out


static func _bell(v: float, center: float, spread: float) -> float:
	return exp(-pow((v - center) / spread, 2.0))

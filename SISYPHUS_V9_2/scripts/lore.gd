extends RefCounted

# Les Chants de Corinthe (lore). Dix-sept fragments gravés par les Fidèles,
# débloqués par des mesures que le jeu tient déjà (ascent_rites.stats() et
# "fates_total"). Ils ne donnent aucun bonus : ils racontent le mythe.
# Bible du lore : https://claude.ai/artifact/EtigFBSSBrjM7KvpD6YNbr
# Données et règles pures ; ascent_rites.gd les affiche et les sauvegarde.

const CHANTS := [
	{"key": "exil", "title": "I. L'exil", "stat": "record", "goal": 100.0,
		"text": "On l'appelait roi de Corinthe. Ici, on ne l'appelle plus. Le chemin des exilés commence où finit son nom."},
	{"key": "source", "title": "II. La source", "stat": "record", "goal": 500.0,
		"text": "Pour une source dans sa ville, il a dit à un père qui lui avait pris sa fille. La source coule encore. Zeus s'en souvient."},
	{"key": "sommet", "title": "III. Le premier sommet", "stat": "summits", "goal": 1.0,
		"text": "Là-haut, une main que personne ne voit a touché le rocher. Il est retombé. Sisyphe redescend, sans hâte."},
	{"key": "chaines", "title": "IV. Les chaînes", "stat": "record", "goal": 1000.0,
		"text": "Quand la Mort vint le prendre, il lui demanda comment se fermaient ses fers. Thanatos montra. Pendant des jours, personne ne mourut."},
	{"key": "seuil", "title": "V. Le seuil", "stat": "record", "goal": 1500.0,
		"text": "Ici commence le marbre, ici l'on est regardé. Il pousse comme on parle à quelqu'un qui feint de ne pas entendre."},
	{"key": "merope", "title": "VI. Mérope", "stat": "summits", "goal": 3.0,
		"text": "Il dit à sa femme : ne m'enterre pas. Elle pleura et obéit. Ce fut sa dernière ruse, la seule où il eut besoin d'elle."},
	{"key": "permission", "title": "VII. La permission", "stat": "fates", "goal": 1.0,
		"text": "Aux Enfers, il se plaignit d'être sans sépulture. Hadès, juste, le laissa remonter punir l'impie. Il ne redescendit pas."},
	{"key": "atlas", "title": "VIII. Atlas", "stat": "guardians", "goal": 1.0,
		"text": "Atlas porte le ciel sans jamais le poser. Il a regardé passer le rocher sans un mot. Entre condamnés, on ne se plaint pas."},
	{"key": "hermes", "title": "IX. Hermès", "stat": "summits", "goal": 5.0,
		"text": "C'est Hermès qui vint le reprendre, par le col, sans un mot. Le dieu des chemins sait aussi les effacer."},
	{"key": "cri", "title": "X. Le cri", "stat": "cries", "goal": 1.0,
		"text": "Les dieux attendaient une plainte. Ils ont entendu autre chose."},
	{"key": "fideles", "title": "XI. Les Fidèles", "stat": "vows_kept", "goal": 3.0,
		"text": "À Corinthe, on n'a pas tout oublié. La nuit, certains montent verser de l'huile au pied des stèles et graver ce qu'il a dit."},
	{"key": "jugement", "title": "XII. Le jugement", "stat": "summits", "goal": 10.0,
		"text": "Zeus voulait pour l'homme aux mille ruses une peine qui ne laisse plus le temps de penser. Zeus s'est trompé."},
	{"key": "persephone", "title": "XIII. Perséphone", "stat": "fates", "goal": 10.0,
		"text": "Elle avait cru à sa plainte. Elle sait, maintenant. Pourtant ses grenades tombent encore sur le chemin."},
	{"key": "olympe", "title": "XIV. Plus haut que l'Olympe", "stat": "record", "goal": 10000.0,
		"text": "La montagne n'a plus de nom. Les dieux doivent baisser les yeux pour le voir. Ils n'aiment pas ça."},
	{"key": "pli", "title": "XV. Le pli", "stat": "summits", "goal": 20.0,
		"text": "Il connaît chaque pierre et l'endroit où le rocher hésite. Ce qui était une peine est devenu un savoir."},
	{"key": "silence", "title": "XVI. Le silence", "stat": "fates", "goal": 20.0,
		"text": "Sur l'Olympe, on ne parie plus. On regarde ailleurs, puis on revient voir. Il est toujours là."},
	{"key": "a_lui", "title": "XVII. Le rocher est à lui", "stat": "own_fall", "goal": 1.0,
		"text": "Personne ne regarde plus. Il pose l'épaule contre la pierre, comme chaque matin. Pour la première fois, c'est pour lui."},
]

# Registre (V15.61) : la rancune de chaque dieu, une ligne, et les gardiens.
const FATE_GRUDGES := {
	"zeus": "Sisyphe l'a dénoncé à Asopos. La foudre rappelle qu'on ne parle pas des dieux.",
	"hera": "Mérope fut complice d'une impiété. La gardienne des serments alourdit chaque pas.",
	"hades": "Sisyphe lui a menti pour remonter. Hadès garde une part de son souffle.",
	"hermes": "Il a dû venir le reprendre de force. Le guide des morts efface les chemins.",
	"thanatos": "Sisyphe l'a enchaîné à ses propres fers. La Mort reprend tout, jusqu'en bas.",
}
const GUARDIAN_LINES := {
	"atlas": "Le frère de peine. Il porte le ciel et ne cède le col qu'à plus têtu que lui.",
	"cerberus": "Le chien d'Hadès, venu reprendre ce qui s'est échappé des Enfers.",
	"athena": "Elle n'a pas de rancune, seulement des questions. Sa lance éprouve la patience.",
	"hades": "Les ombres du Tartare réclament celui qui leur a faussé compagnie.",
}

# Offrandes (V15.61) : ce que chaque dieu laisse entendre en donnant (Chronique).
const OFFERING_LINES := {
	"Zeus": "Zeus jette la foudre où il veut. Cette fois, elle a poussé.",
	"Athéna": "La chouette a compté les coups. Athéna aime ceux qui comptent juste.",
	"Hermès": "Hermès est passé sans s'arrêter. Il a oublié ses sandales, dit-il.",
	"Perséphone": "Perséphone se souvient d'une plainte qu'elle a crue. Elle sème quand même.",
}

static func offering_line(god: String) -> String:
	return str(OFFERING_LINES.get(god, ""))

static func grudge(god: String) -> String:
	return str(FATE_GRUDGES.get(god, ""))

static func guardian_line(key: String) -> String:
	return str(GUARDIAN_LINES.get(key, ""))

# Durée du bandeau d'un Chant et délai après le début de la redescente
# (le bandeau des stèles, 4,5 s, passe d'abord).
const BANNER_SECONDS := 7.0
const DESCENT_DELAY := 6.0

static func is_known(key: String) -> bool:
	return not info(key).is_empty()

static func info(key: String) -> Dictionary:
	for chant in CHANTS:
		if str(chant.key) == key:
			return chant
	return {}

# Clés valides et sans doublon, dans l'ordre des Chants, depuis une valeur de
# sauvegarde quelconque (absente, mauvais type, clés inconnues : ignorées).
static func sanitize(value) -> Array[String]:
	var result: Array[String] = []
	if typeof(value) != TYPE_ARRAY:
		return result
	var wanted := {}
	for key in value:
		wanted[str(key)] = true
	for chant in CHANTS:
		if wanted.has(str(chant.key)):
			result.append(str(chant.key))
	return result

# Chants nouvellement mérités (clés, dans l'ordre), d'après les mesures.
static func newly_earned(done: Array, stats: Dictionary) -> Array[String]:
	var result: Array[String] = []
	for chant in CHANTS:
		var key := str(chant.key)
		if done.has(key):
			continue
		if float(stats.get(str(chant.stat), 0.0)) >= float(chant.goal):
			result.append(key)
	return result

static func banner_text(key: String) -> String:
	var chant := info(key)
	if chant.is_empty():
		return ""
	return "CHANT DE CORINTHE — %s\n%s" % [str(chant.title).to_upper(), chant.text]

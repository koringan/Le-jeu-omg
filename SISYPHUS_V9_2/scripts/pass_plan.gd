extends RefCounted
## Chantier libre (prototype, fil gameplay) : ce que demande chaque col, et ce que les outils
## de la Forge y changent. Données seulement : pass_site.gd, site_boulder.gd et site_crew.gd
## les lisent. Réglé sur la courbe du plan (verif-courbe-gameplay.md) : le temps vient de
## gestes nouveaux (gros rochers, portage plus long) et non d'un nombre de blocs gonflé.

## Cols jouables dans le prototype ; les suivants s'ouvrent seuls.
const PLAYABLE := 6
const BLOCKS := [5, 6, 8, 10, 12, 14]
## Gros rochers à basculer au levier (site_boulder.gd).
const BOULDERS := [0, 0, 1, 1, 2, 2]
const STONES_PER_BLOCK := 2
const STONES_PER_BOULDER := 4
## Blocs durs à partir de ce col : la pioche ne suffit plus en un coup.
const HARD_FROM := 4
## Paliers de la Forge liés aux cols : palier k de l'outil demande d'être arrivé au col indiqué.
## (pioche au col 2, panier au 4, charrette au 6, grue au 9, palier 4 au 15)
const TOOL_COL := {
	"mains": [0, 1, 2, 6, 15],
	"pieds": [0, 1, 2, 6, 15],
	"levier": [0, 1, 3, 9, 15],
	"harnais": [0, 1, 4, 6, 15],
}

static func playable(col: int) -> bool:
	return col >= 1 and col <= PLAYABLE

static func _at(table: Array, col: int) -> int:
	return int(table[clampi(col, 1, table.size()) - 1])

static func blocks(col: int) -> int:
	return _at(BLOCKS, col)

static func boulders(col: int) -> int:
	return _at(BOULDERS, col)

## Toutes les pierres cassées servent : aucune ne reste au sol.
static func stones_needed(col: int) -> int:
	return blocks(col) * STONES_PER_BLOCK + boulders(col) * STONES_PER_BOULDER

## Coups par bloc : mains nues, pioche (cadeau des Fidèles au col 1), puis masse (mains palier 3+).
static func block_hits(col: int, has_pickaxe: bool, mains_tier: int) -> int:
	var hard := col >= HARD_FROM
	if not has_pickaxe:
		return 5 if hard else 3
	if not hard:
		return 1
	return 1 if mains_tier >= 3 else 2

## Le chantier des Fidèles s'éloigne du col à mesure qu'on monte : on porte plus loin.
static func depot_offset(col: int) -> float:
	return 6.5 + 1.5 * float(maxi(0, col - 1))

## Harnais : 1 pierre à la main, 4 au panier (palier 2), 10 à la charrette (palier 3).
static func carry_capacity(harnais_tier: int) -> int:
	if harnais_tier >= 3:
		return 10
	if harnais_tier >= 2:
		return 4
	return 1

## Chargé, on marche moins vite : la charrette ne doit pas effacer le chantier.
static func carry_speed(harnais_tier: int, carried: int) -> float:
	if carried <= 0:
		return 1.0
	if harnais_tier >= 3:
		return 0.6
	if harnais_tier >= 2:
		return 0.85
	return 1.0

static func walk_multiplier(pieds_tier: int) -> float:
	return 1.0 + 0.1 * float(clampi(pieds_tier, 0, 4))

## Secondes de pesée pour basculer un gros rocher (levier tenu) ; palier 3 = grue.
static func pry_seconds(levier_tier: int) -> float:
	match clampi(levier_tier, 0, 4):
		0, 1:
			return 6.0
		2:
			return 4.0
		3:
			return 2.0
	return 1.2

## Col atteint pour le verrou de la Forge.
static func tool_col_required(slot: String, tier: int) -> int:
	if not TOOL_COL.has(slot):
		return 0
	var table: Array = TOOL_COL[slot]
	return int(table[clampi(tier, 0, table.size() - 1)])

## Fidèles au chantier : à partir du 3e col (deux cols ouverts à la main). Ce sont les
## Fidèles de l'arbre (Progression.fideles_count) ; Corinthe en envoie au moins un.
const CREW_FROM := 3
const CREW_MAX := 6
static func crew_size(col: int, fideles: int) -> int:
	if col < CREW_FROM:
		return 0
	return clampi(fideles, 1, CREW_MAX)

## Pendant la montée, les Fidèles dégagent déjà le col suivant : au plus la moitié des blocs.
const PREWORK_SECONDS_PER_BLOCK := 90.0
const PREWORK_MAX_SHARE := 0.5
static func prework_blocks(col: int, crew: int, climb_seconds: float) -> int:
	if crew <= 0:
		return 0
	var done := int(floor(float(crew) * climb_seconds / PREWORK_SECONDS_PER_BLOCK))
	return mini(done, int(floor(float(blocks(col)) * PREWORK_MAX_SHARE)))

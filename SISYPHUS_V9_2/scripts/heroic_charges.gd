extends RefCounted
# V15.7x — Poussée héroïque à la demande.
# La série ×10 ne déclenche plus l'héroïque d'elle-même : elle remplit une charge.
# Le joueur garde 1 à 3 charges et les lâche quand il veut (touche E, ou Maj),
# devant un raidillon, un éboulis ou un gardien.
#
# Une charge vient la première fois que la série atteint son seuil, puis toutes
# les CHARGE_SECONDS passées à tenir la série au seuil (Rage et le Levier
# raccourcissent ce temps comme ils raccourcissaient l'ancienne recharge).

const BASE_MAX := 1
const CHARGE_SECONDS := 35.0
const SAVE_KEY := "heroic_charges"

var charges := 0
var max_charges := BASE_MAX
var progress := 0.0
var armed := true

# Nombre de charges stockables : 1, +1 à Rage rang 3, +1 à Rage rang 6.
static func max_for(rage_rank: int) -> int:
	return BASE_MAX + (1 if rage_rank >= 3 else 0) + (1 if rage_rank >= 6 else 0)

# Appelé chaque image de montée. streak_ok : la série est au seuil de l'héroïque.
# charge_seconds : CHARGE_SECONDS × multiplicateurs de recharge.
# Renvoie vrai quand une charge vient d'être gagnée.
func update(delta: float, streak_ok: bool, charge_seconds: float) -> bool:
	if not streak_ok:
		armed = true
		progress = 0.0
		return false
	if charges >= max_charges:
		progress = 0.0
		armed = false
		return false
	if armed:
		armed = false
		progress = 0.0
		charges += 1
		return true
	progress += delta
	if progress >= maxf(1.0, charge_seconds):
		progress = 0.0
		charges += 1
		return true
	return false

# Le joueur lâche une charge. Renvoie vrai si une charge a été dépensée.
func release() -> bool:
	if charges <= 0:
		return false
	charges -= 1
	return true

func set_max(value: int) -> void:
	max_charges = maxi(1, value)
	charges = mini(charges, max_charges)

# Part de la prochaine charge (0 → 1), pour un repère discret au HUD.
func progress_ratio(charge_seconds: float) -> float:
	if charges >= max_charges:
		return 1.0
	return clampf(progress / maxf(1.0, charge_seconds), 0.0, 1.0)

func hud_text() -> String:
	if charges <= 0:
		return ""
	return "POUSSÉE HÉROÏQUE ×%d — E pour la lâcher" % charges

func to_save() -> int:
	return charges

# Clé optionnelle : une ancienne sauvegarde commence sans charge.
func load_from(value) -> void:
	charges = clampi(int(value), 0, max_charges) if (value is int or value is float) else 0
	progress = 0.0
	armed = true

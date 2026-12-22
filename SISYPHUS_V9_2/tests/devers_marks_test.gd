extends SceneTree

# Test headless (V15.90) : le Dévers se lit sur le chemin. scripts/devers_marks.gd
# peint des rigoles en biais vers le côté bas (shaders/path_ground.gdshader) à partir
# d'une texture d'une ligne. On vérifie que la texture suit slope_devers.gd (rien
# sur les replats ni avant le premier sommet, côté de la dérive), qu'elle n'est
# refaite qu'au besoin, qu'en jeu elle arrive au matériau du chemin, et que
# Sisyphe penche du côté où le rocher dérive.
# Lancement : godot --headless --fixed-fps 60 --path SISYPHUS_V9_2 -s res://tests/devers_marks_test.gd

const DeversMarks = preload("res://scripts/devers_marks.gd")
const SlopeDevers = preload("res://scripts/slope_devers.gd")
const SlopeProfile = preload("res://scripts/slope_profile.gd")
const SAVE_PATH := "user://sisyphus_save.json"
const SAVE_FILES := [SAVE_PATH, SAVE_PATH + ".bak", SAVE_PATH + ".tmp"]

var failures: Array[String] = []
var game
var f := 0
var stashed := {}

func _process(_delta: float) -> bool:
	f += 1
	if f == 1:
		_check_marks()
		_check_window()
		var code := FileAccess.get_file_as_string("res://shaders/path_ground.gdshader")
		_expect(code.contains("uniform sampler2D devers_tex") and code.contains("rill"), "le shader du chemin lit la texture du Dévers")
		_stash_player_saves()
		game = load("res://scenes/main.tscn").instantiate()
		root.add_child(game)
		game.tutorial_panel.visible = false
	if f == 10:
		game.summit_count = 4
		game.cadence_autoplay = true
		# Raidillon de 305 à 345 m : dévers franc, loin du premier sommet.
		_place(330.0)
	if f >= 10 and f < 94:
		game.stamina = 100000.0
		game.active_push = true
		if game.event_panel.visible:
			game.event_panel.visible = false
	if f == 40:
		var material: ShaderMaterial = game.zone.terrain_material
		var marks = game.hazards.devers_marks
		_expect(marks.texture() != null, "la texture du Dévers est construite pendant la montée")
		_expect(material.get_shader_parameter("devers_tex") == marks.texture(), "le chemin reçoit la texture du Dévers")
		_expect(is_equal_approx(float(material.get_shader_parameter("devers_origin_m")), marks.origin_m), "origine transmise au shader")
	if f == 90:
		# Dérive réelle du moment (côté retenu par les bascules du Dévers).
		var drift: float = game.hazards.devers_drift
		var lean: float = game.sisyphus.side_lean()
		_expect(absf(drift) > 0.1, "le rocher est sur un tronçon en dévers (%.2f m/s)" % drift)
		_expect(signf(lean) == signf(drift) and absf(lean) > 0.04, "Sisyphe penche du côté de la dérive (%.3f rad, dérive %.2f)" % [lean, drift])
	if f == 94:
		_restore_player_saves()
		if failures.is_empty():
			print("DEVERS_MARKS_TEST_OK")
			quit(0)
		else:
			for failure in failures:
				printerr("DEVERS_MARKS_TEST_FAIL: " + failure)
			quit(1)
	return false

func _check_marks() -> void:
	var seen := {"replat": 0, "pente": 0, "raidillon": 0}
	for i in 400:
		var m := float(i) * 2.5 + 1.0
		var kind := SlopeProfile.kind_at(m)
		var mark: Vector2 = DeversMarks.mark_at(m, 4)
		var drift := SlopeDevers.drift_at(m)
		_expect(DeversMarks.mark_at(m, 0).x == 0.0, "aucune marque avant le premier sommet (%.0f m)" % m)
		if kind == "replat":
			_expect(mark.x == 0.0, "aucune marque sur un replat (%.0f m)" % m)
		elif absf(drift) > 0.01:
			seen[kind] += 1
			_expect(mark.x > 0.0 and mark.y == signf(drift), "marque du côté de la dérive (%.0f m)" % m)
	_expect(seen.pente > 0 and seen.raidillon > 0, "des pentes et des raidillons sont marqués")
	_expect(DeversMarks.mark_at(170.0, 4).x > DeversMarks.mark_at(120.0, 4).x, "un raidillon est plus marqué qu'une pente")

func _check_window() -> void:
	var marks = DeversMarks.new()
	_expect(marks.update(null, 350.0, 4), "première construction")
	_expect(marks.origin_m <= 350.0 - 100.0 and marks.origin_m >= 0.0, "fenêtre ouverte derrière le rocher (%.0f m)" % marks.origin_m)
	_expect(not marks.update(null, 380.0, 4), "pas refaite pour quelques mètres")
	_expect(marks.update(null, 380.0, 2), "refaite quand le rampage change")
	_expect(marks.update(null, 350.0 + 1100.0, 2), "refaite près de sa fin")
	var img: Image = marks._image
	for k in [10, 60, 120, 200]:
		var centre: float = marks.origin_m + (float(k) + 0.5) * DeversMarks.SLICE_M
		var expected: Vector2 = DeversMarks.mark_at(centre, 2)
		_expect(absf(img.get_pixel(k, 0).r - expected.x) < 0.01, "texel %d = force du dévers" % k)

func _place(distance: float) -> void:
	game.distance_m = distance
	var z: float = game.BOULDER_START_Z - distance * game.WORLD_Z_PER_METER
	var surface: float = 0.6 + (1.0 - z) * game.CLIMB_SLOPE
	game.boulder.global_position = Vector3(0.15, surface + 0.95, z)
	game.boulder.linear_velocity = Vector3.ZERO
	game.last_boulder_z = z
	game.boulder_peak_z = z
	game.cycle_peak_z = z

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)

func _stash_player_saves() -> void:
	for path in SAVE_FILES:
		if FileAccess.file_exists(path):
			stashed[path] = FileAccess.get_file_as_bytes(path)
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

func _restore_player_saves() -> void:
	for path in SAVE_FILES:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	for path in stashed.keys():
		var file := FileAccess.open(path, FileAccess.WRITE)
		if file:
			file.store_buffer(stashed[path])

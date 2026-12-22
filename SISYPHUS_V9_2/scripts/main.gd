extends Node3D

# V15.36 — Signaux pour le son (un script audio séparé les écoute ; aucune logique audio ici).
signal cadence_beat(grade: String, streak: int)
signal cadence_window_opened(seconds_until_center: float)
signal hazard_hit
signal offering_taken(god: String)
signal summit_reached(summit_index: int, height_m: float)
signal fall_bounce(index: int, time: float)
signal furrow_depth(depth: float)
# V15.40 — Cri de Révolte : un temps de la chute, réussi ou manqué (index depuis 0).
signal revolt_cry(index: int, success: bool)
signal fate_broken(god: String, rank: int)

# V10.56: add four persistent per-ascent mountain trials with cumulative activity goals.\n\n# V10.55: add biome-specific gameplay modifiers and readable environmental effects.\n\n# V10.48: make the climb animation react smoothly to effort, speed and fatigue.

# V10.44: add a lightweight wind-reactive trailing sash cloth to Sisyphus.

# V10.41: add repeatable divine trials and polish permanent ascension progression.

# V10.35: clarify the four-branch progression interface.

# V10.34: extend the ascent with two late-game mythic events and a final oath.

# V10.33: heroic burst animation and stronger particle feedback.

# V10.32: timed Heroic Burst ability, cooldown and tactical stamina cost.

# V10.31: specialization mastery paths.

# V10.30: cross-branch synergies and per-ascent specialization choices.

# V10.29: reduce per-frame UI and particle work; enable bounded directional shadows.

# V10.27: keyboard shortcuts for the skill tree and overlay dismissal.

# V10.26: dedicated three-branch skill tree screen.

# V10.25: branching upgrades with enforced prerequisites.

# V10.24: persistent journal of narrative choices and prestige cycles.

const SAVE_PATH := "user://sisyphus_save.json"
# V15.35 : le savoir est fondu dans la Foi. Tout savoir reçu (événements, serments,
# anciennes sauvegardes) devient de la Foi à ce taux ; la production de savoir
# s'ajoute à la Foi sans pousser.
const KNOWLEDGE_TO_FAITH := 5.0
const MountainZone = preload("res://scripts/mountain_zone.gd")
const SisyphusModel = preload("res://scripts/sisyphus_model.gd")
const TerrainSurface = preload("res://scripts/terrain_surface.gd")
const EventManager = preload("res://scripts/event_manager.gd")
const PushFeedback = preload("res://scripts/push_feedback.gd")
const SlopeProfile = preload("res://scripts/slope_profile.gd")
const AscentCycle = preload("res://scripts/ascent_cycle.gd")
const PushCadence = preload("res://scripts/push_cadence.gd")
const Guardians = preload("res://scripts/guardians.gd")
const Progression = preload("res://scripts/progression.gd")
const Forge = preload("res://scripts/forge.gd")
const Fates = preload("res://scripts/fates.gd")
const Constructions = preload("res://scripts/constructions.gd")
const HudReveal = preload("res://scripts/hud_reveal.gd")
const AscentRites = preload("res://scripts/ascent_rites.gd")
const PathHazards = preload("res://scripts/path_hazards.gd")
const Furrow = preload("res://scripts/furrow.gd")
const SaveMigration = preload("res://scripts/save_migration.gd")
const RevoltCry = preload("res://scripts/revolt_cry.gd")
const VowSteles = preload("res://scripts/vow_steles.gd")
const HeroicCharges = preload("res://scripts/heroic_charges.gd")
const AbsencePanel = preload("res://scripts/absence_panel.gd")
const HelladeUI = preload("res://scripts/hellade_ui.gd")
const BoulderMesh = preload("res://scripts/boulder_mesh.gd")
const DivineLight = preload("res://scripts/divine_light.gd")
var divine_light

var zone
var events
var distance_m := 0.0
var effort := 0.0
var knowledge := 0.0
var divine_favor := 0
var stone_fragments := 0
var next_fragment_distance := 100.0
var stamina := 100.0
# V15.26 : épuisement réel. Avant, l'endurance remontait d'un poil dès qu'elle
# touchait 0 et la poussée repartait à pleine force : on poussait sans fin à 0 %.
var exhausted := false
const EXHAUSTION_RECOVERY_RATIO := 0.35
var push_momentum := 0.0
var active_push := false
var push_power := 2.4
var passive_power := 0.18
var passive_knowledge := 0.04
var stamina_recovery := 7.0
var upgrade_levels: Dictionary = Progression.empty_levels()
var quick_button_refs: Dictionary = {}
var tools: Dictionary = Forge.empty_tools()
var tool_variants: Dictionary = Forge.empty_variants()
var amulet := ""
var forge_button_refs: Dictionary = {}
var amulet_button_refs: Dictionary = {}
var fate_ranks: Dictionary = Fates.empty_ranks()
var revolt := 0
var revolt_spent := 0
var gods_bored := false
# V15.59 — La dernière chute est la sienne : une fois les dieux partis, le rocher
# attend au sommet que Sisyphe le pousse lui-même (own_fall = la scène a été jouée).
var own_fall := false
var player_fall := false
var summit_wait_reminded := false
const SUMMIT_WAIT_REMINDER := 20.0
var sound_node: Node
var lightning_timer := 0.0
var fate_button_refs: Dictionary = {}
var fates_status_label: Label
var construction_state: Dictionary = Constructions.empty_state()
var construction_nodes: Array[Node3D] = []
var construction_button_refs: Dictionary = {}
var construction_status_label: Label
var followers: Array[Node3D] = []
var last_auto_cale_kind := ""
var tree_branch_panels: Array[PanelContainer] = []
var last_zone := -1
var sisyphus: Node3D
var sisyphus_body: MeshInstance3D
var sisyphus_left_arm: MeshInstance3D
var sisyphus_right_arm: MeshInstance3D
var sisyphus_left_leg: MeshInstance3D
var sisyphus_right_leg: MeshInstance3D
var sisyphus_sash: MeshInstance3D
var sisyphus_sash_tail: MeshInstance3D
var boulder: RigidBody3D
var dust_particles: CPUParticles3D
var atmosphere_particles: CPUParticles3D
var last_boulder_z := -1.15
# Point le plus haut atteint : seule la progression au-delà compte, une glissade
# ne peut donc pas être « regagnée » deux fois.
var boulder_peak_z := -1.15
var boulder_slip_armed := true
var push_feedback
var physical_speed := 0.0
# V15.5 : pente variable, recul réel et calage du rocher.
var bracing := false
# V15.27 — poussée en cadence (coups d'épaule) ; cadence_autoplay sert aux tests et au joueur simulé.
var cadence = PushCadence.new()
var cadence_autoplay := false
var cadence_window_announced := true
# V15.63 — contrôle direct : Z (touche physique W) tenu pousse, S retient.
# Les pas d'épaule partent seuls au rythme du pas tant que Z est tenu.
const DIRECT_DRAIN_SHARE := 0.5
var push_key_held := false
var brace_key_held := false
var window_had_focus := false
var ready_ticks_ms := 0
var fall_bounce_index := -1
var cadence_gauge: Control
var cadence_window_rect: ColorRect
var cadence_needle: ColorRect
var cadence_label: Label
var cadence_gauge_width := 320.0
var rollback_speed := 0.0
var current_slope_kind := "replat"
const BOULDER_START_Z := -1.15
const BRACE_RECOVERY_FACTOR := 0.6
# V15.9 : cycle d'ascension — sommet, chute, redescente, mémoire du chemin.
var ascent_phase := "climb"
var summit_count := 0
var cycle_peak_z := -1.15
var phase_timer := 0.0
var fall_from_z := -1.15
var summit_z := -1.15
var fall_to_z := -1.15
var fall_length_m := 0.0
var fall_roll_time := 3.0
var fall_impacted := false
var descent_from_z := -1.15
var descent_to_z := -1.15
var descent_z := -1.15
var descent_x := -1.25
var descent_shards: Array[Node3D] = []
var descent_collected := 0
var descent_total := 0
var descent_fragments_gained := 0
var memory_active := false
# V15.13 : rencontre en cours avec un gardien (null sinon).
var encounter = null
var push_animation_blend := 0.0
var climb_cycle := 0.0
var ui_label: Label
var stamina_bar: ProgressBar
var momentum_bar: ProgressBar
var momentum_label: Label
var fragment_bar: ProgressBar
var push_status_label: Label
var biome_label: Label
var biome_effect_label: Label
var biome_bar: ProgressBar
var guardian_status_label: Label
var guardian_progress_bar: ProgressBar
var guardian_banner_label: Label
var conversion_status_label: Label
var conversion_effort_button: Button
var conversion_knowledge_button: Button
var conversion_fragments_button: Button
var upgrade_purchase_mode := "one"
var purchase_mode_buttons: Dictionary = {}
var guardian_banner_timer := 0.0
# V15.74 — consigne des gardiens, grosse et au centre, tant que l'épreuve dure.
var guardian_prompt_label: Label
# V15.74 — la poussée héroïque se garde (1 à 3 charges) et se lâche avec E.
var heroic = HeroicCharges.new()
var guardian_impact_timer := 0.0
var guardian_trials_claimed: Array[String] = []
var pantheon_devotion: Dictionary = {"zeus":0, "athena":0, "hephaestus":0}
var lifetime_knowledge_generated := 0.0
var apotheosis_claimed := false
var apotheosis_status_label: Label
var guardian_trial_baselines: Dictionary = {}
var prestige_button: Button
var pause_button: Button
var event_panel: PanelContainer
var upgrade_panel: VBoxContainer
var upgrade_button_refs: Dictionary = {}
# V15.64 : la colonne PROGRESSION est repliée par défaut (Tab ou l'onglet pour l'ouvrir) ; l'aide des touches s'efface.
var progression_collapsed := true
var progression_tab: Button
var controls_hint_panel: Control
var controls_hint_timer := 0.0
var divine_button_refs: Dictionary = {}
var divine_blessings := {"zeus": 0, "athena": 0, "hephaestus": 0}
var divine_pact := ""
var divine_pact_buttons: Dictionary = {}
var divine_pact_status: Label
var ascension_count := 0
var divine_relics := {"laurel": 0, "hourglass": 0, "tablet": 0}
var ascension_legacy := {"champion": 0, "engineer": 0, "chronicler": 0, "oracle": 0}
var ascension_records: Array[Dictionary] = []
var ascension_history_label: Label
var specialization_trial_label: Label
var legacy_status_label: Label
var pantheon_devotion_label: Label
var relic_button_refs: Dictionary = {}
var divine_trials_claimed: Array[String] = []
var mountain_trials_claimed: Array[String] = []
var lifetime_active_push_seconds := 0.0
var lifetime_stamina_recovered := 0.0
var lifetime_high_momentum_seconds := 0.0
var divine_trial_status: Label
var divine_favor_spent := 0
var specialization := ""
var specialization_mastery := false
var automation_doctrine := ""
var automation_doctrine_buttons: Dictionary = {}
var specialization_mastery_button: Button
var heroic_burst_button: Button
var heroic_burst_timer := 0.0
var heroic_burst_cooldown := 0.0
var specialization_button_refs: Dictionary = {}
var synergy_status: Label
var skill_tree_panel: PanelContainer
var skill_tree_status: Label
var event_title: Label
var event_text: Label
var event_buttons: HBoxContainer
var save_timer := 0.0
var ui_refresh_timer := 0.0
var particle_refresh_timer := 0.0
var offline_summary := ""
var milestone_claimed: Array[int] = []
var milestone_label: Label
var milestone_bar: ProgressBar
var milestone_notice := ""
var assistants: Array[Node3D] = []
var assistant_arms: Array[MeshInstance3D] = []
var scribe_arm: MeshInstance3D
var winches: Array[Node3D] = []
var winch_drums: Array[MeshInstance3D] = []
var winch_cables: Array[MeshInstance3D] = []
var scribe_station: Node3D
var stonework_station: Node3D
var stonework_hammer: MeshInstance3D
var stonework_forge_glow: MeshInstance3D
var follow_camera: Camera3D
var world_environment: Environment
# V15.28 : ciel peint « Une journée d'Hellade » piloté par l'heure (time_of_day.gd).
var hellade_sky_material: ShaderMaterial
var time_of_day_from_distance := -1.0
const TimeOfDay = preload("res://scripts/time_of_day.gd")
var sun_light: DirectionalLight3D
var fill_light: DirectionalLight3D
var sfx_player: AudioStreamPlayer
var purchase_sfx: AudioStreamWAV
var event_sfx: AudioStreamWAV
var prestige_sfx: AudioStreamWAV
var camera_zoom := 1.0
# Lot 1 visuel : caméra basse, juste derrière Sisyphe, comme l'image de référence.
# V15.29 : cadrage de l'image de référence : de trois quarts arrière droit,
# plus près, la vallée s'ouvre à gauche du chemin.
# V15.31 : caméra plus haute qui plonge sur le chemin (cadrage de l'image de référence).
const CAMERA_DEFAULT_YAW := 0.25
const CAMERA_DEFAULT_PITCH := 0.4
const CAMERA_DISTANCE := 10.6
const LEGACY_FOLLOWER_PROPS := false
var camera_orbit_yaw := CAMERA_DEFAULT_YAW
var camera_orbit_pitch := CAMERA_DEFAULT_PITCH
var camera_orbit_dragging := false
var camera_orbit_sensitivity := 0.006
var camera_clear_ratio := 1.0
# V15.26 : position lissée de la caméra, sans les secousses de poussée.
# Avant, la secousse était ajoutée à la position lissée et s'accumulait :
# la caméra glissait jusqu'à 5 m du rocher pendant la poussée.
var camera_base_position := Vector3.ZERO
var camera_base_ready := false
## V15.80 : coupe franche au début de la redescente (le rocher est en bas, Sisyphe
## repart du sommet) : la caméra ne traverse plus la montagne en une seconde.
var camera_cut_pending := false
var last_dust_amount := -1
var last_dust_color := Color(-1.0, -1.0, -1.0)
var last_dust_emitting := false
var game_paused := false
var pause_panel: PanelContainer
var pause_status_label: Label
var settings_panel: PanelContainer
var settings_status_label: Label
var settings_quality_option: OptionButton
var settings_fps_option: OptionButton
var fps_cap := 120
var performance_label: Label
var performance_overlay_enabled := false
var performance_refresh_timer := 0.0
var performance_frame_time_total := 0.0
var performance_frame_count := 0
var quality_preset := 1
var settings_shadows_button: Button
var settings_fullscreen_button: Button
var settings_audio_button: Button
var tutorial_panel: PanelContainer
var tutorial_seen := false
var shadows_enabled := true
var fullscreen_enabled := false
var audio_volume_step := 2
var chronicle_button: Button
var chronicle_panel: PanelContainer
var chronicle_text: Label
var chronicle_entries: Array[String] = []
var hud_reveal: Node
var rites: Node
var hazards: Node
var cry: Node
var steles: Node
var absence: Node
# Bilan du hors-ligne (V15.61), rempli par _load_game, montré à la première image.
var absence_report: Dictionary = {}
# Bandeau unique après la conversion de l'arbre (V15.43), montré à la première image.
var tree_migration_note := ""
var furrow = Furrow.new(PathHazards.LANE_MAX)
var furrow_refresh_timer := 0.0
var furrow_dirty := true
const CLIMB_SLOPE := 0.1405408
const WORLD_UNITS_PER_METER := 0.08
const WORLD_Z_PER_METER := 0.0792208
const SISYPHUS_GROUND_OFFSET := -0.85
const ASSISTANT_GROUND_OFFSET := -1.225
const WINCH_GROUND_OFFSET := -1.04
const SCRIBE_GROUND_OFFSET := -0.95
const MILESTONES := [
	{"distance":250, "name":"Le premier serment", "effort":60.0, "knowledge":3.0, "fragments":0},
	{"distance":750, "name":"La voie de la patience", "effort":100.0, "knowledge":8.0, "fragments":2},
	{"distance":1250, "name":"Les mains du bâtisseur", "effort":150.0, "knowledge":15.0, "fragments":3},
	{"distance":1750, "name":"L'épreuve du seuil", "effort":200.0, "knowledge":20.0, "fragments":4},
	{"distance":2500, "name":"Au-delà du châtiment", "effort":300.0, "knowledge":30.0, "fragments":5},
	{"distance":4000, "name":"Le chemin sans fin", "effort":500.0, "knowledge":50.0, "fragments":8},
	{"distance":5000, "name":"Le dernier serment", "effort":750.0, "knowledge":80.0, "fragments":12},
	{"distance":6000, "name":"La voie des Titans", "effort":900.0, "knowledge":100.0, "fragments":15},
	{"distance":7500, "name":"Le poids du ciel", "effort":1200.0, "knowledge":140.0, "fragments":20},
	{"distance":10000, "name":"Le firmament fendu", "effort":1800.0, "knowledge":220.0, "fragments":30},
	{"distance":12500, "name":"L’ultime mesure", "effort":2500.0, "knowledge":320.0, "fragments":45},
	{"distance":15000, "name":"Le sommet impossible", "effort":4000.0, "knowledge":500.0, "fragments":65},
	{"distance":17500, "name":"La couronne des Titans", "effort":5200.0, "knowledge":650.0, "fragments":85},
	{"distance":20000, "name":"Le serment des immortels", "effort":7000.0, "knowledge":900.0, "fragments":110},
	{"distance":25000, "name":"La dernière frontière", "effort":10000.0, "knowledge":1300.0, "fragments":150},
	{"distance":30000, "name":"L’éternité de Sisyphe", "effort":15000.0, "knowledge":2000.0, "fragments":220}
]

func _ready() -> void:
	ready_ticks_ms = Time.get_ticks_msec()
	# Espace pousse le rocher : aucun bouton ne doit garder le focus clavier, sinon Espace (ui_accept)
	# le réactive (ex. ouvrir l'arbre après un clic). Vaut aussi pour les boutons créés plus tard.
	get_tree().node_added.connect(_strip_button_focus)
	_build_world()
	_build_audio()
	zone = MountainZone.new()
	add_child(zone)
	zone.build(self)
	_build_sisyphus()
	_build_atmosphere_particles()
	push_feedback = PushFeedback.new()
	push_feedback.name = "PushFeedback"
	add_child(push_feedback)
	push_feedback.setup(self)
	sound_node = preload("res://scripts/sound_design.gd").new()
	add_child(sound_node) # Sound design : ambiance, musique, métronome (lecture seule).
	events = EventManager.new()
	add_child(events)
	events.event_requested.connect(_show_event)
	_build_ui()
	_load_game()
	_sync_guardian_visuals()
	if last_zone > 0 and is_instance_valid(events):
		events.try_trigger(last_zone, self)
	_apply_zone_atmosphere(last_zone)
	_apply_display_settings()
	if not tutorial_seen and is_instance_valid(tutorial_panel):
		tutorial_panel.visible = true
	_rebuild_assistants()
	_rebuild_winches()
	_rebuild_scribe_station()
	_rebuild_stonework_station()
	_apply_tool_visuals()
	_rebuild_constructions()
	_update_ui()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		active_push = false
		_save_game()
	elif what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		window_had_focus = true
	elif what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		bracing = false
		active_push = false
		# V15.63 : au lancement, Windows envoie une perte de focus avant que la fenêtre
		# ne soit vraiment au premier plan : la pause n'arrive qu'après un vrai focus.
		if window_had_focus and Time.get_ticks_msec() - ready_ticks_ms > 2500:
			_set_pause_state(true)

func _physics_process(delta: float) -> void:
	if game_paused:
		return
	if not is_instance_valid(boulder):
		return
	if ascent_phase != "climb":
		_physics_ascent_phase(delta)
		return
	var can_push := _push_is_effective()
	if is_instance_valid(dust_particles):
		if can_push != last_dust_emitting:
			last_dust_emitting = can_push
			dust_particles.emitting = can_push
		# Les paramètres visuels des particules sont rafraîchis à 10 Hz,
		# indépendamment de la simulation physique.
		particle_refresh_timer += delta
		if particle_refresh_timer >= 0.1:
			particle_refresh_timer = 0.0
			var target_amount := 24 + int(push_momentum * 0.16) + (18 if heroic_burst_timer > 0.0 else 0)
			if target_amount != last_dust_amount:
				last_dust_amount = target_amount
				dust_particles.amount = target_amount
			var target_color := Color("b69a7c").lerp(Color("f1c47b"), push_momentum / 100.0)
			if heroic_burst_timer > 0.0:
				target_color = target_color.lerp(Color("fff0b0"), 0.7)
			if target_color != last_dust_color:
				last_dust_color = target_color
				dust_particles.color = target_color
	var burst_multiplier := 1.8 + Forge.heroic_force_bonus(tools, tool_variants) if heroic_burst_timer > 0.0 else 1.0
	var active_force := push_power * _active_force_multiplier() * (1.0 + push_momentum * 0.0035) * burst_multiplier if can_push else 0.0
	active_force *= Progression.stride_force_multiplier(upgrade_levels, push_momentum)
	# Cadence : la force vient des coups d'épaule ; maintenir ne fait qu'appuyer.
	var cadence_factor: float = cadence.force_factor(active_push)
	if heroic_burst_timer > 0.0:
		cadence_factor = maxf(1.0, cadence_factor)
	active_force *= cadence_factor
	if is_instance_valid(rites):
		active_force *= rites.force_multiplier()
	var uphill := Vector3(0.0, CLIMB_SLOPE, -1.0).normalized()
	var gravity_value := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.81))
	var gravity_along_slope := gravity_value * sin(atan(CLIMB_SLOPE))
	var holding_force := gravity_along_slope + 0.27
	var position_m := maxf(0.0, (BOULDER_START_Z - boulder.global_position.z) / WORLD_Z_PER_METER)
	current_slope_kind = SlopeProfile.kind_at(position_m)
	var slope_resistance := SlopeProfile.resistance_at(position_m) * Constructions.resistance_multiplier(construction_state, position_m, Progression.marche_factor(upgrade_levels))
	var driving_force := holding_force + passive_power * _passive_force_multiplier() + active_force * 1.44 - slope_resistance
	# Mémoire du chemin : sous le record, la montée va trois fois plus vite.
	memory_active = position_m < distance_m - 0.5
	if memory_active and driving_force > holding_force:
		driving_force = holding_force + (driving_force - holding_force) * _memory_force_multiplier()
	# Gardiens : le rocher s'arrête devant la porte tant que l'épreuve n'est pas gagnée.
	var gate_info := Guardians.next_gate(guardian_trials_claimed, position_m)
	if not gate_info.is_empty():
		var gate_m := float(gate_info.gate)
		if position_m >= gate_m - 0.5 and encounter == null:
			_start_encounter(str(gate_info.key))
		if position_m >= gate_m - 0.3 and driving_force > holding_force:
			driving_force = holding_force
			if boulder.linear_velocity.z < 0.0:
				boulder.linear_velocity = Vector3.ZERO
	if encounter != null:
		var straining := can_push and (active_push or cadence.pulsing() or heroic_burst_timer > 0.0)
		var outcome: Dictionary = encounter.update(delta, straining, bracing and not straining, push_momentum)
		if float(outcome.setback_m) > 0.0:
			boulder.apply_central_impulse(-uphill * float(outcome.setback_m) * WORLD_Z_PER_METER * 18.1)
			push_momentum *= 0.5
		if str(outcome.signal) != "":
			_show_guardian_signal(str(outcome.signal))
		if str(outcome.result) == "won":
			_defeat_guardian(str(encounter.key))
	# Caler le rocher : il ne recule plus, mais Sisyphe ne récupère qu'en partie.
	var is_braced := bracing and not can_push
	# Appui ferme (arbre de la Révolte) : réduit la force qui fait reculer le rocher.
	if driving_force < holding_force:
		driving_force = holding_force - (holding_force - driving_force) * _rollback_multiplier()
	# Cale posée : le rocher qui recule s'arrête contre elle.
	var cale_m := Constructions.cale_below(construction_state, position_m)
	var on_cale := cale_m >= 0.0 and position_m <= cale_m + Constructions.CALE_MARGIN
	var striding := can_push and Progression.stride_active(upgrade_levels, push_momentum)
	if driving_force < holding_force and (is_braced or on_cale or striding or position_m <= 0.0):
		driving_force = holding_force
		if boulder.linear_velocity.z > 0.0:
			boulder.linear_velocity = Vector3.ZERO
	boulder.apply_central_force(uphill * driving_force)
	if boulder.linear_velocity.length() > AscentCycle.MAX_WORLD_SPEED:
		boulder.linear_velocity = boulder.linear_velocity.normalized() * AscentCycle.MAX_WORLD_SPEED
	if is_instance_valid(hazards):
		hazards.physics_step(delta, not (is_instance_valid(event_panel) and event_panel.visible))
	# Le Sillon (V15.37) : le rocher creuse sa trace tranche par tranche.
	if furrow.pass_over(position_m, boulder.global_position.x, distance_m):
		furrow_dirty = true
		if memory_active:
			furrow_depth.emit(furrow.depth_at(position_m) * Furrow.proximity(boulder.global_position.x - furrow.x_at(position_m)))
	furrow_refresh_timer -= delta
	if furrow_dirty and furrow_refresh_timer <= 0.0:
		_refresh_furrow_texture()
	var boulder_z := boulder.global_position.z
	var delta_world := last_boulder_z - boulder_z
	physical_speed = maxf(0.0, delta_world / WORLD_Z_PER_METER) / maxf(delta, 0.0001)
	rollback_speed = maxf(0.0, -delta_world / WORLD_Z_PER_METER) / maxf(delta, 0.0001)
	# Mètres regagnés sous le record : demi-Foi, sans compter comme distance nouvelle.
	if boulder_z < cycle_peak_z:
		var memory_world := cycle_peak_z - maxf(boulder_z, boulder_peak_z)
		if memory_world > 0.0:
			effort += memory_world / WORLD_Z_PER_METER * _faith_per_meter(push_momentum, can_push) * _memory_faith_rate()
		cycle_peak_z = boulder_z
	var gained_world := boulder_peak_z - boulder_z
	if gained_world > 0.0:
		var gained_distance := gained_world / WORLD_Z_PER_METER
		distance_m += gained_distance
		effort += gained_distance * _faith_per_meter(push_momentum, can_push) * (hazards.edge_faith_multiplier() if is_instance_valid(hazards) else 1.0)
		boulder_peak_z = boulder_z
	last_boulder_z = boulder_z
	if can_push:
		var stamina_drain_multiplier := 0.75 if specialization == "champion" and specialization_mastery else 1.0
		stamina_drain_multiplier *= _biome_stamina_cost_multiplier()
		if encounter != null:
			stamina_drain_multiplier *= encounter.stamina_multiplier()
		if divine_pact == "zeus":
			stamina_drain_multiplier *= 1.20
			if _divine_pact_resonance():
				stamina_drain_multiplier *= 0.90
		var drain_share: float = cadence.drain_factor(active_push)
		# V15.63 : tenir Z use moitié moins que les coups en cadence (test réel : épuisé trop vite au début).
		drain_share *= DIRECT_DRAIN_SHARE
		if is_instance_valid(rites):
			drain_share *= rites.drain_multiplier()
		if heroic_burst_timer > 0.0:
			drain_share = maxf(drain_share, 0.5)
		stamina = maxf(0.0, stamina - 17.0 * stamina_drain_multiplier * drain_share * delta)
		# Épuisement : le rocher reprend un peu de terrain (une fois par épuisement).
		if stamina <= 0.0:
			exhausted = true
			heroic_burst_timer = 0.0
		if stamina <= 0.0 and boulder_slip_armed:
			boulder_slip_armed = false
			boulder.apply_central_impulse(-uphill * 3.0 * _rollback_multiplier())
			var martyr_gain := Progression.martyr_faith(upgrade_levels, distance_m)
			if martyr_gain > 0.0:
				effort += martyr_gain
			if is_instance_valid(push_feedback):
				push_feedback.on_boulder_slip()
	if stamina >= 30.0:
		boulder_slip_armed = true
	# Un gardien invaincu posté au sommet (ou avant) doit d'abord être vaincu.
	var gate_blocks_summit := not gate_info.is_empty() and float(gate_info.gate) <= current_summit_m() + 0.5
	if position_m >= current_summit_m() and encounter == null and not gate_blocks_summit:
		if gods_bored:
			_begin_summit_wait()
		else:
			_begin_fall()

func _push_is_effective() -> bool:
	return ascent_phase == "climb" and (active_push or _in_cadence() or heroic_burst_timer > 0.0) and stamina > 0.0 and not exhausted and (not is_instance_valid(event_panel) or not event_panel.visible)

# Dans le rythme : un coup vient d'être donné, ou le suivant est encore attendu.
func _in_cadence() -> bool:
	return cadence.pulsing() or (cadence.streak > 0 and cadence.since <= cadence.current_window(_cadence_window_bonus()).y)

# Intervalle entre deux pas d'épaule quand la poussée est tenue.
func _step_interval() -> float:
	return cadence.center * (1.0 - 0.5 * _cadence_window_bonus())

# Z/S lus par position physique (AZERTY comme QWERTY), flèches en plus.
# Seuls les changements d'état sont appliqués : Espace, clic et C restent utilisables.
func _poll_direct_controls() -> void:
	var tutorial_open: bool = (is_instance_valid(tutorial_panel) and tutorial_panel.visible) or (is_instance_valid(absence) and absence.is_open())
	var forward: bool = not tutorial_open and (Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP))
	if forward != push_key_held:
		push_key_held = forward
		active_push = forward
		if forward and ascent_phase == "summit_wait":
			_heave()
	var back: bool = not tutorial_open and (Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN))
	if back != brace_key_held:
		brace_key_held = back
		bracing = back

func _cadence_window_bonus() -> float:
	return minf(0.2, Progression.cadence_window_bonus(upgrade_levels))

# Niveaux d'« infrastructure » (épreuves anciennes) : les deux nœuds de machines (V15.43).
func _engineering_levels() -> int:
	return int(upgrade_levels.get("atelier", 0)) + int(upgrade_levels.get("machinerie", 0))

# V15.43 : les six anciens nœuds de force automatique sont fusionnés. Une sauvegarde
# qui en a gardé des rangs est remboursée de tout ce qu'ils ont coûté, et ce remboursement
# rachète aussitôt Atelier des Fidèles (Foi) et Treuil et contrepoids (éclats) ; le reste
# est rendu. Appelée une fois au chargement.
func _migrate_legacy_nodes() -> void:
	var foi_back := 0.0
	var eclats_back := 0
	var any := false
	for key in Progression.LEGACY_NODES.keys():
		var level := int(upgrade_levels.get(key, 0))
		if level <= 0:
			continue
		any = true
		var spent := Progression.legacy_spent(key, level)
		if str(Progression.LEGACY_NODES[key].currency) == "foi":
			foi_back += spent
		else:
			eclats_back += int(spent)
		passive_power -= float(Progression.LEGACY_PASSIVE.get(key, 0.0)) * float(level)
		upgrade_levels[key] = 0
	if not any:
		return
	passive_power = maxf(0.18, passive_power)
	effort += foi_back
	stone_fragments += eclats_back
	var budgets := {"atelier": foi_back, "machinerie": float(eclats_back)}
	for key in ["atelier", "machinerie"]:
		var budget: float = budgets[key]
		while not Progression.is_maxed(upgrade_levels, key):
			var price := Progression.cost(key, int(upgrade_levels[key]))
			if price > budget:
				break
			budget -= price
			_spend_currency(str(Progression.NODES[key].currency), price)
			_apply_node_rank(key)
			upgrade_levels[key] = int(upgrade_levels[key]) + 1
		budgets[key] = budget
	tree_migration_note = "L'ARBRE A CHANGÉ — %s Foi et %d éclats rendus · Atelier des Fidèles rang %d · Treuil et contrepoids rang %d" % [Progression.format_amount(float(budgets.atelier)), int(budgets.machinerie), int(upgrade_levels.atelier), int(upgrade_levels.machinerie)]
	chronicle_entries.append("L'arbre a changé : les machines sont fusionnées en deux nœuds. %s Foi et %d éclats rendus." % [Progression.format_amount(float(budgets.atelier)), int(budgets.machinerie)])

# Corps (arbre) et Forge : plafond de série, coup parfait, poussée tenue (V15.43).
func _tune_cadence() -> void:
	cadence.max_streak = PushCadence.MAX_STREAK + Progression.streak_cap_bonus(upgrade_levels) + Forge.streak_cap_bonus(tools, tool_variants)
	cadence.perfect_multiplier = Progression.perfect_strength_multiplier(upgrade_levels)
	cadence.hold_bonus = Forge.hold_bonus(tools, tool_variants)

# Un pas d'épaule : part seul à chaque temps tant que la poussée est tenue (V15.63).
func _heave() -> void:
	if ascent_phase == "summit_wait":
		if not game_paused:
			_push_own_fall()
		return
	if ascent_phase != "climb" or game_paused or stamina <= 0.0 or exhausted:
		return
	if is_instance_valid(event_panel) and event_panel.visible:
		return
	_tune_cadence()
	var grade: String = cadence.heave(_cadence_window_bonus())
	cadence_beat.emit(grade, cadence.streak)
	cadence_window_announced = false
	if grade == "early":
		push_momentum = maxf(0.0, push_momentum - PushCadence.EARLY_MOMENTUM_LOSS)
	if is_instance_valid(rites):
		rites.on_heave(grade)
	if is_instance_valid(push_feedback) and push_feedback.has_method("on_heave"):
		push_feedback.on_heave(grade, cadence.streak)

func _update_cadence_gauge() -> void:
	if not is_instance_valid(cadence_gauge):
		return
	# V15.63 : plus de barre de cadence pendant la montée ; la plaque ne sert qu'au sommet final.
	cadence_gauge.visible = ascent_phase == "summit_wait" and not game_paused
	if not cadence_gauge.visible:
		return
	if ascent_phase == "summit_wait":
		# Une seule fenêtre dorée : le coup qui reste, celui de Sisyphe.
		cadence_window_rect.position.x = 0.0
		cadence_window_rect.size.x = cadence_gauge_width
		cadence_window_rect.color = Color(0.95, 0.76, 0.36, 0.55 + 0.3 * absf(sin(phase_timer * 2.0)))
		cadence_needle.position.x = cadence_gauge_width * 0.5 - 2.0
		cadence_label.text = "Z / ESPACE — pousse-le toi-même" if not own_fall else "Z / ESPACE — laisse-le rouler"
		cadence_label.add_theme_color_override("font_color", Color("fff0b0"))
		return
	var w: Vector2 = cadence.current_window(_cadence_window_bonus())
	var scale_x := cadence_gauge_width / PushCadence.LATE_LIMIT
	cadence_window_rect.position.x = w.x * scale_x
	cadence_window_rect.size.x = (w.y - w.x) * scale_x
	cadence_needle.position.x = cadence.needle_ratio() * cadence_gauge_width - 2.0
	var in_window: bool = cadence.since >= w.x and cadence.since <= w.y
	cadence_window_rect.color = Color(0.95, 0.76, 0.36, 0.85 if in_window else 0.45)
	var text: String = cadence.grade_text() if cadence.grade_timer > 0.0 else ""
	if text == "":
		text = "CADENCE ×%d — frappe ESPACE quand l'aiguille est dans l'or" % cadence.streak if cadence.streak > 0 else "ESPACE / CLIC en rythme : un coup d'épaule par pas"
	# V15.52 — Souffle de la pente : le changement de tronçon s'annonce sur la jauge.
	var slope_notice: bool = cadence.slope_notice > 0.0
	if slope_notice:
		text = cadence.slope_text()
	cadence_label.text = text
	var color := Color("f3d28b")
	if slope_notice:
		color = Color("f6dfaa")
	elif cadence.last_grade == "early" and cadence.grade_timer > 0.0:
		color = Color("e0705c")
	elif cadence.streak >= 7:
		color = Color("fff0b0")
	cadence_label.add_theme_color_override("font_color", color)

func _start_encounter(guardian_key: String) -> void:
	encounter = Guardians.new()
	encounter.start(guardian_key)
	var spec: Dictionary = Guardians.SPECS[guardian_key]
	chronicle_entries.append("%.0f m — %s barre le chemin." % [distance_m, str(spec.name)])
	if is_instance_valid(guardian_banner_label):
		guardian_banner_label.text = str(spec.intro)
		guardian_banner_label.modulate = Color("f2c6a0")
		guardian_banner_label.visible = true
		guardian_banner_timer = 6.0
		guardian_impact_timer = 0.45
	_play_sfx(event_sfx)

func _show_guardian_signal(text: String) -> void:
	if is_instance_valid(guardian_banner_label):
		guardian_banner_label.text = text
		guardian_banner_label.modulate = Color("ffd38a")
		guardian_banner_label.visible = true
		guardian_banner_timer = 1.6
	if text.find("RECUL") >= 0 or text.find("MORDU") >= 0 or text.find("FRAPPÉ") >= 0 or text.find("REPOUSSÉ") >= 0 or text.find("TIRENT") >= 0:
		guardian_impact_timer = 0.45
		if is_instance_valid(push_feedback):
			push_feedback.on_boulder_slip()
	else:
		_play_sfx(event_sfx)

func _defeat_guardian(guardian_key: String) -> void:
	encounter = null
	if guardian_trials_claimed.has(guardian_key):
		return
	guardian_trials_claimed.append(guardian_key)
	var spec: Dictionary = Guardians.SPECS[guardian_key]
	if is_instance_valid(zone):
		zone.set_guardian_defeated(str(spec.statue))
	# V15.34 : un gardien vaincu brise un peu la fatalité — il rapporte de la Révolte
	# (autant qu'un sommet à sa hauteur), la monnaie des Fatalités.
	var reward := Fates.revolt_for_height(float(spec.gate))
	revolt += reward
	if is_instance_valid(guardian_banner_label):
		guardian_banner_label.text = "%s VAINCU — +%d RÉVOLTE" % [str(spec.name).to_upper(), reward]
		guardian_banner_label.modulate = Color.WHITE
		guardian_banner_label.visible = true
		guardian_banner_timer = 4.0
		guardian_impact_timer = 0.45
	chronicle_entries.append("%.0f m — Gardien vaincu : %s (+%d Révolte). Le chemin est libre." % [distance_m, str(spec.name), reward])
	_play_sfx(prestige_sfx)
	_save_game()

func _offline_cap_m(from_m: float) -> float:
	var cap := current_summit_m() - 0.5
	var gate_info := Guardians.next_gate(guardian_trials_claimed, from_m)
	if not gate_info.is_empty() and from_m <= float(gate_info.gate):
		cap = minf(cap, float(gate_info.gate) - 0.5)
	return cap

# V15.54 (DA) : heure de la montée en cours (16 h au pied, heure bleue au
# sommet). Pendant la chute et la redescente, l'heure reste figée : la nuit puis
# l'aube de divine_light.gd la recouvrent, et la reprise repart de 16 h.
func _climb_time_position() -> float:
	if ascent_phase == "climb":
		return TimeOfDay.position_for_climb(climb_position_m(), current_summit_m())
	return maxf(time_of_day_from_distance, 0.0)

func current_summit_m() -> float:
	return AscentCycle.summit_height(summit_count)

func climb_position_m() -> float:
	if not is_instance_valid(boulder) or ascent_phase != "climb":
		return 0.0
	return maxf(0.0, (BOULDER_START_Z - boulder.global_position.z) / WORLD_Z_PER_METER)

func _surface_y(world_z: float) -> float:
	return 0.6 + (1.0 - world_z) * CLIMB_SLOPE

func _begin_fall() -> void:
	var reached := current_summit_m()
	summit_count += 1
	fall_bounce_index = -1
	summit_reached.emit(summit_count, reached)
	ascent_phase = "fall"
	phase_timer = 0.0
	encounter = null
	fall_from_z = boulder.global_position.z
	summit_z = fall_from_z
	fall_to_z = _fall_floor_z()
	fall_length_m = maxf(0.0, (fall_to_z - fall_from_z) / WORLD_Z_PER_METER)
	fall_roll_time = AscentCycle.fall_roll_duration(fall_length_m)
	fall_impacted = false
	cadence.reset()
	active_push = false
	bracing = false
	push_momentum = 0.0
	physical_speed = 0.0
	boulder.freeze = true
	if is_instance_valid(hazards):
		hazards.on_summit()
	var vow_result: Dictionary = rites.on_summit(reached) if is_instance_valid(rites) else {"revolt": 1.0, "summit_faith": 1.0}
	var summit_faith := reached * _faith_per_meter(0.0, false) * AscentCycle.SUMMIT_FAITH_SHARE * float(vow_result.summit_faith)
	effort += summit_faith
	var revolt_gained := int(floor(float(Fates.revolt_for_height(reached)) * Progression.revolt_multiplier(upgrade_levels) * float(vow_result.revolt)))
	revolt += revolt_gained
	if is_instance_valid(cry):
		cry.window_bonus = Progression.cry_window_bonus(upgrade_levels)
		cry.extra_share = Progression.cry_bonus_share(upgrade_levels)
		cry.begin(revolt_gained, AscentCycle.FALL_TEETER, fall_roll_time, AscentCycle.fall_bounces(fall_length_m))
	var faith_text: String = Progression.format_amount(summit_faith) if summit_faith >= 10000.0 else "%.0f" % summit_faith
	if player_fall:
		# Après l'Ennui des dieux, la Révolte n'est plus qu'un compteur du Registre.
		chronicle_entries.append("%.0f m — Sommet n°%d. Sisyphe pousse lui-même le rocher dans la pente. +%s Foi." % [reached, summit_count, faith_text])
	else:
		chronicle_entries.append("%.0f m — Le rocher retombe. Sisyphe redescend, plus révolté : +%d Révolte." % [reached, revolt_gained])
		chronicle_entries.append("%.0f m — Sommet n°%d atteint. Les dieux poussent le rocher dans le vide. +%s Foi. Tu redescends le chercher." % [reached, summit_count, faith_text])
	if is_instance_valid(guardian_banner_label):
		guardian_banner_label.text = ("SOMMET N°%d — SISYPHE LAISSE ROULER LE ROCHER" if player_fall else "SOMMET N°%d — LES DIEUX FONT CHOIR LE ROCHER") % summit_count
		guardian_banner_timer = AscentCycle.FALL_TEETER + fall_roll_time
		guardian_banner_label.modulate = Color("f6dfaa")
		guardian_banner_label.visible = true
		guardian_impact_timer = 0.45
	if is_instance_valid(push_feedback):
		push_feedback.on_boulder_slip()
	_play_sfx(prestige_sfx)
	_save_game()

# Les dieux partis (V15.59) : au sommet, le rocher vacille et reste. Personne ne le pousse.
func _begin_summit_wait() -> void:
	ascent_phase = "summit_wait"
	phase_timer = 0.0
	summit_wait_reminded = false
	encounter = null
	cadence.reset()
	active_push = false
	bracing = false
	push_momentum = 0.0
	physical_speed = 0.0
	boulder.linear_velocity = Vector3.ZERO
	boulder.angular_velocity = Vector3.ZERO
	boulder.freeze = true
	if is_instance_valid(hazards):
		hazards.on_summit()
	if is_instance_valid(guardian_banner_label):
		guardian_banner_label.text = "AU SOMMET, LE ROCHER ATTEND — PERSONNE NE LE POUSSERA PLUS" if not own_fall else "SOMMET N°%d — LE ROCHER ATTEND" % (summit_count + 1)
		guardian_banner_label.modulate = Color("fff0b0")
		guardian_banner_label.visible = true
		guardian_banner_timer = 6.0

# Le coup qui reste : Sisyphe pousse lui-même le rocher dans la pente.
func _push_own_fall() -> void:
	var first := not own_fall
	player_fall = true
	_begin_fall()
	cadence_beat.emit("perfect", 0)
	if first:
		own_fall = true
		chronicle_entries.append("%.0f m — Personne ne regardait. Sisyphe a posé l'épaule contre la pierre et l'a poussée lui-même. Le rocher est à lui." % distance_m)
		if is_instance_valid(guardian_banner_label):
			guardian_banner_label.text = "LE ROCHER EST À LUI"
		if is_instance_valid(sound_node) and sound_node.has_method("play_chorus"):
			sound_node.play_chorus()
		_save_game()

# Où le rocher s'arrête après la chute : le pied, ou plus haut avec Thanatos brisé.
func _fall_floor_z() -> float:
	return BOULDER_START_Z - minf(Fates.fall_floor(fate_ranks, distance_m), distance_m) * WORLD_Z_PER_METER

# Mémoire du chemin sous le record (V15.37) : jusqu'à ×3 dans le sillon, ×1 hors du sillon ;
# Vœu de hâte en plus. Seule fonction à lire pour la mémoire (le hors-ligne compte « dans le sillon »).
func _memory_force_multiplier() -> float:
	var vow: float = rites.memory_multiplier() if is_instance_valid(rites) else 1.0
	if not is_instance_valid(boulder):
		return AscentCycle.MEMORY_FORCE_MULTIPLIER * vow
	furrow.reach = Progression.furrow_reach_bonus(upgrade_levels)
	return furrow.memory_multiplier(climb_position_m(), boulder.global_position.x) * vow

func _refresh_furrow_texture() -> void:
	furrow_dirty = false
	furrow_refresh_timer = 0.25
	if not is_instance_valid(zone) or not zone.has_method("set_rut_map"):
		return
	var window: Dictionary = furrow.texture_for(climb_position_m())
	zone.set_rut_map(window.texture, float(window.origin_m), PathHazards.LANE_MAX, BOULDER_START_Z)

# Après une chute : Hermès efface une part du sillon ; la Rampe des Titans en garde le fond.
func _erode_furrow() -> void:
	var floor_depth := minf(0.9, Furrow.FLOOR_DEPTH + 0.08 * float(upgrade_levels.get("rampe", 0)))
	furrow.erode(Fates.severity(fate_ranks, "hermes"), floor_depth)
	furrow.reset_pass()
	furrow_dirty = true

# Foi des mètres regagnés : moitié de base, plus Mémoire du rocher et Obole (V15.34 :
# ces bonus « Foi gardée à l'Offrande » ne servaient plus depuis le retrait du prestige).
func _memory_faith_rate() -> float:
	return AscentCycle.MEMORY_FAITH_RATE + Progression.faith_kept_on_prestige(upgrade_levels) + Forge.faith_kept_bonus(amulet)

# Position actuelle du rocher sur la montagne, à toutes les phases du cycle.
func rock_position_m() -> float:
	if not is_instance_valid(boulder):
		return 0.0
	if ascent_phase == "descent":
		return maxf(0.0, (BOULDER_START_Z - fall_to_z) / WORLD_Z_PER_METER)
	return maxf(0.0, (BOULDER_START_Z - boulder.global_position.z) / WORLD_Z_PER_METER)

# Rebonds de la chute : autant que de temps du Cri (espacés en distance, au plus 8).
func _fall_beats() -> int:
	if is_instance_valid(cry) and cry.beats() > 0:
		return cry.beats()
	return RevoltCry.beat_count(fall_roll_time, AscentCycle.fall_bounces(fall_length_m))

func _fall_impact() -> void:
	fall_impacted = true
	guardian_impact_timer = 0.9
	if is_instance_valid(push_feedback) and push_feedback.has_method("on_fall_impact"):
		push_feedback.on_fall_impact()
	if is_instance_valid(guardian_banner_label):
		guardian_banner_label.text = "AU PIED DE LA MONTAGNE — TOUT EST À REFAIRE" if fall_to_z >= BOULDER_START_Z - 0.01 else "LE ROCHER S'ÉCRASE À %.0f m — TOUT EST À REFAIRE" % rock_position_m()
		guardian_banner_label.modulate = Color("f2c6a0")
		guardian_banner_label.visible = true
		guardian_banner_timer = AscentCycle.FALL_IMPACT_HOLD + 0.6
	if is_instance_valid(dust_particles):
		dust_particles.emitting = true
		last_dust_emitting = true

func _begin_descent() -> void:
	ascent_phase = "descent"
	phase_timer = 0.0
	camera_cut_pending = true
	descent_from_z = summit_z + 2.2
	var full_world := maxf(0.0, (BOULDER_START_Z + 2.2) - descent_from_z)
	descent_to_z = descent_from_z + AscentCycle.descent_world_distance(full_world)
	descent_z = descent_from_z
	descent_x = -1.25
	descent_collected = 0
	descent_fragments_gained = 0
	_clear_descent_shards()
	var count := AscentCycle.shard_count(descent_to_z - descent_from_z)
	descent_total = count
	var rng := RandomNumberGenerator.new()
	rng.seed = 9137 + summit_count * 131
	var shard_mesh := PrismMesh.new()
	shard_mesh.size = Vector3(0.32, 0.46, 0.32)
	var shard_material := StandardMaterial3D.new()
	shard_material.albedo_color = Color("c99a3e")
	shard_material.emission_enabled = true
	shard_material.emission = Color("f1b95a")
	shard_material.emission_energy_multiplier = 0.7
	# Cri de Révolte (V15.40) : chaque cri réussi laisse un éclat de Révolte là où le
	# rocher a frappé, projeté sur le segment redescendu (x et ordre gardés) ; il
	# remplace l'éclat ordinaire le plus proche, qui subsiste là où le cri a manqué.
	if is_instance_valid(cry):
		cry.finish()
	var slots: Array[Dictionary] = []
	for i in range(count):
		slots.append({"t": (float(i) + 0.6) / float(count), "x": rng.randf_range(AscentCycle.DESCENT_LANE_MIN + 0.3, AscentCycle.DESCENT_LANE_MAX - 0.3), "cry": false})
	var cry_impacts: Array = cry.impacts if is_instance_valid(cry) else []
	for impact in cry_impacts:
		var t_cry := clampf(float(impact.frac), 0.03, 0.97)
		var best := -1
		for j in range(slots.size()):
			if bool(slots[j].cry):
				continue
			if best < 0 or absf(float(slots[j].t) - t_cry) < absf(float(slots[best].t) - t_cry):
				best = j
		var slot := {"t": t_cry, "x": clampf(float(impact.x), AscentCycle.DESCENT_LANE_MIN + 0.3, AscentCycle.DESCENT_LANE_MAX - 0.3), "cry": true}
		if best >= 0:
			slots[best] = slot
		else:
			slots.append(slot)
	slots.sort_custom(func(a, b): return float(a.t) < float(b.t))
	descent_total = slots.size()
	var cry_material := shard_material.duplicate() as StandardMaterial3D
	cry_material.albedo_color = Color("e8b64a")
	cry_material.emission = Color("ffd36e")
	cry_material.emission_energy_multiplier = 1.6
	for slot in slots:
		var shard := MeshInstance3D.new()
		shard.mesh = shard_mesh
		shard.material_override = cry_material if bool(slot.cry) else shard_material
		var z := lerpf(descent_from_z, descent_to_z, float(slot.t))
		add_child(shard)
		shard.global_position = Vector3(float(slot.x), _surface_y(z) + 0.55, z)
		if bool(slot.cry):
			shard.scale = Vector3.ONE * 1.35
			shard.set_meta("cry", true)
		descent_shards.append(shard)
	# Stèles des vœux (V15.46) : les vœux se dressent au bord du chemin redescendu.
	if is_instance_valid(steles) and summit_count >= 1:
		var keys: Array = AscentRites.Vows.offer(summit_count, Progression.vow_choices(upgrade_levels))
		if steles.begin(keys, descent_from_z, descent_to_z, AscentCycle.DESCENT_LANE_MIN, AscentCycle.DESCENT_LANE_MAX):
			# Départ au centre : ne rien toucher veut dire « aucun vœu ».
			descent_x = 0.15
			_show_banner(steles.announce_text(), 4.5)

func _clear_descent_shards() -> void:
	for shard in descent_shards:
		if is_instance_valid(shard):
			shard.queue_free()
	descent_shards.clear()

func _end_descent() -> void:
	player_fall = false
	_clear_descent_shards()
	ascent_phase = "climb"
	phase_timer = 0.0
	# Thanatos — La Chute : chaque rang brisé arrête le rocher plus haut.
	var start_z := _fall_floor_z()
	boulder.global_position = Vector3(0.15, _surface_y(start_z) + 0.95, start_z)
	boulder.linear_velocity = Vector3.ZERO
	boulder.angular_velocity = Vector3.ZERO
	boulder.freeze = game_paused
	last_boulder_z = start_z
	cycle_peak_z = start_z
	stamina = _max_stamina()
	if is_instance_valid(zone) and zone.has_method("reset_landmarks"):
		zone.reset_landmarks(start_z)
	if is_instance_valid(follow_camera):
		follow_camera.global_position = boulder.global_position + Vector3(0.0, 4.0, 10.0)
		camera_base_position = follow_camera.global_position
	chronicle_entries.append("Redescente : %d éclat(s) ramassé(s) sur %d (+%d éclats). La mémoire du chemin te portera jusqu'à %.0f m." % [descent_collected, descent_total, descent_fragments_gained, distance_m])
	if is_instance_valid(hazards):
		hazards.on_climb_start()
	_erode_furrow()
	var stele_used := false
	var stele_vow := ""
	if is_instance_valid(steles) and steles.active:
		stele_vow = steles.finish()
		stele_used = true
	if is_instance_valid(rites):
		rites.on_descent_end(stele_used, stele_vow)
	if chronicle_entries.size() > 40:
		chronicle_entries.pop_front()
	_save_game()

func _physics_ascent_phase(delta: float) -> void:
	boulder.freeze = true
	physical_speed = 0.0
	rollback_speed = 0.0
	phase_timer += delta
	match ascent_phase:
		"summit_wait":
			# Personne ne pousse : le rocher reste au sommet, rien ne s'use, rien ne tombe.
			pass
		"fall":
			var visual: Node3D = push_feedback.boulder_visual if is_instance_valid(push_feedback) else null
			var teeter := AscentCycle.FALL_TEETER
			if phase_timer < teeter:
				# Le rocher vacille au bord, puis bascule vers l'arrière.
				var u := phase_timer / teeter
				var z_t := fall_from_z + 0.35 * u * u
				var sway := sin(phase_timer * 19.0) * 0.06 * u
				boulder.global_position = Vector3(0.15 + sway, _surface_y(z_t) + 0.95, z_t)
				last_boulder_z = z_t
			else:
				var r := clampf((phase_timer - teeter) / fall_roll_time, 0.0, 1.0)
				var start_z := fall_from_z + 0.35
				var z := lerpf(start_z, fall_to_z, r * r)
				# Vitesse monde (dérivée de la courbe) : rebonds, rotation et secousse en dépendent.
				var world_speed := absf(fall_to_z - start_z) * 2.0 * r / fall_roll_time if not fall_impacted else 0.0
				var bounce := 0.0
				if not fall_impacted:
					var amp := minf(1.3, 0.25 + world_speed * 0.015) * (1.0 - r * 0.35)
					bounce = RevoltCry.bounce_shape(r, _fall_beats()) * amp
				boulder.global_position = Vector3(0.15 + sin(r * 23.0) * 0.18 * (1.0 - r), _surface_y(z) + 0.95 + bounce, z)
				last_boulder_z = z
				physical_speed = world_speed / WORLD_Z_PER_METER
				if is_instance_valid(visual) and not fall_impacted:
					visual.rotation.x = wrapf(visual.rotation.x + minf(world_speed, 45.0) * delta / 0.95, -TAU, TAU)
				var bounce_index := int(floor(r * r * float(_fall_beats())))
				if bounce_index != fall_bounce_index and not fall_impacted:
					fall_bounce_index = bounce_index
					fall_bounce.emit(bounce_index, phase_timer)
				if is_instance_valid(cry):
					cry.update(phase_timer, delta)
					if cry.active and fall_impacted and phase_timer >= teeter + fall_roll_time + RevoltCry.WINDOW + 0.02:
						cry.finish()
						if cry.successes >= cry.beats() and is_instance_valid(guardian_banner_label):
							guardian_banner_label.modulate = Color("ffd77a")
							guardian_banner_label.visible = true
							guardian_banner_timer = AscentCycle.FALL_IMPACT_HOLD
				if r >= 1.0 and not fall_impacted:
					_fall_impact()
				if is_instance_valid(guardian_banner_label) and not fall_impacted:
					guardian_impact_timer = maxf(guardian_impact_timer, minf(0.3, world_speed * 0.004))
				if phase_timer >= teeter + fall_roll_time + AscentCycle.FALL_IMPACT_HOLD:
					_begin_descent()
		"descent":
			var axis := 0.0
			if Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT): axis -= 1.0
			if Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): axis += 1.0
			descent_x = clampf(descent_x + axis * AscentCycle.DESCENT_STRAFE_SPEED * delta, AscentCycle.DESCENT_LANE_MIN, AscentCycle.DESCENT_LANE_MAX)
			var speed := AscentCycle.DESCENT_SPEED
			var span := maxf(0.001, descent_to_z - descent_from_z)
			speed = maxf(speed, span / 25.0)
			if phase_timer < AscentCycle.DESCENT_MIN_SECONDS:
				speed = minf(speed, span / AscentCycle.DESCENT_MIN_SECONDS * 1.4)
			if cadence_autoplay and is_instance_valid(steles):
				# Joueur simulé : va toucher la première stèle, comme il choisissait le premier vœu.
				descent_x = move_toward(descent_x, steles.autopilot_x(descent_z, descent_x, 0), AscentCycle.DESCENT_STRAFE_SPEED * delta)
			var previous_z := descent_z
			descent_z = minf(descent_to_z, descent_z + speed * delta)
			if is_instance_valid(steles):
				steles.update(descent_z, descent_x)
			for shard in descent_shards:
				if not is_instance_valid(shard) or not shard.visible:
					continue
				shard.rotation.y += delta * 2.4
				var sz := shard.global_position.z
				if sz >= previous_z - 0.4 and sz <= descent_z + 0.4 and absf(shard.global_position.x - descent_x) <= AscentCycle.SHARD_PICK_RADIUS + Forge.pick_radius_bonus(tools, tool_variants):
					shard.visible = false
					descent_collected += 1
					var gain := AscentCycle.shards_per_pickup(summit_count - 1) * (RevoltCry.CRY_SHARD_VALUE if shard.has_meta("cry") else 1)
					stone_fragments += gain
					descent_fragments_gained += gain
					_play_sfx(purchase_sfx)
			if descent_z >= descent_to_z - 0.01:
				_end_descent()

func _process(delta: float) -> void:
	_refresh_hud_presence(delta)
	if not absence_report.is_empty() and is_instance_valid(absence) and is_instance_valid(boulder):
		absence_report["below_record"] = ascent_phase == "climb" and climb_position_m() < distance_m - 1.0
		absence_report["memory"] = furrow.memory_multiplier(climb_position_m(), boulder.global_position.x)
		absence.show_report(absence_report)
		absence_report = {}
	if tree_migration_note != "" and is_instance_valid(guardian_banner_label):
		_show_banner(tree_migration_note, 7.0)
		tree_migration_note = ""
	if game_paused:
		return
	var effective_push := _push_is_effective()
	heroic_burst_timer = maxf(0.0, heroic_burst_timer - delta)
	_poll_direct_controls()
	cadence.update(delta)
	# Annonce du prochain temps parfait, pour un tambour qui joue en avance.
	if not cadence_window_announced and ascent_phase == "climb":
		var beat_window: Vector2 = cadence.current_window(_cadence_window_bonus())
		if cadence.since >= beat_window.x - 0.25:
			cadence_window_announced = true
			cadence_window_opened.emit(maxf(0.0, (beat_window.x + beat_window.y) * 0.5 - cadence.since))
	if cadence_autoplay and ascent_phase == "summit_wait" and phase_timer >= 1.0:
		_heave()
	if ascent_phase == "summit_wait" and phase_timer >= SUMMIT_WAIT_REMINDER and not summit_wait_reminded:
		summit_wait_reminded = true
		_show_banner("Z / ESPACE — le rocher attend. Personne d'autre ne le poussera.", 5.0)
	# Tenir la poussée suffit : un pas d'épaule part à chaque temps (Justesse du pas l'accélère).
	if active_push and ascent_phase == "climb" and cadence.since >= _step_interval() - 0.005:
		_heave()
	heroic_burst_cooldown = maxf(0.0, heroic_burst_cooldown - delta)
	Progression.summits_reached = summit_count
	stamina = minf(stamina, _max_stamina())
	if exhausted and stamina >= _max_stamina() * EXHAUSTION_RECOVERY_RATIO:
		exhausted = false
	_process_lightning(delta, effective_push)
	if is_instance_valid(hazards):
		hazards.process_step(delta, ascent_phase == "climb" and encounter == null and not (is_instance_valid(event_panel) and event_panel.visible))
	_process_builders()
	_update_followers(delta)
	_advance_construction_clocks(delta)
	if effective_push:
		var cadence_gain: float = 1.0 if heroic_burst_timer > 0.0 else cadence.momentum_factor()
		push_momentum = minf(100.0, push_momentum + (36.0 if heroic_burst_timer > 0.0 else 24.0) * cadence_gain * Progression.momentum_gain_multiplier(upgrade_levels) * Forge.momentum_gain_multiplier(amulet) * delta)
	else:
		push_momentum = maxf(0.0, push_momentum - 18.0 * Progression.momentum_decay_multiplier(upgrade_levels) * delta)
	if effective_push:
		lifetime_active_push_seconds += delta
		if push_momentum >= 75.0:
			lifetime_high_momentum_seconds += delta
	else:
		var brace_factor := minf(1.0, BRACE_RECOVERY_FACTOR) if bracing else 1.0
		var recovered_stamina := maxf(0.0, minf(_max_stamina() - stamina, stamina_recovery * _recovery_multiplier() * brace_factor * delta))
		stamina += recovered_stamina
		lifetime_stamina_recovered += recovered_stamina
	effort += _passive_faith() * delta
	_disciples_step(delta)
	lifetime_knowledge_generated += passive_knowledge * _knowledge_multiplier() * delta
	_melt_knowledge()
	if distance_m >= next_fragment_distance:
		var gained := int(floor(distance_m / 100.0)) - int(floor((next_fragment_distance - 100.0) / 100.0))
		stone_fragments += maxi(1, gained)
		next_fragment_distance = (floor(distance_m / 100.0) + 1.0) * 100.0
	_process_milestones()
	_process_divine_trials()
	_process_mountain_trials()
	_process_guardian_trials()
	_process_apotheosis()
	if performance_overlay_enabled and is_instance_valid(performance_label):
		performance_refresh_timer += delta
		performance_frame_time_total += delta
		performance_frame_count += 1
		if performance_refresh_timer >= 0.25:
			var average_fps := float(performance_frame_count) / maxf(performance_frame_time_total, 0.001)
			var average_ms := performance_frame_time_total * 1000.0 / maxf(float(performance_frame_count), 1.0)
			performance_label.text = "PERFORMANCES · %.0f FPS · %.1f ms · limite %s" % [average_fps, average_ms, "illimitée" if fps_cap == 0 else str(fps_cap)]
			performance_refresh_timer = 0.0
			performance_frame_time_total = 0.0
			performance_frame_count = 0
	_update_heroic_charges(delta)
	if is_instance_valid(guardian_prompt_label):
		var prompt: String = encounter.prompt_text() if encounter != null and ascent_phase == "climb" else ""
		guardian_prompt_label.visible = prompt != ""
		if prompt != "":
			guardian_prompt_label.text = prompt
			var urgent: bool = encounter.window_open or prompt.ends_with("!")
			guardian_prompt_label.modulate = Color("ff9a6a") if urgent else Color("fff0c8")
	if guardian_banner_timer > 0.0:
		guardian_banner_timer = maxf(0.0, guardian_banner_timer - delta)
		if guardian_banner_timer <= 0.0 and is_instance_valid(guardian_banner_label):
			guardian_banner_label.visible = false
	if guardian_impact_timer > 0.0:
		guardian_impact_timer = maxf(0.0, guardian_impact_timer - delta)
	_animate_climb(delta, physical_speed)
	_update_cadence_gauge()
	if is_instance_valid(push_feedback):
		push_feedback.update(delta, effective_push and stamina > 0.0, stamina, push_momentum, physical_speed, heroic_burst_timer > 0.0, climb_cycle)
	var time_position := _climb_time_position()
	if absf(time_position - time_of_day_from_distance) > 0.004:
		time_of_day_from_distance = time_position
		_apply_time_of_day(time_position)
	var zone_index := int(distance_m / 500.0)
	if zone_index != last_zone:
		last_zone = zone_index
		# V15.80 : en pleine montée, le décor de la zone se reconstruit sur plusieurs images.
		zone.set_zone(zone_index, true)
		_apply_zone_atmosphere(zone_index)
		if zone_index > 0:
			events.try_trigger(zone_index, self)
	save_timer += delta
	if save_timer >= 15.0:
		save_timer = 0.0
		_save_game()
	ui_refresh_timer += delta
	if ui_refresh_timer >= 0.1:
		ui_refresh_timer = 0.0
		_update_ui()

func _toggle_progression_panel() -> void:
	progression_collapsed = not progression_collapsed
	_update_ui()
	if is_instance_valid(hud_reveal):
		hud_reveal._apply_reveal()

func _any_quick_purchase_ready() -> bool:
	for key_variant in quick_button_refs.keys():
		var b := quick_button_refs[key_variant] as Button
		if is_instance_valid(b) and not b.disabled:
			return true
	return false

func _refresh_hud_presence(delta: float) -> void:
	# L'aide des touches reste 90 s de jeu, puis s'efface (elle est rappelée dans le tutoriel et la pause).
	if is_instance_valid(controls_hint_panel) and controls_hint_panel.visible and not game_paused:
		controls_hint_timer += delta
		if controls_hint_timer > 90.0:
			controls_hint_panel.modulate.a = maxf(0.0, controls_hint_panel.modulate.a - delta * 0.5)
			if controls_hint_panel.modulate.a <= 0.0:
				controls_hint_panel.visible = false

func _strip_button_focus(node: Node) -> void:
	if node is BaseButton:
		(node as BaseButton).focus_mode = Control.FOCUS_NONE

func _input(event: InputEvent) -> void:
	if is_instance_valid(tutorial_panel) and tutorial_panel.visible:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		active_push = false
	if event is InputEventKey and event.keycode == KEY_SPACE and not event.pressed:
		active_push = false
	if event is InputEventKey and event.keycode == KEY_C and not event.pressed:
		bracing = false
	# Clic droit maintenu + déplacement : orbite libre autour du rocher.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		camera_orbit_dragging = event.pressed and not game_paused
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and camera_orbit_dragging and not game_paused:
		camera_orbit_yaw = wrapf(camera_orbit_yaw - event.relative.x * camera_orbit_sensitivity, -TAU, TAU)
		camera_orbit_pitch = clampf(camera_orbit_pitch + event.relative.y * camera_orbit_sensitivity, -0.12, 0.92)
		get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			camera_zoom = maxf(0.58, camera_zoom - 0.08)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			camera_zoom = minf(1.75, camera_zoom + 0.08)

func _unhandled_input(event: InputEvent) -> void:
	if is_instance_valid(tutorial_panel) and tutorial_panel.visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F3:
			performance_overlay_enabled = not performance_overlay_enabled
			if is_instance_valid(performance_label):
				performance_label.visible = performance_overlay_enabled
			return
		if event.keycode == KEY_ESCAPE:
			if is_instance_valid(settings_panel) and settings_panel.visible:
				_toggle_settings()
				return
			if is_instance_valid(skill_tree_panel) and skill_tree_panel.visible:
				_toggle_skill_tree()
			elif is_instance_valid(chronicle_panel) and chronicle_panel.visible:
				_toggle_chronicle()
			else:
				_toggle_pause()
			return
		if event.keycode == KEY_K and not game_paused:
			_toggle_skill_tree()
			return
		if event.keycode == KEY_TAB and not game_paused:
			_toggle_progression_panel()
			return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if is_instance_valid(tutorial_panel) and tutorial_panel.visible:
			return
		if event.pressed and ascent_phase == "fall" and not game_paused and is_instance_valid(cry):
			cry.press(phase_timer)
			return
		active_push = event.pressed
		if event.pressed and ascent_phase == "summit_wait":
			_heave()
	if event is InputEventKey and event.keycode == KEY_SPACE and not event.echo:
		if event.pressed and ascent_phase == "fall" and not game_paused and is_instance_valid(cry):
			cry.press(phase_timer)
			return
		active_push = event.pressed
		if event.pressed and ascent_phase == "summit_wait":
			_heave()
	if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode == KEY_E or event.keycode == KEY_SHIFT):
		_release_heroic()
	if event is InputEventKey and event.keycode == KEY_C and not event.echo:
		bracing = event.pressed and not game_paused
	if event is InputEventKey and event.pressed and event.keycode == KEY_R:
		camera_zoom = 1.0
		camera_orbit_yaw = CAMERA_DEFAULT_YAW
		camera_orbit_pitch = CAMERA_DEFAULT_PITCH
		camera_clear_ratio = 1.0

func _build_world() -> void:
	var env := WorldEnvironment.new()
	world_environment = Environment.new()
	world_environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	hellade_sky_material = TimeOfDay.create_sky_material()
	sky.sky_material = hellade_sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	world_environment.sky = sky
	# Ambiance issue du ciel peint, mêlée à la couleur de l'heure.
	world_environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	world_environment.ambient_light_sky_contribution = 0.6
	world_environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# V15.28 : ACES, plus contrasté et plus chaud qu'AgX (qui délavait la scène).
	world_environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	world_environment.tonemap_white = 6.0
	world_environment.tonemap_exposure = 1.3

	world_environment.ambient_light_color = Color("c9b99f")
	world_environment.ambient_light_energy = 0.45
	world_environment.fog_enabled = true
	world_environment.fog_light_color = Color("c5a17e")
	world_environment.fog_density = 0.006
	world_environment.fog_depth_begin = 24.0
	world_environment.fog_depth_end = 145.0
	world_environment.fog_depth_curve = 1.35
	world_environment.fog_aerial_perspective = 0.18
	# Les chaînes lointaines peintes dans le ciel gardent leur dessin.
	# V15.60 : 0,2 (au lieu de 0,35) : le ciel gardait la couleur crème de la brume.
	world_environment.fog_sky_affect = 0.2
	# Effets Forward+ (ignorés en repli Compatibility) ; activés selon le preset
	# dans _apply_display_settings().
	world_environment.ssao_radius = 1.6
	world_environment.ssao_intensity = 2.2
	world_environment.ssao_power = 1.6
	world_environment.ssao_detail = 0.6
	world_environment.ssao_light_affect = 0.15
	world_environment.volumetric_fog_density = 0.006
	world_environment.volumetric_fog_albedo = Color("e8c9a0")
	world_environment.volumetric_fog_anisotropy = 0.55
	world_environment.volumetric_fog_length = 96.0
	world_environment.volumetric_fog_detail_spread = 2.0
	world_environment.volumetric_fog_sky_affect = 0.0
	world_environment.glow_intensity = 0.55
	world_environment.glow_strength = 0.9
	world_environment.glow_bloom = 0.04
	world_environment.glow_hdr_threshold = 1.15
	world_environment.adjustment_enabled = true
	world_environment.adjustment_contrast = 1.1
	world_environment.adjustment_saturation = 1.0
	env.environment = world_environment
	add_child(env)
	sun_light = DirectionalLight3D.new()
	# Soleil bas devant le joueur, comme sur l'image de référence : contre-jour doré.
	sun_light.rotation_degrees = Vector3(-20, 160, 0)
	sun_light.light_energy = 1.52
	add_child(sun_light)
	follow_camera = Camera3D.new()
	follow_camera.position = Vector3(8.5, 6.4, 13.5)
	follow_camera.fov = 46.0
	follow_camera.near = 0.12
	follow_camera.far = 220.0
	# La caméra doit appartenir à l'arbre avant look_at(), sinon son orientation
	# n'est pas appliquée et elle peut regarder dans la mauvaise direction.
	add_child(follow_camera)
	# look_at_from_position fonctionne même pendant une construction différée.
	follow_camera.look_at_from_position(follow_camera.position, Vector3(0, 2.9, -6.5), Vector3.UP)
	follow_camera.current = true
	sun_light.shadow_enabled = true
	sun_light.directional_shadow_max_distance = 65.0
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun_light.shadow_bias = 0.055
	sun_light.shadow_normal_bias = 1.1
	sun_light.shadow_opacity = 0.9
	fill_light = DirectionalLight3D.new()
	fill_light.name = "CoolSkyFill"
	fill_light.rotation_degrees = Vector3(-18.0, 145.0, 0.0)
	fill_light.light_color = Color("b8c4d1")
	fill_light.light_energy = 0.26
	fill_light.shadow_enabled = false
	add_child(fill_light)

func _apply_zone_atmosphere(zone_index: int) -> void:
	if not is_instance_valid(world_environment) or not is_instance_valid(sun_light) or not is_instance_valid(fill_light):
		return
	# V15.28 : soleil, ciel et brume viennent de la table des heures (DA style A).
	# V15.54 : l'heure est celle de la montée en cours, plus celle de la zone.
	_apply_time_of_day(_climb_time_position())
	if is_instance_valid(atmosphere_particles):
		match clampi(zone_index, 0, 3):
			1:
				atmosphere_particles.color = Color("d8c9a4")
				atmosphere_particles.gravity = Vector3(0.0, 0.08, 0.42)
			2:
				atmosphere_particles.color = Color("ff875f")
				atmosphere_particles.gravity = Vector3(0.0, 0.72, 0.0)
			3:
				atmosphere_particles.color = Color("dce8f4")
				atmosphere_particles.gravity = Vector3(0.0, -0.04, 0.08)
			_:
				atmosphere_particles.color = Color("d6b38b")
				atmosphere_particles.gravity = Vector3(0.0, 0.12, 0.0)


func _build_audio() -> void:
	sfx_player = AudioStreamPlayer.new()
	sfx_player.volume_db = -10.0
	add_child(sfx_player)
	purchase_sfx = _create_tone(660.0, 0.13, 0.32)
	event_sfx = _create_tone(490.0, 0.28, 0.28)
	prestige_sfx = _create_tone(330.0, 0.48, 0.34)

func _create_tone(frequency: float, duration: float, amplitude: float) -> AudioStreamWAV:
	var sample_rate := 22050
	var sample_count := int(sample_rate * duration)
	var samples := PackedByteArray()
	samples.resize(sample_count * 2)
	for i in range(sample_count):
		var progress := float(i) / float(sample_count)
		var envelope := pow(1.0 - progress, 2.2)
		var fundamental := sin(TAU * frequency * float(i) / float(sample_rate))
		var overtone := sin(TAU * frequency * 2.0 * float(i) / float(sample_rate)) * 0.18
		var sample_value := clampf((fundamental + overtone) * envelope * amplitude, -1.0, 1.0)
		samples.encode_s16(i * 2, int(sample_value * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.stereo = false
	stream.data = samples
	return stream

func _play_sfx(stream: AudioStreamWAV) -> void:
	if not is_instance_valid(sfx_player) or stream == null:
		return
	sfx_player.stream = stream
	sfx_player.play()

func _build_sisyphus() -> void:
	# V15.24 : corps articulé en volumes lissés (scripts/sisyphus_model.gd).
	SisyphusModel.build(self)
	sisyphus.position = Vector3(-1.25, 0.6, 1.0)
	boulder = RigidBody3D.new()
	boulder.name = "PhysicalBoulder"
	boulder.mass = 1.0
	boulder.gravity_scale = 1.0
	boulder.linear_damp = 18.0
	boulder.angular_damp = 0.25
	boulder.can_sleep = false
	boulder.continuous_cd = true
	# Le roulis est rendu par un pivot visuel piloté par la distance (push_feedback.gd).
	boulder.lock_rotation = true
	boulder.position = Vector3(0.15, 1.84, -1.15)
	add_child(boulder)
	var rock_collision := CollisionShape3D.new()
	var rock_shape := SphereShape3D.new()
	rock_shape.radius = 0.95
	rock_collision.shape = rock_shape
	boulder.add_child(rock_collision)
	var rock_physics := PhysicsMaterial.new()
	rock_physics.friction = 0.02
	rock_physics.bounce = 0.0
	boulder.physics_material_override = rock_physics
	var rock := MeshInstance3D.new()
	# V15.58 : rocher arrondi et bosselé (scripts/boulder_mesh.gd) au lieu de l'icosaèdre à facettes.
	rock.mesh = BoulderMesh.build(1.3)
	rock.scale = Vector3(1.0, 0.94, 1.08)
	# Rocher de Sisyphe : calcaire photo (ambientCG Rock051) en triplanaire objet,
	# matériau standard opaque (la version shader paraissait translucide).
	var boulder_material := StandardMaterial3D.new()
	boulder_material.albedo_texture = TerrainSurface.ROCK_ALBEDO
	# V15.31 : calcaire clair et chaud, comme le rocher de l'image de référence.
	boulder_material.albedo_color = Color(0.95, 0.88, 0.78)
	boulder_material.normal_enabled = true
	boulder_material.normal_texture = TerrainSurface.ROCK_NORMAL
	boulder_material.normal_scale = 1.0
	boulder_material.roughness = 0.92
	boulder_material.uv1_triplanar = true
	boulder_material.uv1_triplanar_sharpness = 4.0
	# V15.58 : grain plus fin, la photo ne paraît plus étirée sur la face vue.
	boulder_material.uv1_scale = Vector3(0.5, 0.5, 0.5)
	# V15.47 : maintenant que la face tournée vers la caméra est la bonne (voir
	# scripts/boulder_mesh.gd), elle est à contre-jour. Un peu de lumière
	# propre, prise sur la texture, tient lieu du rebond du chemin ensoleillé et
	# garde le calcaire clair de la référence. divine_light.gd la baisse la nuit.
	boulder_material.emission_enabled = true
	boulder_material.emission = Color(0.42, 0.36, 0.29)
	boulder_material.emission_texture = TerrainSurface.ROCK_ALBEDO
	boulder_material.emission_energy_multiplier = 0.14
	rock.material_override = boulder_material
	boulder.add_child(rock)
	# V15.9 : les sphères, capsules et cristaux collés au rocher sont retirés ;
	# la roche photo triplanaire (en espace objet, elle roule avec lui) porte le détail.
	dust_particles = CPUParticles3D.new()
	dust_particles.name = "PushingDust"
	dust_particles.amount = 28
	dust_particles.lifetime = 0.7
	dust_particles.emitting = false
	dust_particles.position = Vector3(0.0, -0.74, 0.28)
	dust_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust_particles.emission_box_extents = Vector3(0.62, 0.07, 0.32)
	dust_particles.direction = Vector3(0.0, 0.45, 1.0)
	dust_particles.spread = 42.0
	dust_particles.gravity = Vector3(0.0, -2.2, 0.0)
	dust_particles.initial_velocity_min = 0.35
	dust_particles.initial_velocity_max = 1.05
	dust_particles.scale_amount_min = 0.3
	dust_particles.scale_amount_max = 0.85
	# V15.26 : billboards doux sans ombre portée (les ombres des quads faisaient
	# des disques et des facettes sombres sur le rocher et le sol).
	dust_particles.color_ramp = PushFeedback.fade_ramp(Color.WHITE, 0.42)
	dust_particles.mesh = PushFeedback.soft_puff_mesh(0.55, Color.WHITE)
	dust_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	boulder.add_child(dust_particles)

func _build_atmosphere_particles() -> void:
	atmosphere_particles = CPUParticles3D.new()
	atmosphere_particles.name = "BiomeAtmosphere"
	atmosphere_particles.amount = 58
	atmosphere_particles.lifetime = 7.5
	atmosphere_particles.preprocess = 1.5
	atmosphere_particles.local_coords = true
	atmosphere_particles.emitting = true
	atmosphere_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	atmosphere_particles.emission_box_extents = Vector3(9.0, 4.5, 14.0)
	atmosphere_particles.direction = Vector3(0.0, 1.0, 0.0)
	atmosphere_particles.spread = 180.0
	atmosphere_particles.gravity = Vector3(0.0, 0.12, 0.0)
	atmosphere_particles.initial_velocity_min = 0.035
	atmosphere_particles.initial_velocity_max = 0.24
	atmosphere_particles.scale_amount_min = 0.22
	atmosphere_particles.scale_amount_max = 0.62
	atmosphere_particles.color = Color("d6b38b")
	var mote_mesh := PushFeedback.soft_puff_mesh(0.09, Color.WHITE)
	atmosphere_particles.color_ramp = PushFeedback.fade_ramp(Color.WHITE, 0.6)
	atmosphere_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	atmosphere_particles.mesh = mote_mesh
	atmosphere_particles.position = Vector3(0.0, 4.0, 0.0)
	add_child(atmosphere_particles)

func _material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.92
	return mat

func _rebuild_assistants() -> void:
	for helper in assistants:
		if is_instance_valid(helper):
			helper.queue_free()
	assistants.clear()
	assistant_arms.clear()
	# V15.26 : ce décor en boîtes et capsules qui suivait le rocher (jugé « moche et
	# chelou ») n'est plus construit ; l'amélioration garde tous ses effets de jeu.
	if not LEGACY_FOLLOWER_PROPS:
		return
	for i in range(int(upgrade_levels.get("assistant", 0))):
		var helper := Node3D.new()
		helper.position = Vector3(1.55 + float(i % 3) * 0.65, 0.0, 0.65 + float(i / 3) * 0.55)
		add_child(helper)
		var tunic := MeshInstance3D.new()
		var tunic_mesh := CapsuleMesh.new()
		tunic_mesh.radius = 0.24
		tunic_mesh.height = 0.95
		tunic.mesh = tunic_mesh
		tunic.position.y = 0.75
		tunic.material_override = _material(Color("596b70"))
		helper.add_child(tunic)
		var head := MeshInstance3D.new()
		var head_mesh := SphereMesh.new()
		head_mesh.radius = 0.19
		head_mesh.height = 0.38
		head.mesh = head_mesh
		head.position.y = 1.43
		head.material_override = _material(Color("c99a72"))
		helper.add_child(head)
		var arm := MeshInstance3D.new()
		var arm_mesh := CapsuleMesh.new()
		arm_mesh.radius = 0.09
		arm_mesh.height = 0.58
		arm.mesh = arm_mesh
		arm.position = Vector3(0.0, 1.0, -0.3)
		arm.rotation_degrees = Vector3(-48, 0, 0)
		arm.material_override = _material(Color("c99a72"))
		helper.add_child(arm)
		assistant_arms.append(arm)
		assistants.append(helper)

func _rebuild_scribe_station() -> void:
	if is_instance_valid(scribe_station):
		scribe_station.queue_free()
	scribe_station = null
	scribe_arm = null
	# V15.26 : ce décor en boîtes et capsules qui suivait le rocher (jugé « moche et
	# chelou ») n'est plus construit ; l'amélioration garde tous ses effets de jeu.
	if not LEGACY_FOLLOWER_PROPS:
		return
	if int(upgrade_levels.get("scribe", 0)) <= 0:
		return
	scribe_station = Node3D.new()
	scribe_station.position = Vector3(3.0, 0.0, 0.4)
	add_child(scribe_station)
	var desk := MeshInstance3D.new()
	var desk_mesh := BoxMesh.new()
	desk_mesh.size = Vector3(1.35, 0.18, 0.72)
	desk.mesh = desk_mesh
	desk.position.y = 0.72
	desk.material_override = _material(Color("78553d"))
	scribe_station.add_child(desk)
	var leg_mesh := BoxMesh.new()
	leg_mesh.size = Vector3(0.12, 0.72, 0.12)
	for x in [-0.52, 0.52]:
		for z in [-0.24, 0.24]:
			var leg := MeshInstance3D.new()
			leg.mesh = leg_mesh
			leg.position = Vector3(x, 0.36, z)
			leg.material_override = _material(Color("60442f"))
			scribe_station.add_child(leg)
	var scroll := MeshInstance3D.new()
	var scroll_mesh := BoxMesh.new()
	scroll_mesh.size = Vector3(0.48, 0.035, 0.34)
	scroll.mesh = scroll_mesh
	scroll.position = Vector3(0.0, 0.83, -0.04)
	scroll.material_override = _material(Color("d8c69b"))
	scribe_station.add_child(scroll)
	var book_count := mini(int(upgrade_levels.get("scribe", 0)), 6)
	for i in range(book_count):
		var book := MeshInstance3D.new()
		var book_mesh := BoxMesh.new()
		book_mesh.size = Vector3(0.22, 0.10, 0.28)
		book.mesh = book_mesh
		book.position = Vector3(-0.48 + float(i % 3) * 0.24, 0.91 + float(i / 3) * 0.11, 0.0)
		book.rotation.y = float(i % 2) * 0.12
		book.material_override = _material(Color("6f493e").lerp(Color("b79b70"), float(i % 3) * 0.16))
		scribe_station.add_child(book)
	var scribe := MeshInstance3D.new()
	var scribe_mesh := CapsuleMesh.new()
	scribe_mesh.radius = 0.2
	scribe_mesh.height = 0.95
	scribe.mesh = scribe_mesh
	scribe.position = Vector3(0.0, 0.65, 0.78)
	scribe.material_override = _material(Color("64767b"))
	scribe_station.add_child(scribe)
	# Bras articulé : le mouvement de plume rend la production de savoir visible.
	scribe_arm = MeshInstance3D.new()
	var scribe_arm_mesh := CapsuleMesh.new()
	scribe_arm_mesh.radius = 0.065
	scribe_arm_mesh.height = 0.48
	scribe_arm.mesh = scribe_arm_mesh
	scribe_arm.position = Vector3(0.16, 1.02, 0.53)
	scribe_arm.rotation_degrees = Vector3(-58.0, 0.0, -12.0)
	scribe_arm.material_override = _material(Color("c99a72"))
	scribe_station.add_child(scribe_arm)

func _rebuild_stonework_station() -> void:
	if is_instance_valid(stonework_station):
		stonework_station.queue_free()
	stonework_station = null
	stonework_hammer = null
	stonework_forge_glow = null
	# V15.26 : ce décor en boîtes et capsules qui suivait le rocher (jugé « moche et
	# chelou ») n'est plus construit ; l'amélioration garde tous ses effets de jeu.
	if not LEGACY_FOLLOWER_PROPS:
		return
	var level := int(upgrade_levels.get("stonework", 0))
	if level <= 0:
		return
	stonework_station = Node3D.new()
	add_child(stonework_station)
	var bench := MeshInstance3D.new()
	var bench_mesh := BoxMesh.new()
	bench_mesh.size = Vector3(1.45, 0.22, 0.82)
	bench.mesh = bench_mesh
	bench.position.y = 0.82
	bench.material_override = _material(Color("78553d"))
	stonework_station.add_child(bench)
	for i in range(mini(2 + level * 2, 10)):
		var block := MeshInstance3D.new()
		var block_mesh := BoxMesh.new()
		block_mesh.size = Vector3(0.38, 0.28, 0.30)
		block.mesh = block_mesh
		block.position = Vector3(-0.65 + float(i % 3) * 0.4, 0.22 + float(i / 3) * 0.3, -0.62)
		block.material_override = _material(Color("898078"))
		stonework_station.add_child(block)
	if level >= 2:
		for x in [-0.78, 0.78]:
			var post := MeshInstance3D.new()
			var post_mesh := BoxMesh.new()
			post_mesh.size = Vector3(0.12, 1.65, 0.12)
			post.mesh = post_mesh
			post.position = Vector3(x, 0.82, -0.72)
			post.material_override = _material(Color("8a6547"))
			stonework_station.add_child(post)
	if level >= 3:
		stonework_hammer = MeshInstance3D.new()
		var hammer_mesh := CapsuleMesh.new()
		hammer_mesh.radius = 0.075
		hammer_mesh.height = 0.68
		stonework_hammer.mesh = hammer_mesh
		stonework_hammer.position = Vector3(0.32, 1.22, 0.12)
		stonework_hammer.material_override = _material(Color("b58a58"))
		stonework_station.add_child(stonework_hammer)
	if level >= 4:
		stonework_forge_glow = MeshInstance3D.new()
		var glow_mesh := SphereMesh.new()
		glow_mesh.radius = 0.19
		glow_mesh.height = 0.38
		stonework_forge_glow.mesh = glow_mesh
		stonework_forge_glow.position = Vector3(-0.88, 0.3, 0.48)
		var glow_material := StandardMaterial3D.new()
		glow_material.albedo_color = Color("e78b4b")
		glow_material.emission_enabled = true
		glow_material.emission = Color("ff8a42")
		glow_material.emission_energy_multiplier = 1.4
		stonework_forge_glow.material_override = glow_material
		stonework_station.add_child(stonework_forge_glow)

func _rebuild_winches() -> void:
	for machine in winches:
		if is_instance_valid(machine):
			machine.queue_free()
	winches.clear()
	winch_drums.clear()
	winch_cables.clear()
	# V15.26 : ce décor en boîtes et capsules qui suivait le rocher (jugé « moche et
	# chelou ») n'est plus construit ; l'amélioration garde tous ses effets de jeu.
	if not LEGACY_FOLLOWER_PROPS:
		return
	for i in range(int(upgrade_levels.get("machinerie", 0))):
		var machine := Node3D.new()
		machine.position = Vector3(-2.5 - float(i % 2) * 0.8, 0.0, 0.2 + float(i / 2) * 1.0)
		add_child(machine)
		var base := MeshInstance3D.new()
		var base_mesh := BoxMesh.new()
		base_mesh.size = Vector3(1.8, 0.22, 0.8)
		base.mesh = base_mesh
		base.position.y = 0.2
		base.material_override = _material(Color("806044"))
		machine.add_child(base)
		for side in [-1.0, 1.0]:
			var support := MeshInstance3D.new()
			var support_mesh := BoxMesh.new()
			support_mesh.size = Vector3(0.18, 1.25, 0.2)
			support.mesh = support_mesh
			support.position = Vector3(side * 0.58, 0.82, 0.0)
			support.material_override = _material(Color("9a7652"))
			machine.add_child(support)
		var drum := MeshInstance3D.new()
		var drum_mesh := CylinderMesh.new()
		drum_mesh.top_radius = 0.34
		drum_mesh.bottom_radius = 0.34
		drum_mesh.height = 0.82
		drum.mesh = drum_mesh
		drum.position.y = 1.05
		drum.rotation.z = deg_to_rad(90.0)
		drum.material_override = _material(Color("b18a5e"))
		machine.add_child(drum)
		if int(upgrade_levels.get("machinerie", 0)) >= 2:
			for side in [-1.0, 1.0]:
				var brace := MeshInstance3D.new()
				var brace_mesh := BoxMesh.new()
				brace_mesh.size = Vector3(0.10, 1.05, 0.10)
				brace.mesh = brace_mesh
				brace.position = Vector3(side * 0.72, 0.78, 0.0)
				brace.rotation.z = deg_to_rad(side * 12.0)
				brace.material_override = _material(Color("6f5140"))
				machine.add_child(brace)
		if int(upgrade_levels.get("machinerie", 0)) >= 3:
			var gear := MeshInstance3D.new()
			var gear_mesh := CylinderMesh.new()
			gear_mesh.top_radius = 0.25
			gear_mesh.bottom_radius = 0.25
			gear_mesh.height = 0.12
			gear.mesh = gear_mesh
			gear.position = Vector3(0.0, 1.05, 0.46)
			gear.rotation.x = deg_to_rad(90.0)
			gear.material_override = _material(Color("c6a46a"))
			machine.add_child(gear)
		var cable := MeshInstance3D.new()
		var cable_mesh := CylinderMesh.new()
		cable_mesh.top_radius = 0.035
		cable_mesh.bottom_radius = 0.035
		cable_mesh.height = 1.0
		cable.mesh = cable_mesh
		cable.material_override = _material(Color("c5a77b"))
		machine.add_child(cable)
		winches.append(machine)
		winch_drums.append(drum)
		winch_cables.append(cable)

func _animate_climb(delta: float, speed: float) -> void:
	if not is_instance_valid(boulder):
		return
	var rock_position := boulder.global_position
	var pushing := _push_is_effective()
	var walking := ascent_phase == "descent"
	var focus_position := rock_position
	# Chute : la caméra poursuit le rocher qui dévale, puis se retourne vers la montagne.
	var chasing := ascent_phase == "fall" and phase_timer >= AscentCycle.FALL_TEETER and not fall_impacted
	var fall_landed := ascent_phase == "fall" and fall_impacted
	var sisyphus_spot := Vector3(-1.25, _surface_y(summit_z + 2.2) + 0.95, summit_z + 2.2)
	if ascent_phase == "fall" and not chasing and not fall_landed:
		focus_position = sisyphus_spot
	elif walking:
		focus_position = Vector3(descent_x, _surface_y(descent_z) + 0.95, descent_z)
	var target_effort := 1.0 if pushing else (0.55 if walking else 0.0)
	if stamina < 18.0:
		target_effort *= 0.62
	push_animation_blend = move_toward(push_animation_blend, target_effort, delta * (4.8 if pushing else 3.2))
	var speed_ratio := clampf(speed / 1.8, 0.0, 1.0)
	var cycle_rate := lerpf(2.0, 6.4, speed_ratio) if pushing else (5.2 if walking else 1.15)
	if heroic_burst_timer > 0.0:
		cycle_rate *= 1.22
	climb_cycle = fposmod(climb_cycle + delta * cycle_rate, TAU)
	var gait := sin(climb_cycle)
	var effort := push_animation_blend
	var breathing := sin(float(Time.get_ticks_msec()) * 0.0024) * 0.012
	var bob := sin(climb_cycle * 2.0) * (0.045 + speed_ratio * 0.025) * effort + breathing
	var lean_angle := lerpf(0.0, -13.0 - speed_ratio * 3.0, effort)
	if stamina < 18.0 and pushing:
		lean_angle += 3.5
	if is_instance_valid(sisyphus):
		if ascent_phase == "climb":
			# V15.24 : mains posées sur le rocher, légèrement de trois quarts.
			# V15.29 : un pas en arrière, le rocher agrandi (rayon visuel 1,28).
			sisyphus.global_position = rock_position + Vector3(-0.92, SISYPHUS_GROUND_OFFSET + bob, 2.2)
			sisyphus.rotation.y = -0.38 - (hazards.steer_axis * 0.22 if is_instance_valid(hazards) else 0.0)
		else:
			# Pendant la chute, Sisyphe reste au sommet ; à la redescente, il fait demi-tour.
			var body_spot := sisyphus_spot if ascent_phase == "fall" else focus_position
			sisyphus.global_position = body_spot + Vector3(0.0, SISYPHUS_GROUND_OFFSET + bob, 0.0)
			sisyphus.rotation.y = PI if walking else 0.0
		sisyphus.rotation.x = deg_to_rad(lean_angle)
		sisyphus.rotation.z = deg_to_rad(gait * 2.8 * effort)
		# V15.24 : rig du modèle articulé. Bras le long de -Z à 0° ; hanches et
		# genoux pivotent en X (angle négatif = pied vers l'arrière).
		var stride := gait * lerpf(0.0, 24.0, effort)
		if is_instance_valid(sisyphus_body):
			sisyphus_body.rotation.x = deg_to_rad(lerpf(-4.0, -24.0, effort if not walking else 0.2) + lean_angle * 0.35)
			sisyphus_body.rotation.z = deg_to_rad(gait * 2.0 * effort)
			sisyphus_body.rotation.y = deg_to_rad(gait * 3.0 * effort)
		if is_instance_valid(sisyphus_sash_tail):
			var cloth_wind := sin(float(Time.get_ticks_msec()) * 0.0032)
			sisyphus_sash_tail.rotation.z = deg_to_rad(cloth_wind * lerpf(3.0, 9.0, effort) + gait * 5.5 * effort)
			sisyphus_sash_tail.rotation.x = deg_to_rad(-16.0 - cloth_wind * 5.0 - (7.0 if heroic_burst_timer > 0.0 else 0.0))
		var arm_pitch := -78.0
		if pushing or ascent_phase == "climb":
			arm_pitch = lerpf(-78.0, 18.0, clampf(effort * 1.4, 0.0, 1.0))
		for arm_index in range(2):
			var arm: MeshInstance3D = sisyphus_left_arm if arm_index == 0 else sisyphus_right_arm
			if not is_instance_valid(arm):
				continue
			var side := -1.0 if arm_index == 0 else 1.0
			var swing := gait * side * (5.0 * effort if not walking else 18.0)
			arm.rotation_degrees = Vector3(arm_pitch + swing, side * lerpf(-10.0, 12.0, effort), side * -6.0)
		for leg_index in range(2):
			var leg: MeshInstance3D = sisyphus_left_leg if leg_index == 0 else sisyphus_right_leg
			if not is_instance_valid(leg):
				continue
			var phase := gait if leg_index == 0 else -gait
			# Jambes : en poussée, appui arrière tendu, genou fléchi en avant.
			leg.rotation.x = deg_to_rad(lerpf(0.0, 6.0, effort) + phase * (stride if not walking else 20.0))
			var knee: Node3D = leg.get_node_or_null("Knee")
			if knee:
				knee.rotation.x = deg_to_rad(-(6.0 + maxf(0.0, phase) * 34.0) * maxf(effort, 0.25 if walking else 0.0) - 3.0)
	var automation_phase := float(Time.get_ticks_msec()) * 0.009
	for i in range(assistants.size()):
		if is_instance_valid(assistants[i]):
			assistants[i].global_position = rock_position + Vector3(1.4 + float(i % 3) * 0.65, ASSISTANT_GROUND_OFFSET, 1.8 + float(i / 3) * 0.55)
		if i < assistant_arms.size() and is_instance_valid(assistant_arms[i]):
			var work_cycle := sin(automation_phase + float(i) * 1.7)
			assistant_arms[i].rotation_degrees = Vector3(-48.0 + work_cycle * 9.0, 0.0, work_cycle * 5.0)
	for i in range(winches.size()):
		if is_instance_valid(winches[i]):
			winches[i].global_position = rock_position + Vector3(-2.5 - float(i % 2) * 0.8, WINCH_GROUND_OFFSET, 1.3 + float(i / 2) * 1.0)
	for i in range(winch_drums.size()):
		if is_instance_valid(winch_drums[i]):
			winch_drums[i].rotation.x += speed * delta * 1.5
		if i < winch_cables.size() and is_instance_valid(winch_cables[i]) and i < winches.size() and is_instance_valid(winches[i]):
			var cable := winch_cables[i]
			var machine := winches[i]
			var cable_start := Vector3(0.0, 1.05, 0.0)
			var cable_end := machine.to_local(rock_position + Vector3(-0.2, 0.35, 0.25))
			var cable_vector := cable_end - cable_start
			var cable_length := cable_vector.length()
			cable.position = (cable_start + cable_end) * 0.5
			cable.quaternion = Quaternion(Vector3.UP, cable_vector.normalized())
			cable.scale = Vector3.ONE
			cable.scale.y = maxf(0.1, cable_length)
	if is_instance_valid(stonework_station):
		stonework_station.global_position = rock_position + Vector3(3.5, SCRIBE_GROUND_OFFSET, -1.8)
		if is_instance_valid(stonework_hammer):
			stonework_hammer.rotation.z = deg_to_rad(-48.0 + sin(float(Time.get_ticks_msec()) * 0.012) * 24.0)
		if is_instance_valid(stonework_forge_glow):
			var pulse := 1.0 + sin(float(Time.get_ticks_msec()) * 0.004) * 0.08
			stonework_forge_glow.scale = Vector3.ONE * pulse
	if is_instance_valid(scribe_station):
		scribe_station.global_position = rock_position + Vector3(3.0, SCRIBE_GROUND_OFFSET, 2.4)
		if is_instance_valid(scribe_arm):
			var writing_cycle := sin(float(Time.get_ticks_msec()) * 0.032)
			scribe_arm.rotation_degrees = Vector3(-58.0 + writing_cycle * 4.0, 0.0, -12.0 + writing_cycle * 13.0)
	if is_instance_valid(follow_camera) and follow_camera.is_inside_tree():
		if is_instance_valid(atmosphere_particles):
			atmosphere_particles.global_position = focus_position + Vector3(0.0, 4.0, 0.0)
		# Visée au-dessus et en avant du rocher : le chemin monte dans le cadre.
		# V15.68 : visée ramenée sur le rocher (-5 → -1 m) : Sisyphe avait les
		# pieds au bord bas de l'image (92 % de la hauteur) et sortait du cadre dès
		# que la poussée avançait la caméra (« la caméra coupe Sisyphe »).
		var camera_target := focus_position + Vector3(-0.4, 0.35, -1.0)
		var camera_direction := Vector3(sin(camera_orbit_yaw) * cos(camera_orbit_pitch), sin(camera_orbit_pitch), cos(camera_orbit_yaw) * cos(camera_orbit_pitch))
		if chasing:
			# Dégringolade : la caméra suit en amont du rocher et regarde la vallée où il file.
			camera_target = focus_position + Vector3(0.0, 0.4, 7.0)
			camera_direction = Vector3(-camera_direction.x * 0.6, camera_direction.y + 0.05, -camera_direction.z).normalized()
		elif walking:
			# Redescente : la caméra passe en amont de Sisyphe et regarde vers la vallée,
			# pour voir les éclats qui arrivent.
			camera_target = focus_position + Vector3(0.0, 0.9, 4.5)
			camera_direction = Vector3(-camera_direction.x, camera_direction.y + 0.12, -camera_direction.z).normalized()
		var camera_side := Vector3(cos(camera_orbit_yaw), 0.0, -sin(camera_orbit_yaw))
		var camera_forward := Vector3(-sin(camera_orbit_yaw), 0.0, -cos(camera_orbit_yaw))
		# V15.63 : la caméra ne se déplace plus avec Z/S (Z pousse, S retient) ;
		# elle suit le rocher, et la collision avec le talus est lissée au lieu de sauter.
		var camera_position := focus_position + camera_direction * CAMERA_DISTANCE * camera_zoom
		var camera_query := PhysicsRayQueryParameters3D.create(camera_target, camera_position)
		if is_instance_valid(boulder):
			camera_query.exclude = [boulder.get_rid()]
		var camera_hit := get_world_3d().direct_space_state.intersect_ray(camera_query)
		var ray_length := maxf(0.001, camera_target.distance_to(camera_position))
		var clear_ratio := 1.0
		if not camera_hit.is_empty():
			clear_ratio = clampf((camera_target.distance_to(camera_hit.position) - 0.45) / ray_length, 0.25, 1.0)
		if camera_cut_pending:
			camera_clear_ratio = clear_ratio
		# Rentre vite devant un obstacle, ressort lentement : plus d'aller-retour contre le talus.
		var clear_rate := 9.0 if clear_ratio < camera_clear_ratio else 1.6
		camera_clear_ratio = move_toward(camera_clear_ratio, clear_ratio, delta * clear_rate)
		camera_position = camera_target.lerp(camera_position, camera_clear_ratio)
		if guardian_impact_timer > 0.0:
			var shake := minf(guardian_impact_timer, 0.9) / 0.45 * 0.075
			camera_position += Vector3(sin(float(Time.get_ticks_msec()) * 0.055) * shake, cos(float(Time.get_ticks_msec()) * 0.071) * shake * 0.65, 0.0)
		# Plus le rocher va vite, plus la caméra colle : elle ne décroche plus à grande vitesse.
		var follow_rate := maxf(6.0 if walking else 2.5, physical_speed * WORLD_Z_PER_METER * 0.8)
		if chasing:
			follow_rate = 40.0
		if not camera_base_ready:
			camera_base_position = follow_camera.global_position
			camera_base_ready = true
		camera_base_position = camera_base_position.lerp(camera_position, clampf(delta * follow_rate, 0.0, 1.0))
		if camera_cut_pending:
			camera_cut_pending = false
			camera_base_position = camera_position
		follow_camera.look_at_from_position(camera_base_position, camera_target, Vector3.UP)
		if is_instance_valid(push_feedback):
			# Vibration et poussée vers l'avant appliquées après le lissage, dans le repère caméra.
			follow_camera.global_position += follow_camera.global_transform.basis * push_feedback.get_camera_offset()
			follow_camera.fov = 46.0 + push_feedback.get_fov_offset()
	if is_instance_valid(zone):
		zone.recycle_landmarks(focus_position.z)

# Styles et thème « figures noires » : scripts/hellade_ui.gd (DA, lot 8).
func _ui_button_style(fill: Color, outline: Color) -> StyleBoxFlat:
	return HelladeUI.button_style(fill, outline)

func _build_ui_theme() -> Theme:
	return HelladeUI.build_theme()

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var ui_root := Control.new()
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.theme = _build_ui_theme()
	layer.add_child(ui_root)
	var panel := PanelContainer.new()
	panel.position = Vector2(18, 18)
	panel.custom_minimum_size = Vector2(326, 395)
	ui_root.add_child(panel)
	var milestone_panel := PanelContainer.new()
	milestone_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	milestone_panel.position = Vector2(-360, 68)
	milestone_panel.custom_minimum_size = Vector2(340, 166)
	ui_root.add_child(milestone_panel)
	var milestone_box := VBoxContainer.new()
	milestone_panel.add_child(milestone_box)
	milestone_label = Label.new()
	milestone_label.add_theme_font_size_override("font_size", 12)
	milestone_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	milestone_box.add_child(milestone_label)
	milestone_bar = ProgressBar.new()
	milestone_bar.min_value = 0.0
	milestone_bar.max_value = 100.0
	milestone_bar.show_percentage = false
	milestone_bar.custom_minimum_size = Vector2(310, 10)
	milestone_box.add_child(milestone_bar)
	guardian_status_label = Label.new()
	guardian_status_label.add_theme_font_size_override("font_size", 11)
	guardian_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	milestone_box.add_child(guardian_status_label)
	guardian_progress_bar = ProgressBar.new()
	guardian_progress_bar.min_value = 0.0
	guardian_progress_bar.max_value = 100.0
	guardian_progress_bar.show_percentage = false
	guardian_progress_bar.custom_minimum_size = Vector2(310, 8)
	milestone_box.add_child(guardian_progress_bar)
	guardian_prompt_label = Label.new()
	guardian_prompt_label.set_anchors_preset(Control.PRESET_CENTER)
	guardian_prompt_label.position = Vector2(-460.0, -170.0)
	guardian_prompt_label.size = Vector2(920.0, 60.0)
	guardian_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	guardian_prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guardian_prompt_label.add_theme_font_size_override("font_size", 34)
	guardian_prompt_label.add_theme_color_override("font_color", Color("fff0c8"))
	guardian_prompt_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
	guardian_prompt_label.add_theme_constant_override("shadow_offset_x", 2)
	guardian_prompt_label.add_theme_constant_override("shadow_offset_y", 2)
	guardian_prompt_label.visible = false
	guardian_prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(guardian_prompt_label)
	guardian_banner_label = Label.new()
	guardian_banner_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	guardian_banner_label.position = Vector2(0.0, 112.0)
	guardian_banner_label.custom_minimum_size = Vector2(0.0, 44.0)
	# Bandeau centré entre les panneaux latéraux, sur plusieurs lignes si besoin.
	guardian_banner_label.offset_left = 430.0
	guardian_banner_label.offset_right = -430.0
	guardian_banner_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	guardian_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	guardian_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	guardian_banner_label.add_theme_font_size_override("font_size", 24)
	guardian_banner_label.add_theme_color_override("font_color", Color("f3d49a"))
	guardian_banner_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	guardian_banner_label.visible = false
	ui_root.add_child(guardian_banner_label)
	var stats := VBoxContainer.new()
	stats.add_theme_constant_override("separation", 8)
	panel.add_child(stats)
	ui_label = Label.new()
	ui_label.add_theme_font_size_override("font_size", 17)
	stats.add_child(ui_label)
	stamina_bar = ProgressBar.new()
	stamina_bar.min_value = 0
	stamina_bar.max_value = 100
	stamina_bar.show_percentage = true
	stamina_bar.custom_minimum_size = Vector2(280, 18)
	stats.add_child(stamina_bar)
	momentum_label = Label.new()
	momentum_label.add_theme_font_size_override("font_size", 12)
	stats.add_child(momentum_label)
	momentum_bar = ProgressBar.new()
	momentum_bar.min_value = 0.0
	momentum_bar.max_value = 100.0
	momentum_bar.show_percentage = false
	momentum_bar.custom_minimum_size = Vector2(280, 10)
	stats.add_child(momentum_bar)
	push_status_label = Label.new()
	push_status_label.text = "AU REPOS"
	push_status_label.add_theme_font_size_override("font_size", 13)
	stats.add_child(push_status_label)
	# Jauge de cadence, au centre bas de l'écran : la fenêtre dorée est le bon moment.
	cadence_gauge = Control.new()
	cadence_gauge.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	cadence_gauge.position = Vector2(-cadence_gauge_width * 0.5, -122.0)
	cadence_gauge.size = Vector2(cadence_gauge_width, 40.0)
	cadence_gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(cadence_gauge)
	cadence_label = Label.new()
	cadence_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cadence_label.position = Vector2(-90.0, -2.0)
	cadence_label.size = Vector2(cadence_gauge_width + 180.0, 20.0)
	cadence_label.add_theme_font_size_override("font_size", 15)
	cadence_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	cadence_label.add_theme_constant_override("outline_size", 4)
	cadence_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadence_gauge.add_child(cadence_label)
	var cadence_back := ColorRect.new()
	cadence_back.color = Color(0.04, 0.05, 0.06, 0.72)
	cadence_back.position = Vector2(0.0, 24.0)
	cadence_back.size = Vector2(cadence_gauge_width, 10.0)
	cadence_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadence_gauge.add_child(cadence_back)
	cadence_window_rect = ColorRect.new()
	cadence_window_rect.position = Vector2(0.0, 24.0)
	cadence_window_rect.size = Vector2(10.0, 10.0)
	cadence_window_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadence_gauge.add_child(cadence_window_rect)
	cadence_needle = ColorRect.new()
	cadence_needle.color = Color(1, 1, 1, 0.95)
	cadence_needle.position = Vector2(0.0, 20.0)
	cadence_needle.size = Vector2(4.0, 18.0)
	cadence_needle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cadence_gauge.add_child(cadence_needle)
	heroic_burst_button = Button.new()
	heroic_burst_button.custom_minimum_size = Vector2(280, 38)
	heroic_burst_button.pressed.connect(_activate_heroic_burst)
	stats.add_child(heroic_burst_button)
	var fragment_label := Label.new()
	fragment_label.text = "Progression vers le prochain éclat"
	fragment_label.add_theme_font_size_override("font_size", 12)
	stats.add_child(fragment_label)
	fragment_bar = ProgressBar.new()
	fragment_bar.min_value = 0.0
	fragment_bar.max_value = 100.0
	fragment_bar.show_percentage = false
	fragment_bar.custom_minimum_size = Vector2(280, 12)
	stats.add_child(fragment_bar)
	biome_label = Label.new()
	biome_label.add_theme_font_size_override("font_size", 12)
	stats.add_child(biome_label)
	biome_effect_label = Label.new()
	biome_effect_label.add_theme_font_size_override("font_size", 11)
	biome_effect_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	biome_effect_label.custom_minimum_size = Vector2(280, 28)
	stats.add_child(biome_effect_label)
	biome_bar = ProgressBar.new()
	biome_bar.min_value = 0.0
	biome_bar.max_value = 100.0
	biome_bar.show_percentage = false
	biome_bar.custom_minimum_size = Vector2(280, 9)
	stats.add_child(biome_bar)
	var hint_panel := PanelContainer.new()
	hint_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint_panel.offset_left = 18.0
	hint_panel.offset_top = -42.0
	hint_panel.offset_right = -18.0
	hint_panel.offset_bottom = -10.0
	hint_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_root.add_child(hint_panel)
	controls_hint_panel = hint_panel
	var hint := Label.new()
	hint.text = "Z (TENIR) : POUSSER   ·   S : RETENIR   ·   Q/D : DIRIGER   ·   E : HÉROÏQUE   ·   K : COMPÉTENCES   ·   TAB : PROGRESSION   ·   I : REGISTRE   ·   CLIC DROIT : ORBITE   ·   MOLETTE : ZOOM   ·   R : RECENTRER   ·   F3 : FPS   ·   ÉCHAP : PAUSE"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 10)
	hint.add_theme_color_override("font_color", Color("f0dfc2"))
	hint_panel.add_child(hint)
	performance_label = Label.new()
	performance_label.position = Vector2(18, 18)
	performance_label.add_theme_font_size_override("font_size", 12)
	performance_label.add_theme_color_override("font_color", Color("d6e0e9"))
	performance_label.visible = false
	ui_root.add_child(performance_label)
	pause_button = Button.new()
	pause_button.text = "PAUSE"
	pause_button.position = Vector2(-118, 18)
	pause_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	pause_button.custom_minimum_size = Vector2(100, 38)
	pause_button.pressed.connect(_toggle_pause)
	ui_root.add_child(pause_button)
	var upgrades := PanelContainer.new()
	# Colonne de droite, sous le panneau des serments : le panneau de gauche
	# (statistiques) grandit avec le HUD qui se dévoile et ne doit plus être recouvert.
	upgrades.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	upgrades.offset_left = -342.0
	upgrades.offset_right = -18.0
	upgrades.offset_top = 250.0
	upgrades.offset_bottom = 840.0
	upgrades.custom_minimum_size = Vector2(310, 350)
	ui_root.add_child(upgrades)
	progression_tab = Button.new()
	progression_tab.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	progression_tab.offset_left = -190.0
	progression_tab.offset_right = -18.0
	progression_tab.offset_top = 210.0
	progression_tab.offset_bottom = 242.0
	progression_tab.add_theme_font_size_override("font_size", 11)
	progression_tab.pressed.connect(_toggle_progression_panel)
	ui_root.add_child(progression_tab)
	var upgrade_scroll := ScrollContainer.new()
	upgrade_scroll.custom_minimum_size = Vector2(300, 560)
	upgrade_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	upgrades.add_child(upgrade_scroll)
	upgrade_panel = VBoxContainer.new()
	upgrade_panel.add_theme_constant_override("separation", 7)
	upgrade_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	upgrade_scroll.add_child(upgrade_panel)
	var heading := Label.new()
	heading.text = "PROGRESSION"
	heading.add_theme_font_size_override("font_size", 17)
	heading.add_theme_color_override("font_color", Color("f2d5a0"))
	upgrade_panel.add_child(heading)
	var open_tree_button := Button.new()
	open_tree_button.text = "OUVRIR L’ARBRE DE COMPÉTENCES"
	open_tree_button.custom_minimum_size = Vector2(292, 52)
	open_tree_button.add_theme_font_size_override("font_size", 13)
	open_tree_button.pressed.connect(_toggle_skill_tree)
	upgrade_panel.add_child(open_tree_button)
	var tree_hint := Label.new()
	tree_hint.text = "Arbre de la Révolte (%d compétences) et Forge · touche K" % Progression.NODES.size()
	tree_hint.add_theme_font_size_override("font_size", 11)
	upgrade_panel.add_child(tree_hint)
	var purchase_mode_row := HBoxContainer.new()
	purchase_mode_row.add_theme_constant_override("separation", 6)
	var purchase_mode_title := Label.new()
	purchase_mode_title.text = "ACHAT"
	purchase_mode_title.add_theme_font_size_override("font_size", 11)
	purchase_mode_row.add_child(purchase_mode_title)
	purchase_mode_buttons.clear()
	for mode_data in [{"key":"one", "label":"x1"}, {"key":"five", "label":"x5"}, {"key":"max", "label":"MAX"}]:
		var mode_button := Button.new()
		mode_button.text = str(mode_data.label)
		mode_button.toggle_mode = true
		mode_button.custom_minimum_size = Vector2(64, 32)
		mode_button.pressed.connect(_set_upgrade_purchase_mode.bind(str(mode_data.key)))
		purchase_mode_buttons[str(mode_data.key)] = mode_button
		purchase_mode_row.add_child(mode_button)
	upgrade_panel.add_child(purchase_mode_row)
	for quick_key in ["obstination", "arms", "rest", "priere", "atelier", "machinerie"]:
		_add_upgrade_button(quick_key, "")
	for quick_construction in ["quick_cale", "quick_altar"]:
		var quick_button := Button.new()
		quick_button.custom_minimum_size = Vector2(280, 52)
		quick_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		quick_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		quick_button.add_theme_font_size_override("font_size", 11)
		quick_button.pressed.connect(_construction_action.bind(quick_construction))
		upgrade_panel.add_child(quick_button)
		construction_button_refs[quick_construction] = quick_button
	var exchange_heading := Label.new()
	exchange_heading.text = "AUTEL D’ÉCHANGE — débloqué à 3 000 m"
	exchange_heading.add_theme_font_size_override("font_size", 14)
	upgrade_panel.add_child(exchange_heading)
	conversion_status_label = Label.new()
	conversion_status_label.add_theme_font_size_override("font_size", 11)
	conversion_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	upgrade_panel.add_child(conversion_status_label)
	conversion_effort_button = Button.new()
	conversion_effort_button.text = "300 Foi → 20 savoir"
	conversion_effort_button.pressed.connect(_exchange_effort_to_knowledge)
	upgrade_panel.add_child(conversion_effort_button)
	conversion_knowledge_button = Button.new()
	conversion_knowledge_button.text = "60 savoir → 15 éclats"
	conversion_knowledge_button.pressed.connect(_exchange_knowledge_to_fragments)
	upgrade_panel.add_child(conversion_knowledge_button)
	conversion_fragments_button = Button.new()
	conversion_fragments_button.text = "30 éclats → 250 Foi"
	conversion_fragments_button.pressed.connect(_exchange_fragments_to_effort)
	upgrade_panel.add_child(conversion_fragments_button)
	_build_skill_tree(ui_root)
	prestige_button = Button.new()
	prestige_button.text = "Offrande"
	prestige_button.pressed.connect(_perform_prestige)
	prestige_button.visible = false
	upgrade_panel.add_child(prestige_button)
	event_panel = PanelContainer.new()
	# V15.63 : jamais caché sous la Pause (événement d'Athéna au retour d'une longue absence).
	event_panel.z_index = 22
	event_panel.visible = false
	event_panel.set_anchors_preset(Control.PRESET_CENTER)
	event_panel.position = Vector2(-260, -125)
	event_panel.custom_minimum_size = Vector2(560, 300)
	ui_root.add_child(event_panel)
	var event_box := VBoxContainer.new()
	event_panel.add_child(event_box)
	event_title = Label.new()
	event_title.add_theme_font_size_override("font_size", 21)
	event_box.add_child(event_title)
	event_text = Label.new()
	event_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	event_box.add_child(event_text)
	event_buttons = HBoxContainer.new()
	event_box.add_child(event_buttons)
	pause_panel = PanelContainer.new()
	pause_panel.visible = false
	pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	pause_panel.position = Vector2(-190, -125)
	pause_panel.custom_minimum_size = Vector2(380, 250)
	pause_panel.z_index = 20
	ui_root.add_child(pause_panel)
	var pause_box := VBoxContainer.new()
	pause_panel.add_child(pause_box)
	var pause_title := Label.new()
	pause_title.text = "PAUSE — LE ROCHER ATTEND"
	pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_title.add_theme_font_size_override("font_size", 20)
	pause_box.add_child(pause_title)
	pause_status_label = Label.new()
	pause_status_label.text = "La progression est suspendue."
	pause_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_box.add_child(pause_status_label)
	var resume_button := Button.new()
	resume_button.text = "Reprendre la montée"
	resume_button.pressed.connect(_toggle_pause)
	pause_box.add_child(resume_button)
	var save_button := Button.new()
	save_button.text = "Sauvegarder maintenant"
	save_button.pressed.connect(_save_from_pause)
	pause_box.add_child(save_button)
	var settings_button := Button.new()
	settings_button.text = "Paramètres"
	settings_button.pressed.connect(_toggle_settings)
	pause_box.add_child(settings_button)

	settings_panel = PanelContainer.new()
	settings_panel.visible = false
	settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	settings_panel.position = Vector2(-210, -155)
	settings_panel.custom_minimum_size = Vector2(420, 360)
	settings_panel.z_index = 25
	ui_root.add_child(settings_panel)
	var settings_box := VBoxContainer.new()
	settings_panel.add_child(settings_box)
	var settings_heading := Label.new()
	settings_heading.text = "PARAMÈTRES"
	settings_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	settings_heading.add_theme_font_size_override("font_size", 21)
	settings_box.add_child(settings_heading)
	settings_status_label = Label.new()
	settings_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	settings_box.add_child(settings_status_label)
	var quality_label := Label.new()
	quality_label.text = "Qualité graphique"
	settings_box.add_child(quality_label)
	settings_quality_option = OptionButton.new()
	settings_quality_option.add_item("Faible — performances", 0)
	settings_quality_option.add_item("Équilibrée", 1)
	settings_quality_option.add_item("Élevée — détails", 2)
	settings_quality_option.item_selected.connect(_set_quality_preset)
	settings_box.add_child(settings_quality_option)
	settings_shadows_button = Button.new()
	settings_shadows_button.pressed.connect(_toggle_shadows)
	settings_box.add_child(settings_shadows_button)
	settings_fullscreen_button = Button.new()
	settings_fullscreen_button.pressed.connect(_toggle_fullscreen)
	settings_box.add_child(settings_fullscreen_button)
	settings_audio_button = Button.new()
	settings_audio_button.pressed.connect(_cycle_audio_volume)
	settings_box.add_child(settings_audio_button)
	var close_settings_button := Button.new()
	close_settings_button.text = "Retour à la pause"
	close_settings_button.pressed.connect(_toggle_settings)
	settings_box.add_child(close_settings_button)
	_refresh_settings_ui()

	tutorial_panel = PanelContainer.new()
	tutorial_panel.visible = false
	# Centré quelle que soit la hauteur du texte : le bouton reste toujours à l'écran.
	tutorial_panel.set_anchors_preset(Control.PRESET_CENTER)
	tutorial_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tutorial_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	tutorial_panel.custom_minimum_size = Vector2(720, 0)
	tutorial_panel.z_index = 40
	ui_root.add_child(tutorial_panel)
	var tutorial_box := VBoxContainer.new()
	tutorial_panel.add_child(tutorial_box)
	var tutorial_title := Label.new()
	tutorial_title.text = "SISYPHE — PREMIERS PAS"
	tutorial_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tutorial_title.add_theme_font_size_override("font_size", 22)
	tutorial_box.add_child(tutorial_title)
	var tutorial_copy := Label.new()
	tutorial_copy.text = "TROIS VERBES\n\nPOUSSER — tiens Z (ou ↑, Espace, clic) : Sisyphe pousse, pas après pas. Plus tu tiens, plus la série monte ; à ×10, tu gagnes une POUSSÉE HÉROÏQUE : lâche-la avec E quand tu veux, elle traverse les éboulis. S (ou ↓) retient le rocher et te laisse souffler.\n\nDIRIGER — Q/D (ou ←/→). Évite les ÉBOULIS, prends les OFFRANDES. Suis l’ornière de tes montées : sous ton record, elle porte le rocher.\n\nRÉPONDRE — au sommet, les dieux font choir le rocher : tout est à refaire. Frappe Z ou ESPACE à chaque rebond : c’est le CRI DE RÉVOLTE. En redescendant, traverse une STÈLE pour prononcer un vœu (le centre : aucun vœu).\n\nLe reste se dévoile en jouant : la FOI paie l’arbre et la Forge (K), la RÉVOLTE brise les Fatalités des dieux, le Registre (I) garde tout, jusqu’aux Chants de Corinthe.\n\nCaméra : clic droit + glisser, molette, R pour recentrer. F3 : FPS · Échap : pause."
	tutorial_copy.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tutorial_copy.custom_minimum_size = Vector2(680, 0)
	tutorial_box.add_child(tutorial_copy)
	var tutorial_button := Button.new()
	tutorial_button.text = "Compris — commencer l’ascension"
	tutorial_button.custom_minimum_size = Vector2(0, 42)
	tutorial_button.pressed.connect(_dismiss_tutorial)
	tutorial_box.add_child(tutorial_button)

	chronicle_button = Button.new()
	chronicle_button.text = "CHRONIQUES"
	chronicle_button.position = Vector2(-230, 18)
	chronicle_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	chronicle_button.custom_minimum_size = Vector2(100, 38)
	chronicle_button.pressed.connect(_toggle_chronicle)
	ui_root.add_child(chronicle_button)

	chronicle_panel = PanelContainer.new()
	chronicle_panel.visible = false
	chronicle_panel.set_anchors_preset(Control.PRESET_CENTER)
	chronicle_panel.position = Vector2(-330, -230)
	chronicle_panel.custom_minimum_size = Vector2(660, 460)
	chronicle_panel.z_index = 30
	ui_root.add_child(chronicle_panel)
	var chronicle_box := VBoxContainer.new()
	chronicle_panel.add_child(chronicle_box)
	var chronicle_heading := Label.new()
	chronicle_heading.text = "CHRONIQUES DE L’ASCENSION"
	chronicle_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chronicle_heading.add_theme_font_size_override("font_size", 21)
	chronicle_box.add_child(chronicle_heading)
	chronicle_text = Label.new()
	chronicle_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	chronicle_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chronicle_text.text = "Aucune chronique pour le moment. Les choix des dieux apparaîtront ici."
	var chronicle_scroll := ScrollContainer.new()
	chronicle_scroll.custom_minimum_size = Vector2(630, 350)
	chronicle_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chronicle_scroll.add_child(chronicle_text)
	chronicle_box.add_child(chronicle_scroll)
	var close_chronicle := Button.new()
	close_chronicle.text = "Fermer les chroniques"
	close_chronicle.pressed.connect(_toggle_chronicle)
	chronicle_box.add_child(close_chronicle)
	# Interface qui se dévoile, chiffres de Foi, Registre et Chronique (hud_reveal.gd).
	hud_reveal = HudReveal.new()
	hud_reveal.name = "HudReveal"
	add_child(hud_reveal)
	hud_reveal.setup(self, ui_root)
	# Présages, vœux, exploits et course contre l'ombre (ascent_rites.gd, V15.32).
	rites = AscentRites.new()
	rites.name = "AscentRites"
	add_child(rites)
	rites.setup(self, ui_root)
	# Direction du rocher, éboulis et offrandes (path_hazards.gd, V15.33).
	hazards = PathHazards.new()
	hazards.name = "PathHazards"
	add_child(hazards)
	hazards.setup(self)
	# Cri de Révolte pendant la chute (revolt_cry.gd, V15.40).
	cry = RevoltCry.new()
	cry.name = "RevoltCry"
	add_child(cry)
	cry.setup(self)
	# « Pendant ton absence » (absence_panel.gd, V15.61).
	absence = AbsencePanel.new()
	absence.name = "AbsencePanel"
	add_child(absence)
	absence.setup(self, ui_root)
	# Stèles des vœux sur la redescente (vow_steles.gd, V15.46).
	steles = VowSteles.new()
	steles.name = "VowSteles"
	add_child(steles)
	steles.setup(self)
	# Langage des dieux et nuit de la chute, aube de la reprise (divine_light.gd, V15.47).
	divine_light = DivineLight.new()
	divine_light.name = "DivineLight"
	add_child(divine_light)
	divine_light.setup(self, ui_root)
	# Titres en Cinzel sur frise, bandeaux des dieux, plaques sous le texte posé sur la 3D.
	HelladeUI.skin(ui_root, self)

func _specialization_name() -> String:
	var names := {"": "Aucune — choix disponible à 500 m", "champion":"Champion", "engineer":"Ingénieur", "chronicler":"Chroniqueur", "oracle":"Élu des dieux"}
	return str(names.get(specialization, "Aucune"))

func _specialization_trial_status() -> String:
	match specialization:
		"champion":
			return "ÉPREUVE DU CHAMPION — 3 000 m et 120 s de poussée active · +2 faveurs"
		"engineer":
			var levels := _engineering_levels()
			return "ÉPREUVE DE L’INGÉNIEUR — 3 000 m et 8 niveaux d’infrastructure · %d/8 · +2 faveurs" % mini(levels, 8)
		"chronicler":
			return "ÉPREUVE DU CHRONIQUEUR — 3 000 m, 250 savoir détenu et 2 niveaux de scribe · +2 faveurs"
		"oracle":
			var blessings := int(divine_blessings["zeus"]) + int(divine_blessings["athena"]) + int(divine_blessings["hephaestus"])
			return "ÉPREUVE DE L’ORACLE — 3 000 m et 3 bénédictions divines · %d/3 · +2 faveurs" % mini(blessings, 3)
		_:
			return "ÉPREUVES DE SPÉCIALISATION — choisis une voie à 500 m pour révéler ton objectif de prestige."

func _specialization_trial_completed() -> bool:
	if distance_m < 3000.0:
		return false
	match specialization:
		"champion":
			return lifetime_active_push_seconds >= 120.0
		"engineer":
			return _engineering_levels() >= 8
		"chronicler":
			return knowledge >= 250.0 and int(upgrade_levels["scribe"]) >= 2
		"oracle":
			return int(divine_blessings["zeus"]) + int(divine_blessings["athena"]) + int(divine_blessings["hephaestus"]) >= 3
	return false

func _choose_specialization(key: String) -> void:
	if specialization != "" or distance_m < 500.0 or game_paused:
		return
	if not ["champion", "engineer", "chronicler", "oracle"].has(key):
		return
	specialization = key
	var names := {"champion":"Champion", "engineer":"Ingénieur", "chronicler":"Chroniqueur", "oracle":"Élu des dieux"}
	chronicle_entries.append("%.0f m — Spécialisation choisie : %s." % [distance_m, names[key]])
	_play_sfx(event_sfx)
	_update_ui()
	_save_game()

func _buy_specialization_mastery() -> void:
	if specialization == "" or specialization_mastery or distance_m < 1000.0 or game_paused:
		return
	var affordable := false
	match specialization:
		"champion", "chronicler":
			affordable = knowledge >= 60.0
			if affordable:
				knowledge -= 60.0
		"engineer":
			affordable = stone_fragments >= 18
			if affordable:
				stone_fragments -= 18
		"oracle":
			affordable = divine_favor - divine_favor_spent >= 4
			if affordable:
				divine_favor_spent += 4
	if not affordable:
		return
	specialization_mastery = true
	var names := {"champion":"Volonté de fer", "engineer":"Réseau mécanique", "chronicler":"Mémoire vivante", "oracle":"Résonance divine"}
	chronicle_entries.append("%.0f m — Maîtrise acquise : %s." % [distance_m, names[specialization]])
	_play_sfx(prestige_sfx)
	_update_ui()
	_save_game()

func _biome_index() -> int:
	return clampi(int(distance_m / 500.0), 0, 3)

func _biome_active_multiplier() -> float:
	match _biome_index():
		1: return 0.92
		2: return 1.15
	return 1.0

func _biome_passive_multiplier() -> float:
	return 1.12 if _biome_index() == 3 else 1.0

func _biome_knowledge_multiplier() -> float:
	match _biome_index():
		2: return 0.90
		3: return 1.25
	return 1.0

func _biome_recovery_multiplier() -> float:
	match _biome_index():
		1: return 1.25
		3: return 0.90
	return 1.0

func _biome_stamina_cost_multiplier() -> float:
	return 1.20 if _biome_index() == 2 else 1.0

func _biome_effect_description() -> String:
	match _biome_index():
		1: return "EFFET : récupération +25 % · poussée active −8 %"
		2: return "EFFET : poussée active +15 % · coût endurance +20 % · savoir −10 %"
		3: return "EFFET : force passive +12 % · savoir +25 % · récupération −10 %"
	return "EFFET : terrain stable — aucun modificateur"

func _divine_pact_resonance() -> bool:
	match divine_pact:
		"zeus": return specialization == "champion" or automation_doctrine == "traction"
		"athena": return specialization == "chronicler" or automation_doctrine == "archive"
		"hephaestus": return specialization == "engineer" or automation_doctrine == "cooperative"
	return false

func _divine_pact_resonance_name() -> String:
	if not _divine_pact_resonance():
		return "Aucune résonance : choisis la spécialisation ou la doctrine accordée au pacte."
	match divine_pact:
		"zeus": return "RÉSONANCE DE ZEUS — Champion / Traction : +8 % actif et contrepartie d’endurance réduite."
		"athena": return "RÉSONANCE D’ATHÉNA — Chroniqueur / Archivistes : +15 % de savoir supplémentaire."
		"hephaestus": return "RÉSONANCE D’HÉPHAÏSTOS — Ingénieur / Coopérative : +12 % passif et récupération moins pénalisée."
	return ""

func _active_force_multiplier() -> float:
	var result := _biome_active_multiplier()
	result *= Fates.weight_multiplier(fate_ranks, int(distance_m / 500.0))
	result *= 1.0 + float(ascension_legacy["champion"]) * 0.025 + float(ascension_legacy["oracle"]) * 0.01
	if specialization == "champion":
		result *= 1.20
	elif specialization == "oracle":
		result *= 1.10
		if specialization_mastery:
			result *= 1.12
	if int(upgrade_levels["arms"]) >= 3 and int(upgrade_levels["atelier"]) >= 2:
		result *= 1.12
	if int(upgrade_levels["rest"]) >= 2 and int(divine_blessings["zeus"]) >= 1:
		result *= 1.05
	if divine_pact == "zeus":
		result *= 1.18
		if _divine_pact_resonance():
			result *= 1.08
	elif divine_pact == "athena":
		result *= 0.92
	result *= 1.0 + float(divine_relics["laurel"]) * 0.02
	result *= 1.0 + float(pantheon_devotion["zeus"]) * 0.005
	if apotheosis_claimed: result *= 1.05
	return result

func _passive_force_multiplier() -> float:
	var result := _biome_passive_multiplier()
	result *= Progression.passive_force_multiplier(upgrade_levels)
	result *= Fates.weight_multiplier(fate_ranks, int(distance_m / 500.0))
	result *= 1.0 + float(ascension_legacy["engineer"]) * 0.025 + float(ascension_legacy["oracle"]) * 0.01
	if specialization == "engineer":
		result *= 1.20
		if specialization_mastery and int(upgrade_levels["atelier"]) >= 1 and int(upgrade_levels["machinerie"]) >= 1:
			result *= 1.20
	elif specialization == "oracle":
		result *= 1.10
		if specialization_mastery:
			result *= 1.12
	if int(upgrade_levels["machinerie"]) >= 2 and int(upgrade_levels["atelier"]) >= 1:
		result *= 1.15
	if int(upgrade_levels["machinerie"]) >= 1 and int(divine_blessings["hephaestus"]) >= 1:
		result *= 1.12
	if int(upgrade_levels["arms"]) >= 3 and int(upgrade_levels["atelier"]) >= 2:
		result *= 1.08
	match automation_doctrine:
		"traction": result *= 1.28
		"cooperative": result *= 1.18
	if divine_pact == "hephaestus":
		result *= 1.20
		if _divine_pact_resonance():
			result *= 1.12
	result *= 1.0 + float(divine_relics["hourglass"]) * 0.02
	result *= 1.0 + float(pantheon_devotion["hephaestus"]) * 0.005
	if apotheosis_claimed: result *= 1.05
	return result

func _knowledge_multiplier() -> float:
	var result := _biome_knowledge_multiplier()
	result *= 1.0 + float(ascension_legacy["chronicler"]) * 0.025 + float(ascension_legacy["oracle"]) * 0.01
	if specialization == "chronicler":
		result *= 1.25
		if specialization_mastery:
			result *= 1.20
	elif specialization == "oracle":
		result *= 1.10
		if specialization_mastery:
			result *= 1.12
	if int(upgrade_levels["atelier"]) >= 1 and int(upgrade_levels["scribe"]) >= 1:
		result *= 1.25
	if int(upgrade_levels["scribe"]) >= 2 and int(divine_blessings["athena"]) >= 1:
		result *= 1.20
	if automation_doctrine == "archive":
		result *= 1.30
	if divine_pact == "athena":
		result *= 1.25
		if _divine_pact_resonance():
			result *= 1.15
	result *= 1.0 + float(divine_relics["tablet"]) * 0.02
	result *= 1.0 + float(pantheon_devotion["athena"]) * 0.005
	if apotheosis_claimed: result *= 1.05
	return result

func _recovery_multiplier() -> float:
	var result := _biome_recovery_multiplier()
	result *= 1.0 + float(ascension_legacy["champion"]) * 0.015
	if specialization == "champion":
		result *= 1.15
	if int(upgrade_levels["rest"]) >= 2 and int(divine_blessings["zeus"]) >= 1:
		result *= 1.10
	if automation_doctrine == "cooperative":
		result *= 1.15
	if divine_pact == "hephaestus":
		result *= 0.95 if _divine_pact_resonance() else 0.90
	return result

func _active_synergy_names() -> Array[String]:
	var names: Array[String] = []
	if _divine_pact_resonance():
		names.append(_divine_pact_resonance_name())
	if int(upgrade_levels["arms"]) >= 3 and int(upgrade_levels["atelier"]) >= 2:
		names.append("Levier parfait : +12 % actif / +8 % passif")
	if int(upgrade_levels["machinerie"]) >= 2 and int(upgrade_levels["atelier"]) >= 1:
		names.append("Atelier vivant : +15 % passif")
	if int(upgrade_levels["atelier"]) >= 1 and int(upgrade_levels["scribe"]) >= 1:
		names.append("Transmission : +25 % savoir")
	if int(upgrade_levels["scribe"]) >= 2 and int(divine_blessings["athena"]) >= 1:
		names.append("Oracle d’Athéna : +20 % savoir")
	if int(upgrade_levels["rest"]) >= 2 and int(divine_blessings["zeus"]) >= 1:
		names.append("Ferveur électrique : +5 % actif / +10 % récupération")
	if int(upgrade_levels["machinerie"]) >= 1 and int(divine_blessings["hephaestus"]) >= 1:
		names.append("Forge divine : +12 % passif")
	return names

func _build_skill_tree(layer: Control) -> void:
	skill_tree_panel = PanelContainer.new()
	skill_tree_panel.visible = false
	skill_tree_panel.set_anchors_preset(Control.PRESET_CENTER)
	skill_tree_panel.position = Vector2(-560, -365)
	skill_tree_panel.custom_minimum_size = Vector2(1120, 730)
	skill_tree_panel.z_index = 25
	layer.add_child(skill_tree_panel)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	skill_tree_panel.add_child(scroll)
	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(root)
	var title := Label.new()
	title.text = "ARBRE DE LA RÉVOLTE — chaque rang est arraché aux dieux"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 21)
	root.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "Les dieux ont décrété que le rocher retomberait toujours. Chaque mètre gagné contre eux nourrit ta Foi : dépense-la pour pousser plus fort, plus loin, plus longtemps."
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	subtitle.add_theme_font_size_override("font_size", 12)
	root.add_child(subtitle)
	var trunk_row := HBoxContainer.new()
	trunk_row.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(trunk_row)
	var trunk_button := _make_tree_node_button("obstination")
	trunk_button.custom_minimum_size = Vector2(420, 120)
	trunk_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	trunk_row.add_child(trunk_button)
	var defi_button := _make_tree_node_button("defi")
	defi_button.custom_minimum_size = Vector2(300, 120)
	defi_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	trunk_row.add_child(defi_button)
	var trunk_link := Label.new()
	trunk_link.text = "╱            │            ╲"
	trunk_link.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	trunk_link.add_theme_color_override("font_color", Color("b0814f"))
	root.add_child(trunk_link)
	var branches := HBoxContainer.new()
	branches.size_flags_vertical = Control.SIZE_EXPAND_FILL
	branches.add_theme_constant_override("separation", 12)
	root.add_child(branches)
	for branch in Progression.BRANCHES:
		if str(branch.key) == "trunk":
			continue
		_add_revolt_branch(branches, branch)
	var forge_heading := Label.new()
	forge_heading.text = "LA FORGE — des outils pour défier la pente · éclats + Foi"
	forge_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	forge_heading.add_theme_font_size_override("font_size", 16)
	forge_heading.add_theme_color_override("font_color", Color("e8a25c"))
	root.add_child(forge_heading)
	var forge_row := HBoxContainer.new()
	forge_row.add_theme_constant_override("separation", 8)
	root.add_child(forge_row)
	for slot in Forge.SLOTS.keys():
		# Un outil, deux variantes : chaque bouton forge le palier suivant dans sa variante.
		var slot_column := VBoxContainer.new()
		slot_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot_column.add_theme_constant_override("separation", 3)
		forge_row.add_child(slot_column)
		for variant in ["a", "b"]:
			var forge_button := Button.new()
			forge_button.custom_minimum_size = Vector2(0, 74)
			forge_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			forge_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			forge_button.add_theme_font_size_override("font_size", 10)
			forge_button.pressed.connect(_forge_tool.bind(str(slot), variant))
			slot_column.add_child(forge_button)
			forge_button_refs["%s:%s" % [slot, variant]] = forge_button
	var mountain_heading := Label.new()
	mountain_heading.text = "LA MONTAGNE AMÉNAGÉE — ce que tu bâtis résiste aux chutes"
	mountain_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mountain_heading.add_theme_font_size_override("font_size", 16)
	mountain_heading.add_theme_color_override("font_color", Color("e8a25c"))
	root.add_child(mountain_heading)
	var mountain_row := HBoxContainer.new()
	mountain_row.add_theme_constant_override("separation", 8)
	root.add_child(mountain_row)
	for construction_key in ["cale", "marches", "altar", "reserve"]:
		var construction_button := Button.new()
		construction_button.custom_minimum_size = Vector2(0, 76)
		construction_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		construction_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		construction_button.add_theme_font_size_override("font_size", 11)
		construction_button.pressed.connect(_construction_action.bind(construction_key))
		mountain_row.add_child(construction_button)
		construction_button_refs[construction_key] = construction_button
	var amulet_heading := Label.new()
	amulet_heading.text = "AMULETTE — une seule portée à la fois"
	amulet_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	amulet_heading.add_theme_color_override("font_color", Color("e0c18f"))
	root.add_child(amulet_heading)
	var amulet_row := HBoxContainer.new()
	amulet_row.add_theme_constant_override("separation", 8)
	root.add_child(amulet_row)
	for amulet_key in Forge.AMULETS.keys():
		var amulet_button := Button.new()
		amulet_button.custom_minimum_size = Vector2(0, 66)
		amulet_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		amulet_button.add_theme_font_size_override("font_size", 11)
		amulet_button.pressed.connect(_choose_amulet.bind(str(amulet_key)))
		amulet_row.add_child(amulet_button)
		amulet_button_refs[str(amulet_key)] = amulet_button
	var fates_heading := Label.new()
	fates_heading.text = "LES FATALITÉS — ce que les dieux ont décrété · brise-les avec la Révolte"
	fates_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fates_heading.add_theme_font_size_override("font_size", 16)
	fates_heading.add_theme_color_override("font_color", Color("e07a5c"))
	root.add_child(fates_heading)
	var fates_row := HBoxContainer.new()
	fates_row.add_theme_constant_override("separation", 8)
	root.add_child(fates_row)
	for god in Fates.GODS.keys():
		var fate_button := Button.new()
		fate_button.custom_minimum_size = Vector2(0, 150)
		fate_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fate_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fate_button.add_theme_font_size_override("font_size", 11)
		fate_button.add_theme_stylebox_override("normal", _ui_button_style(Color(0.22, 0.07, 0.05, 0.95), Color("a3442f")))
		fate_button.pressed.connect(_break_fate.bind(str(god)))
		fates_row.add_child(fate_button)
		fate_button_refs[str(god)] = fate_button
	fates_status_label = Label.new()
	fates_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fates_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	fates_status_label.add_theme_color_override("font_color", Color("f0b49a"))
	root.add_child(fates_status_label)
	# Anciens systèmes (panthéon, spécialisations, pactes, reliques, doctrines) :
	# leurs effets déjà acquis restent actifs, mais ils ne sont plus proposés.
	var legacy_box := VBoxContainer.new()
	legacy_box.visible = false
	root.add_child(legacy_box)
	var pantheon_row := HBoxContainer.new()
	pantheon_row.add_theme_constant_override("separation", 12)
	legacy_box.add_child(pantheon_row)
	_add_skill_branch(pantheon_row, "PANTHÉON — ce que les dieux concèdent encore", "Faveur divine. Ces dons deviendront des Fatalités à briser.", [
		{"key":"divine_zeus", "name":"Foudre de Zeus", "icon":"ϟ", "detail":"+0,45 force active / niveau"},
		{"key":"divine_athena", "name":"Sagesse d’Athéna", "icon":"✦", "detail":"+0,05 savoir / seconde"},
		{"key":"divine_hephaestus", "name":"Forge d’Héphaïstos", "icon":"⚒", "detail":"+0,20 force passive / niveau"}
	])
	var specialization_heading := Label.new()
	specialization_heading.text = "CHOISIS TA SPÉCIALISATION — déblocage à 500 m, un choix par ascension"
	specialization_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	specialization_heading.add_theme_color_override("font_color", Color("e0c18f"))
	legacy_box.add_child(specialization_heading)
	var specialization_row := HBoxContainer.new()
	specialization_row.add_theme_constant_override("separation", 6)
	legacy_box.add_child(specialization_row)
	var specialization_data := [
		{"key":"champion", "name":"CHAMPION", "detail":"+20 % poussée · +15 % récupération"},
		{"key":"engineer", "name":"INGÉNIEUR", "detail":"+20 % force automatique"},
		{"key":"chronicler", "name":"CHRONIQUEUR", "detail":"+25 % production de savoir"},
		{"key":"oracle", "name":"ÉLU DES DIEUX", "detail":"+10 % force et savoir"}
	]
	for choice in specialization_data:
		var choice_button := Button.new()
		choice_button.text = "%s\n%s" % [choice.name, choice.detail]
		choice_button.custom_minimum_size = Vector2(0, 62)
		choice_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		choice_button.pressed.connect(_choose_specialization.bind(str(choice.key)))
		specialization_row.add_child(choice_button)
		specialization_button_refs[str(choice.key)] = choice_button
	legacy_status_label = Label.new()
	legacy_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	legacy_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	legacy_status_label.add_theme_color_override("font_color", Color("c9b58e"))
	legacy_box.add_child(legacy_status_label)
	pantheon_devotion_label = Label.new()
	pantheon_devotion_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pantheon_devotion_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pantheon_devotion_label.add_theme_color_override("font_color", Color("e0c18f"))
	legacy_box.add_child(pantheon_devotion_label)
	apotheosis_status_label = Label.new()
	apotheosis_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	apotheosis_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	apotheosis_status_label.add_theme_color_override("font_color", Color("f0d7a1"))
	legacy_box.add_child(apotheosis_status_label)
	specialization_trial_label = Label.new()
	specialization_trial_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	specialization_trial_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	specialization_trial_label.add_theme_color_override("font_color", Color("e2c58d"))
	legacy_box.add_child(specialization_trial_label)
	ascension_history_label = Label.new()
	ascension_history_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	ascension_history_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ascension_history_label.add_theme_color_override("font_color", Color("b9aa91"))
	root.add_child(ascension_history_label)
	specialization_mastery_button = Button.new()
	specialization_mastery_button.custom_minimum_size = Vector2(0, 58)
	specialization_mastery_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	specialization_mastery_button.pressed.connect(_buy_specialization_mastery)
	legacy_box.add_child(specialization_mastery_button)
	var pact_heading := Label.new()
	pact_heading.text = "PACTE DIVIN — après le premier prestige · un pacte par ascension · coût : 3 faveurs"
	pact_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pact_heading.add_theme_color_override("font_color", Color("e0c18f"))
	legacy_box.add_child(pact_heading)
	var pact_row := HBoxContainer.new()
	pact_row.add_theme_constant_override("separation", 8)
	legacy_box.add_child(pact_row)
	for pact_key in ["zeus", "athena", "hephaestus"]:
		var pact_button := Button.new()
		pact_button.custom_minimum_size = Vector2(0, 76)
		pact_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pact_button.pressed.connect(_choose_divine_pact.bind(pact_key))
		pact_row.add_child(pact_button)
		divine_pact_buttons[pact_key] = pact_button
	divine_pact_status = Label.new()
	divine_pact_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	divine_pact_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	legacy_box.add_child(divine_pact_status)
	var relic_heading := Label.new()
	relic_heading.text = "RELIQUES ÉTERNELLES — déblocage après le premier prestige · bonus permanents"
	relic_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	relic_heading.add_theme_color_override("font_color", Color("e0c18f"))
	legacy_box.add_child(relic_heading)
	var relic_row := HBoxContainer.new()
	relic_row.add_theme_constant_override("separation", 8)
	legacy_box.add_child(relic_row)
	for relic_key in ["laurel", "hourglass", "tablet"]:
		var relic_button := Button.new()
		relic_button.custom_minimum_size = Vector2(0, 72)
		relic_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		relic_button.pressed.connect(_buy_relic.bind(relic_key))
		relic_row.add_child(relic_button)
		relic_button_refs[relic_key] = relic_button
	divine_trial_status = Label.new()
	divine_trial_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	divine_trial_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	divine_trial_status.add_theme_font_size_override("font_size", 11)
	legacy_box.add_child(divine_trial_status)
	synergy_status = Label.new()
	synergy_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	synergy_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	synergy_status.add_theme_font_size_override("font_size", 11)
	legacy_box.add_child(synergy_status)
	var doctrine_heading := Label.new()
	doctrine_heading.text = "DOCTRINE D’AUTOMATISATION — choix unique à partir de 1 500 m"
	doctrine_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	doctrine_heading.add_theme_color_override("font_color", Color("e0c18f"))
	legacy_box.add_child(doctrine_heading)
	var doctrine_row := HBoxContainer.new()
	doctrine_row.add_theme_constant_override("separation", 8)
	legacy_box.add_child(doctrine_row)
	for doctrine_key in ["traction", "archive", "cooperative"]:
		var doctrine_button := Button.new()
		doctrine_button.custom_minimum_size = Vector2(0, 88)
		doctrine_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		doctrine_button.pressed.connect(_choose_automation_doctrine.bind(doctrine_key))
		doctrine_row.add_child(doctrine_button)
		automation_doctrine_buttons[doctrine_key] = doctrine_button
	skill_tree_status = Label.new()
	skill_tree_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	skill_tree_status.add_theme_font_size_override("font_size", 12)
	root.add_child(skill_tree_status)
	var close_button := Button.new()
	close_button.text = "FERMER L’ARBRE"
	close_button.pressed.connect(_toggle_skill_tree)
	root.add_child(close_button)

func _make_tree_node_button(key: String) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 132)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_font_size_override("font_size", 11)
	button.pressed.connect(_buy_upgrade.bind(key))
	upgrade_button_refs[key] = button
	return button

func _add_revolt_branch(parent: HBoxContainer, branch: Dictionary) -> void:
	var branch_panel := PanelContainer.new()
	branch_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	branch_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	branch_panel.add_theme_stylebox_override("panel", _ui_button_style(Color(0.17, 0.09, 0.05, 0.92), Color("8a5a32")))
	parent.add_child(branch_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	branch_panel.add_child(column)
	var heading := Label.new()
	heading.text = str(branch.title)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 16)
	heading.add_theme_color_override("font_color", Color("e8a25c"))
	column.add_child(heading)
	var detail := Label.new()
	detail.text = str(branch.detail)
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_theme_font_size_override("font_size", 11)
	detail.add_theme_color_override("font_color", Color("d9c3a0"))
	column.add_child(detail)
	var tier_rows := {}
	var tiers: Array[int] = []
	for key in Progression.node_keys_for(str(branch.key)):
		var tier := int(Progression.NODES[key].tier)
		if not tier_rows.has(tier):
			if not tiers.is_empty():
				var link := Label.new()
				link.text = "▼"
				link.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				link.add_theme_color_override("font_color", Color("b0814f"))
				column.add_child(link)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			column.add_child(row)
			tier_rows[tier] = row
			tiers.append(tier)
		(tier_rows[tier] as HBoxContainer).add_child(_make_tree_node_button(str(key)))

func _add_skill_branch(parent: HBoxContainer, branch_title: String, branch_detail: String, nodes: Array) -> void:
	var branch_panel := PanelContainer.new()
	branch_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	branch_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(branch_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	branch_panel.add_child(column)
	var heading := Label.new()
	heading.text = branch_title
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.add_theme_font_size_override("font_size", 15)
	heading.add_theme_color_override("font_color", Color("d7b27c"))
	column.add_child(heading)
	var detail := Label.new()
	detail.text = branch_detail
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.add_theme_font_size_override("font_size", 11)
	column.add_child(detail)
	for index in range(nodes.size()):
		var node: Dictionary = nodes[index]
		if index > 0:
			var connector := Label.new()
			connector.text = "│  PRÉREQUIS  │"
			connector.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			connector.add_theme_color_override("font_color", Color("9b876d"))
			connector.add_theme_font_size_override("font_size", 10)
			column.add_child(connector)
		var key := str(node.key)
		var button := Button.new()
		button.custom_minimum_size = Vector2(0, 94)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_buy_upgrade.bind(key))
		column.add_child(button)
		if key.begins_with("divine_"):
			divine_button_refs[key] = button
		else:
			upgrade_button_refs[key] = button

func _automation_doctrine_requirements(key: String) -> bool:
	match key:
		"traction":
			return int(upgrade_levels["atelier"]) >= 1 and int(upgrade_levels["machinerie"]) >= 1
		"archive":
			return int(upgrade_levels["atelier"]) >= 1 and int(upgrade_levels["scribe"]) >= 1
		"cooperative":
			return int(upgrade_levels["machinerie"]) >= 2 and int(upgrade_levels["atelier"]) >= 2
	return false

func _choose_automation_doctrine(key: String) -> void:
	if game_paused or distance_m < 1500.0 or automation_doctrine != "" or not _automation_doctrine_requirements(key):
		return
	match key:
		"traction":
			if stone_fragments < 12: return
			stone_fragments -= 12
		"archive":
			if knowledge < 80.0: return
			knowledge -= 80.0
		"cooperative":
			if stone_fragments < 18 or knowledge < 45.0: return
			stone_fragments -= 18
			knowledge -= 45.0
	if key not in ["traction", "archive", "cooperative"]:
		return
	automation_doctrine = key
	var doctrine_names := {"traction":"Chaîne de traction", "archive":"Cercle des archivistes", "cooperative":"Atelier coopératif"}
	chronicle_entries.append("%.0f m — Doctrine adoptée : %s." % [distance_m, doctrine_names[key]])
	_play_sfx(purchase_sfx)
	_update_ui()
	_save_game()

func _toggle_skill_tree() -> void:
	if not is_instance_valid(skill_tree_panel):
		return
	skill_tree_panel.visible = not skill_tree_panel.visible
	if skill_tree_panel.visible:
		_update_ui()

func _toggle_chronicle() -> void:
	if not is_instance_valid(chronicle_panel):
		return
	chronicle_panel.visible = not chronicle_panel.visible
	if chronicle_panel.visible:
		_refresh_chronicle()

func _refresh_chronicle() -> void:
	if not is_instance_valid(chronicle_text):
		return
	if chronicle_entries.is_empty():
		chronicle_text.text = "Aucune chronique pour le moment. Les choix des dieux apparaîtront ici."
		return
	var lines: Array[String] = ["Les traces de cette ascension, du premier pas au dernier serment :", ""]
	for index in range(chronicle_entries.size() - 1, -1, -1):
		lines.append("• " + chronicle_entries[index])
	chronicle_text.text = "\n".join(lines)

func _toggle_pause() -> void:
	_set_pause_state(not game_paused)

func _dismiss_tutorial() -> void:
	tutorial_seen = true
	if is_instance_valid(tutorial_panel):
		tutorial_panel.visible = false
	_save_game()

func _toggle_settings() -> void:
	if not game_paused or not is_instance_valid(settings_panel):
		return
	settings_panel.visible = not settings_panel.visible
	if is_instance_valid(pause_panel):
		pause_panel.visible = not settings_panel.visible
	_refresh_settings_ui()

func _refresh_settings_ui() -> void:
	if is_instance_valid(settings_quality_option):
		settings_quality_option.select(clampi(quality_preset, 0, 2))
	if is_instance_valid(settings_fps_option):
		var fps_values := [60, 120, 240, 0]
		settings_fps_option.select(maxi(0, fps_values.find(fps_cap)))
	if is_instance_valid(settings_shadows_button):
		settings_shadows_button.text = "Ombres : " + ("activées" if shadows_enabled and quality_preset > 0 else "désactivées")
	if is_instance_valid(settings_fullscreen_button):
		settings_fullscreen_button.text = "Affichage : " + ("plein écran" if fullscreen_enabled else "fenêtré")
	if is_instance_valid(settings_audio_button):
		var volume_labels := ["Muet", "Faible", "Normal", "Fort"]
		settings_audio_button.text = "Volume des effets : " + volume_labels[clampi(audio_volume_step, 0, 3)]
	if is_instance_valid(settings_status_label):
		settings_status_label.text = "Qualité faible : moins de particules et sans ombres. Élevée : davantage de détails. Les réglages sont sauvegardés automatiquement."

func _set_fps_cap(index: int) -> void:
	var fps_values := [60, 120, 240, 0]
	fps_cap = fps_values[clampi(index, 0, fps_values.size() - 1)]
	_apply_display_settings()
	_save_game()

func _set_quality_preset(index: int) -> void:
	quality_preset = clampi(index, 0, 2)
	_apply_display_settings()
	_save_game()

func _apply_time_of_day(position: float) -> void:
	var state := TimeOfDay.sample(position)
	if is_instance_valid(divine_light):
		state = divine_light.shape(state)
	# Le préréglage graphique module la brume sans changer l'heure.
	state.fog_density = float(state.fog_density) * [0.8, 1.0, 1.15][clampi(quality_preset, 0, 2)]
	TimeOfDay.apply(state, world_environment, sun_light, fill_light, hellade_sky_material)

func _apply_display_settings() -> void:
	var particle_amounts := [14, 30, 48]
	var atmosphere_amounts := [8, 16, 28]
	Engine.max_fps = fps_cap
	if is_instance_valid(sun_light):
		sun_light.shadow_enabled = shadows_enabled and quality_preset > 0
	if is_instance_valid(dust_particles):
		dust_particles.amount = particle_amounts[quality_preset]
	if is_instance_valid(atmosphere_particles):
		atmosphere_particles.amount = atmosphere_amounts[quality_preset]
	if is_instance_valid(world_environment):
		_apply_time_of_day(_climb_time_position())
		# Faible : aucun effet coûteux.
		# Équilibrée : occlusion et halo. Élevée : brume volumétrique, ombres plus lointaines.
		# V15.80 : la brume volumétrique (déjà réduite à 25 % en V15.66) ne sert plus
		# qu'en Élevée : elle coûtait du GPU pour un voile presque invisible.
		var forward_plus := RenderingServer.get_current_rendering_method() == "forward_plus"
		world_environment.ssao_enabled = forward_plus and quality_preset >= 1
		world_environment.glow_enabled = forward_plus and quality_preset >= 1
		world_environment.volumetric_fog_enabled = forward_plus and quality_preset >= 2
	if is_instance_valid(sun_light):
		sun_light.directional_shadow_max_distance = [45.0, 65.0, 90.0][quality_preset]
		sun_light.light_angular_distance = 0.0 if quality_preset == 0 else 0.8
	if is_instance_valid(sfx_player):
		var volume_values := [-80.0, -18.0, -10.0, -4.0]
		sfx_player.volume_db = volume_values[clampi(audio_volume_step, 0, 3)]
		if is_instance_valid(push_feedback):
			push_feedback.set_volume_db(volume_values[clampi(audio_volume_step, 0, 3)])
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen_enabled else DisplayServer.WINDOW_MODE_WINDOWED)
	_refresh_settings_ui()

func _toggle_shadows() -> void:
	shadows_enabled = not shadows_enabled
	_apply_display_settings()
	_save_game()

func _toggle_fullscreen() -> void:
	fullscreen_enabled = not fullscreen_enabled
	_apply_display_settings()
	_save_game()

func _cycle_audio_volume() -> void:
	audio_volume_step = (audio_volume_step + 1) % 4
	_apply_display_settings()
	_save_game()

func _set_pause_state(paused: bool) -> void:
	game_paused = paused
	active_push = false
	# Un retour anticipé de _physics_process ne fige pas le moteur physique :
	# le corps rigide doit être explicitement gelé pendant la pause.
	if is_instance_valid(boulder):
		boulder.freeze = game_paused
	if is_instance_valid(dust_particles) and game_paused:
		dust_particles.emitting = false
	if is_instance_valid(push_feedback) and game_paused:
		push_feedback.silence()
	if is_instance_valid(pause_panel):
		pause_panel.visible = game_paused and (not is_instance_valid(settings_panel) or not settings_panel.visible)
	if is_instance_valid(settings_panel) and not game_paused:
		settings_panel.visible = false
	if is_instance_valid(pause_button):
		pause_button.text = "REPRENDRE" if game_paused else "PAUSE"
	if game_paused and is_instance_valid(pause_status_label):
		pause_status_label.text = "La progression est suspendue."
	if not game_paused:
		_save_game()
	_update_ui()

func _save_from_pause() -> void:
	_save_game()
	if is_instance_valid(pause_status_label):
		pause_status_label.text = "Sauvegarde effectuée. Tu peux reprendre."

func _add_upgrade_button(key: String, _title: String) -> void:
	var button := Button.new()
	button.custom_minimum_size = Vector2(280, 44)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 12)
	button.pressed.connect(_buy_upgrade.bind(key))
	upgrade_panel.add_child(button)
	quick_button_refs[key] = button

func _upgrade_lock_reason(key: String) -> String:
	if not Progression.NODES.has(key):
		return ""
	return Progression.lock_reason(upgrade_levels, key)

func _max_stamina() -> float:
	return Progression.max_stamina(upgrade_levels) * Fates.stamina_multiplier(fate_ranks) * (rites.stamina_multiplier() if is_instance_valid(rites) else 1.0)

func _advance_construction_clocks(seconds: float) -> void:
	if bool(construction_state.altar):
		construction_state.altar_fill = minf(1.0, float(construction_state.altar_fill) + Constructions.fill_step(seconds, Constructions.ALTAR_CYCLE_SECONDS))
	if bool(construction_state.reserve):
		construction_state.reserve_fill = minf(1.0, float(construction_state.reserve_fill) + Constructions.fill_step(seconds, Constructions.RESERVE_CYCLE_SECONDS))

func _construction_world_position(meters: float, x: float) -> Vector3:
	var z := BOULDER_START_Z - meters * WORLD_Z_PER_METER
	return Vector3(x, _surface_y(z) - 0.38, z)

func _rebuild_constructions() -> void:
	for node in construction_nodes:
		if is_instance_valid(node):
			node.queue_free()
	construction_nodes.clear()
	var pitch := -rad_to_deg(atan(CLIMB_SLOPE))
	for cale in construction_state.cales:
		var cale_node := Constructions.build_cale()
		add_child(cale_node)
		cale_node.global_position = _construction_world_position(float(cale), 0.0)
		cale_node.rotation_degrees.x = pitch
		construction_nodes.append(cale_node)
	for marche in construction_state.marches:
		var steps := Constructions.build_marches()
		add_child(steps)
		steps.global_position = _construction_world_position(float(marche), 0.0) + Vector3(0.0, 0.05, 0.0)
		steps.rotation_degrees.x = pitch
		construction_nodes.append(steps)
	if bool(construction_state.altar):
		var altar := Constructions.build_altar()
		add_child(altar)
		altar.global_position = _construction_world_position(-30.0, -3.3)
		construction_nodes.append(altar)
	if bool(construction_state.reserve):
		var reserve := Constructions.build_reserve()
		add_child(reserve)
		reserve.global_position = _construction_world_position(-30.0, 3.6)
		construction_nodes.append(reserve)
	_refresh_construction_glow()

func _refresh_construction_glow() -> void:
	for node in construction_nodes:
		if not is_instance_valid(node):
			continue
		var flame := node.get_node_or_null("Flame") as Node3D
		if flame:
			flame.scale = Vector3.ONE * lerpf(0.35, 1.25, float(construction_state.altar_fill))
		var pile := node.get_node_or_null("Pile") as Node3D
		if pile:
			pile.visible = float(construction_state.reserve_fill) >= 1.0

func _pay(cost: Array) -> bool:
	if stone_fragments < int(cost[0]) or effort < float(cost[1]):
		return false
	stone_fragments -= int(cost[0])
	effort -= float(cost[1])
	return true

func _construction_spot_reason() -> String:
	if ascent_phase != "climb":
		return "Seulement pendant la montée."
	if climb_position_m() < 5.0:
		return "Monte d’abord un peu."
	return ""

func _max_cales() -> int:
	return Constructions.MAX_CALES + Progression.extra_cales(upgrade_levels)

func _max_marches() -> int:
	return Constructions.MAX_MARCHES + Progression.extra_marches(upgrade_levels)

func _place_cale() -> void:
	if game_paused or _construction_spot_reason() != "":
		return
	_plant_cale(climb_position_m(), false)

# Plante une cale ; à pleine capacité, la plus basse est replantée plus haut.
func _plant_cale(here: float, free: bool) -> bool:
	if Constructions.has_cale_near(construction_state, here):
		return false
	var full: bool = construction_state.cales.size() >= _max_cales()
	var lowest := Constructions.lowest_cale_index(construction_state)
	if full and (lowest < 0 or float(construction_state.cales[lowest]) >= here):
		return false
	if not free and not _pay(Constructions.CALE_COST):
		return false
	if full:
		construction_state.cales.remove_at(lowest)
	construction_state.cales.append(here)
	construction_state.cales.sort()
	if free:
		chronicle_entries.append("%.0f m — Les Bâtisseurs plantent une cale au pied du raidillon." % here)
	else:
		chronicle_entries.append("%.0f m — Une cale plantée dans la pente. Le rocher ne redescendra plus sous ce point." % here)
	_after_construction()
	return true

# Bâtisseurs : une cale gratuite à l'entrée de chaque raidillon.
func _process_builders() -> void:
	if ascent_phase != "climb":
		last_auto_cale_kind = ""
		return
	var kind := current_slope_kind
	if kind == "raidillon" and last_auto_cale_kind != "raidillon" and Progression.level_of(upgrade_levels, "batisseurs") > 0 and climb_position_m() > 5.0:
		_plant_cale(climb_position_m(), true)
	last_auto_cale_kind = kind

# La Procession : les Fidèles suivent Sisyphe dans la montée.
func _update_followers(delta: float) -> void:
	var wanted := mini(Progression.level_of(upgrade_levels, "procession"), 10)
	while followers.size() > wanted:
		var gone: Node3D = followers.pop_back()
		if is_instance_valid(gone):
			gone.queue_free()
	if not is_instance_valid(sisyphus):
		return
	while followers.size() < wanted:
		var follower := _build_follower(followers.size())
		add_child(follower)
		follower.global_position = sisyphus.global_position + Vector3(0.0, 0.0, 3.0)
		followers.append(follower)
	for i in range(followers.size()):
		var follower := followers[i]
		if not is_instance_valid(follower):
			continue
		var row := float(i / 2 + 1)
		var side := -1.0 if i % 2 == 0 else 1.0
		var target := sisyphus.global_position + Vector3(side * (0.9 + 0.15 * row), 0.0, 1.5 + row * 1.2)
		target.y = _surface_y(target.z) - 0.42
		follower.global_position = follower.global_position.lerp(target, clampf(delta * 2.5, 0.0, 1.0))
		follower.rotation.y = 0.0

func _build_follower(index: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Fidele%d" % index
	var robes := ["d9cfb8", "b88a5a", "8c4939", "c9b27c", "7a6a55"]
	var robe := MeshInstance3D.new()
	var robe_mesh := CylinderMesh.new()
	robe_mesh.top_radius = 0.16
	robe_mesh.bottom_radius = 0.3
	robe_mesh.height = 1.1
	robe.mesh = robe_mesh
	robe.position = Vector3(0.0, 0.55, 0.0)
	robe.material_override = _material(Color(robes[index % robes.size()]))
	root.add_child(robe)
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.15
	head_mesh.height = 0.3
	head.mesh = head_mesh
	head.position = Vector3(0.0, 1.25, 0.0)
	head.material_override = _material(Color("c99a72"))
	root.add_child(head)
	var torch := MeshInstance3D.new()
	var torch_mesh := SphereMesh.new()
	torch_mesh.radius = 0.07
	torch_mesh.height = 0.16
	torch.mesh = torch_mesh
	torch.position = Vector3(0.22, 1.35, -0.1)
	var flame := StandardMaterial3D.new()
	flame.albedo_color = Color("ffb347")
	flame.emission_enabled = true
	flame.emission = Color("ff8a2a")
	flame.emission_energy_multiplier = 2.5
	torch.material_override = flame
	root.add_child(torch)
	return root

func _carve_marches() -> void:
	if game_paused or _construction_spot_reason() != "" or construction_state.marches.size() >= _max_marches():
		return
	var here := climb_position_m()
	if Constructions.resistance_multiplier(construction_state, here, Progression.marche_factor(upgrade_levels)) < 1.0 or not _pay(Constructions.MARCHE_COST):
		return
	construction_state.marches.append(here)
	construction_state.marches.sort()
	chronicle_entries.append("%.0f m — Des marches taillées dans le roc. La pente cède un peu." % here)
	_after_construction()

func _build_work(kind: String) -> void:
	if game_paused or bool(construction_state.get(kind, false)):
		return
	var cost: Array = Constructions.ALTAR_COST if kind == "altar" else Constructions.RESERVE_COST
	if kind == "reserve" and int(upgrade_levels.get("machinerie", 0)) < 1:
		return
	if not _pay(cost):
		return
	construction_state[kind] = true
	construction_state[kind + "_fill"] = 0.0
	chronicle_entries.append("%.0f m — %s bâti au pied de la montagne." % [distance_m, "L’autel des Fidèles" if kind == "altar" else "Le treuil de réserve"])
	_after_construction()

func _collect_work(kind: String) -> void:
	if game_paused or not bool(construction_state.get(kind, false)) or float(construction_state.get(kind + "_fill", 0.0)) < 1.0:
		return
	construction_state[kind + "_fill"] = 0.0
	if kind == "altar":
		var reward := Constructions.altar_reward(_passive_faith())
		effort += reward
		chronicle_entries.append("%.0f m — Les Fidèles déposent leur offrande : +%s Foi." % [distance_m, Progression.format_amount(reward)])
	else:
		var shards := Constructions.reserve_reward(int(upgrade_levels.get("machinerie", 0)), distance_m)
		stone_fragments += shards
		chronicle_entries.append("%.0f m — Le treuil a remonté sa réserve : +%d éclats." % [distance_m, shards])
	_after_construction()

func _after_construction() -> void:
	_rebuild_constructions()
	_play_sfx(purchase_sfx)
	_update_ui()
	_save_game()

func _refresh_constructions_ui() -> void:
	var spot := _construction_spot_reason()
	var texts := {
		"cale": "▲ POSER UNE CALE ICI — %s\nLe rocher ne reculera plus sous ce point · %d / %d posées" % [Constructions.cost_label(Constructions.CALE_COST), construction_state.cales.size(), _max_cales()],
		"marches": "▤ TAILLER DES MARCHES ICI — %s\nPente adoucie sur ±%.0f m · %d / %d" % [Constructions.cost_label(Constructions.MARCHE_COST), Constructions.MARCHE_HALF_SPAN, construction_state.marches.size(), _max_marches()],
	}
	var affordable_cale := stone_fragments >= int(Constructions.CALE_COST[0]) and effort >= float(Constructions.CALE_COST[1])
	var affordable_marche := stone_fragments >= int(Constructions.MARCHE_COST[0]) and effort >= float(Constructions.MARCHE_COST[1])
	for key_variant in construction_button_refs.keys():
		var key := str(key_variant)
		var button := construction_button_refs[key] as Button
		if not is_instance_valid(button):
			continue
		match key:
			"cale", "quick_cale":
				button.text = texts["cale"] + ("" if spot == "" else "\n" + spot)
				if construction_state.cales.size() >= _max_cales() and spot == "":
					button.text += "\nToutes posées : la plus basse sera replantée ici"
				button.disabled = spot != "" or not affordable_cale
			"marches":
				button.text = texts["marches"] + ("" if spot == "" else "\n" + spot)
				button.disabled = spot != "" or not affordable_marche or construction_state.marches.size() >= _max_marches()
			"altar", "quick_altar":
				if not bool(construction_state.altar):
					button.text = "☉ BÂTIR L’AUTEL DES FIDÈLES — %s\nSe remplit en 20 min, même hors ligne" % Constructions.cost_label(Constructions.ALTAR_COST)
					button.disabled = not (stone_fragments >= int(Constructions.ALTAR_COST[0]) and effort >= float(Constructions.ALTAR_COST[1]))
				else:
					var fill := float(construction_state.altar_fill)
					button.text = "☉ AUTEL DES FIDÈLES — %s" % ("PLEIN : recueillir %s Foi" % Progression.format_amount(Constructions.altar_reward(_passive_faith())) if fill >= 1.0 else "%d %% · plein dans %d min" % [int(fill * 100.0), int(ceil((1.0 - fill) * Constructions.ALTAR_CYCLE_SECONDS / 60.0))])
					button.disabled = fill < 1.0
			"reserve":
				if int(upgrade_levels.get("machinerie", 0)) < 1 and not bool(construction_state.reserve):
					button.text = "⛓ TREUIL DE RÉSERVE\nPrérequis : Treuil et contrepoids rang 1"
					button.disabled = true
				elif not bool(construction_state.reserve):
					button.text = "⛓ BÂTIR LE TREUIL DE RÉSERVE — %s\nRemonte des éclats en 2 h, même hors ligne" % Constructions.cost_label(Constructions.RESERVE_COST)
					button.disabled = not (stone_fragments >= int(Constructions.RESERVE_COST[0]) and effort >= float(Constructions.RESERVE_COST[1]))
				else:
					var fill := float(construction_state.reserve_fill)
					button.text = "⛓ TREUIL DE RÉSERVE — %s" % ("PLEIN : recueillir %d éclats" % Constructions.reserve_reward(int(upgrade_levels.get("machinerie", 0)), distance_m) if fill >= 1.0 else "%d %% · plein dans %d min" % [int(fill * 100.0), int(ceil((1.0 - fill) * Constructions.RESERVE_CYCLE_SECONDS / 60.0))])
					button.disabled = fill < 1.0
	_refresh_construction_glow()

func _construction_action(key: String) -> void:
	match key:
		"cale", "quick_cale": _place_cale()
		"marches": _carve_marches()
		"altar", "quick_altar":
			if bool(construction_state.altar):
				_collect_work("altar")
			else:
				_build_work("altar")
		"reserve":
			if bool(construction_state.reserve):
				_collect_work("reserve")
			else:
				_build_work("reserve")

func _available_revolt() -> int:
	return revolt - revolt_spent

func _show_banner(text: String, duration: float) -> void:
	if not is_instance_valid(guardian_banner_label):
		return
	guardian_banner_label.text = text
	guardian_banner_label.visible = true
	guardian_banner_timer = duration

# Zeus — Le Jugement : la foudre frappe pendant la poussée.
func _process_lightning(delta: float, pushing: bool) -> void:
	var interval := Fates.lightning_interval(fate_ranks)
	if interval <= 0.0 or not pushing or not is_instance_valid(boulder):
		return
	lightning_timer += delta
	if lightning_timer < interval:
		return
	lightning_timer = 0.0
	var uphill := Vector3(0.0, CLIMB_SLOPE, -1.0).normalized()
	boulder.apply_central_impulse(-uphill * Fates.lightning_impulse(fate_ranks) * _rollback_multiplier())
	var hymn_seconds := Progression.hymn_faith_seconds(upgrade_levels)
	if hymn_seconds > 0.0:
		push_momentum = 100.0
		effort += _passive_faith() * hymn_seconds
	else:
		push_momentum *= 0.5
	if is_instance_valid(push_feedback):
		push_feedback.on_boulder_slip()
	_play_sfx(_create_tone(70.0, 0.45, 0.5))
	_show_banner("♫ HYMNE DE DÉFI — la foudre nourrit ta révolte" if hymn_seconds > 0.0 else "ϟ LE JUGEMENT DE ZEUS — le rocher recule", 2.2)

func _break_fate(god: String) -> void:
	if game_paused or not Fates.GODS.has(god):
		return
	var cost := Fates.break_cost(fate_ranks, god)
	if cost < 0 or _available_revolt() < cost:
		return
	revolt_spent += cost
	fate_ranks[god] = Fates.rank_of(fate_ranks, god) + 1
	var data: Dictionary = Fates.GODS[god]
	var rank := int(fate_ranks[god])
	fate_broken.emit(god, rank)
	if rank >= Fates.MAX_RANK:
		chronicle_entries.append("%.0f m — %s est brisée. %s se détourne." % [distance_m, data.name, data.god])
		_show_banner("%s BRISÉE" % str(data.name).to_upper(), 3.0)
	else:
		chronicle_entries.append("%.0f m — %s se fissure (%d/%d). %s serre les dents." % [distance_m, data.name, rank, Fates.MAX_RANK, data.god])
	if Fates.all_broken(fate_ranks) and not gods_bored:
		gods_bored = true
		chronicle_entries.append("%.0f m — Les dieux se sont lassés. Le rocher n’appartient plus qu’à Sisyphe." % distance_m)
		_show_banner("L’ENNUI DES DIEUX — l’Olympe regarde ailleurs. Personne ne fera plus choir le rocher. Monte.", 8.0)
	_play_sfx(prestige_sfx)
	_update_ui()
	_save_game()

func _refresh_fates_ui() -> void:
	for god_variant in fate_button_refs.keys():
		var god := str(god_variant)
		var button := fate_button_refs[god] as Button
		if not is_instance_valid(button):
			continue
		var data: Dictionary = Fates.GODS[god]
		var rank := Fates.rank_of(fate_ranks, god)
		var cost := Fates.break_cost(fate_ranks, god)
		var bar := "■".repeat(rank) + "□".repeat(Fates.MAX_RANK - rank)
		if cost < 0:
			button.text = "%s  %s — %s\n%s\nBRISÉE" % [data.icon, data.god, data.name, bar]
		else:
			button.text = "%s  %s — %s\n%s\n%s\n%s\nBriser : %d Révolte" % [data.icon, data.god, data.name, bar, data.curse, data.broken, cost]
		button.disabled = cost < 0 or _available_revolt() < cost
		button.self_modulate = Color(1.0, 0.86, 0.5) if cost < 0 else (Color(1.0, 0.97, 0.88) if not button.disabled else Color(0.85, 0.72, 0.68))
	if is_instance_valid(fates_status_label):
		var next_gain := Fates.revolt_for_height(current_summit_m())
		var ending := "\nL’ENNUI DES DIEUX — ils ne regardent plus." if gods_bored else ""
		if gods_bored:
			fates_status_label.text = "Les cinq Fatalités sont brisées. Le rocher est à Sisyphe.    ·    Révolte gardée en mémoire : %d" % revolt
			return
		fates_status_label.text = "Révolte disponible : %d    ·    Rangs brisés : %d / %d    ·    Quand les dieux feront choir le rocher au prochain sommet : +%d Révolte%s" % [_available_revolt(), Fates.total_broken_ranks(fate_ranks), Fates.MAX_RANK * Fates.GODS.size(), next_gain, ending]

# Le savoir reçu d'un coup (événements, serments) devient aussitôt de la Foi.
func _melt_knowledge() -> void:
	if knowledge > 0.0:
		effort += knowledge * KNOWLEDGE_TO_FAITH
		knowledge = 0.0

func _knowledge_faith_per_second() -> float:
	return passive_knowledge * _knowledge_multiplier() * KNOWLEDGE_TO_FAITH

func _faith_per_meter(momentum: float, pushing: bool) -> float:
	return Progression.faith_per_meter_multiplier(upgrade_levels, momentum, pushing) * Forge.faith_multiplier(amulet) * (rites.meter_faith_multiplier() if is_instance_valid(rites) else 1.0)

func _passive_faith() -> float:
	return (Progression.passive_faith_per_second(upgrade_levels, distance_m) + _knowledge_faith_per_second()) * Forge.faith_multiplier(amulet) * (rites.passive_faith_multiplier() if is_instance_valid(rites) else 1.0)

func _rollback_multiplier() -> float:
	# Grèves d'appui (Forge, V15.43) : pas de recul juste après un coup.
	if cadence.since < Forge.no_rollback_seconds(tools, tool_variants):
		return 0.0
	return Progression.rollback_multiplier(upgrade_levels)

func _apply_tool_visuals() -> void:
	Forge.apply_visuals(sisyphus, [sisyphus_left_arm, sisyphus_right_arm], [sisyphus_left_leg, sisyphus_right_leg], tools)

func _forge_tool(slot: String, variant: String = "") -> void:
	if game_paused or not Forge.SLOTS.has(slot) or Forge.lock_reason(upgrade_levels, slot) != "":
		return
	var cost := Forge.next_cost(tools, slot)
	if cost.is_empty() or stone_fragments < int(cost[0]) or effort < float(cost[1]):
		return
	if variant != "a" and variant != "b":
		variant = Forge.variant_of(tool_variants, slot)
	stone_fragments -= int(cost[0])
	effort -= float(cost[1])
	# La Corde de halage vit dans passive_power : on retire l'ancienne part, on remet la nouvelle.
	passive_power -= Forge.harness_passive(tools, tool_variants)
	tools[slot] = Forge.tier_of(tools, slot) + 1
	tool_variants[slot] = variant
	passive_power += Forge.harness_passive(tools, tool_variants)
	var tier := int(tools[slot])
	var taunt: String = GOD_TAUNTS[(int(distance_m) + tier * 3) % GOD_TAUNTS.size()]
	chronicle_entries.append("%.0f m — Il a forgé : %s (%s, palier %d). %s" % [distance_m, Forge.SLOTS[slot].tiers[tier], Forge.variant_name(slot, variant), tier, taunt])
	_apply_tool_visuals()
	_play_sfx(purchase_sfx)
	_update_ui()
	_save_game()

func _choose_amulet(key: String) -> void:
	if game_paused or not Forge.AMULETS.has(key) or amulet == key or Forge.amulet_lock_reason(upgrade_levels) != "":
		return
	var cost: Array = Forge.AMULETS[key].cost
	if stone_fragments < int(cost[0]) or effort < float(cost[1]):
		return
	stone_fragments -= int(cost[0])
	effort -= float(cost[1])
	amulet = key
	chronicle_entries.append("%.0f m — Il porte désormais : %s." % [distance_m, Forge.AMULETS[key].name])
	_play_sfx(purchase_sfx)
	_update_ui()
	_save_game()

func _refresh_forge_ui() -> void:
	for ref_key in forge_button_refs.keys():
		var parts := str(ref_key).split(":")
		var slot := parts[0]
		var variant := parts[1] if parts.size() > 1 else "a"
		var button := forge_button_refs[ref_key] as Button
		if not is_instance_valid(button):
			continue
		var data: Dictionary = Forge.SLOTS[slot]
		var vdata: Dictionary = data.variants[variant]
		var tier := Forge.tier_of(tools, slot)
		var cost := Forge.next_cost(tools, slot)
		var lock := Forge.lock_reason(upgrade_levels, slot)
		var worn := tier > 0 and Forge.variant_of(tool_variants, slot) == variant
		var affordable := not cost.is_empty() and stone_fragments >= int(cost[0]) and effort >= float(cost[1])
		if lock != "":
			button.text = "%s  %s — %s\n%s" % [data.icon, data.title, vdata.name, lock]
		else:
			button.text = "%s %s — %s%s\n%s\n%s" % [data.icon, data.title, vdata.name, " (porté, palier %d/%d)" % [tier, Forge.MAX_TIER] if worn else "", vdata.effect, ("Forger le palier %d : %s" % [tier + 1, Forge.cost_label(cost)]) if not cost.is_empty() else "PALIER MAX"]
		button.tooltip_text = str(vdata.effect)
		button.disabled = lock != "" or not affordable
		button.self_modulate = Color(0.55, 0.5, 0.46) if lock != "" else (Color(1.0, 0.86, 0.5) if cost.is_empty() else (Color(1.0, 0.97, 0.88) if affordable else Color(0.82, 0.76, 0.68)))
	var amulet_lock := Forge.amulet_lock_reason(upgrade_levels)
	for key_variant in amulet_button_refs.keys():
		var key := str(key_variant)
		var button := amulet_button_refs[key] as Button
		if not is_instance_valid(button):
			continue
		var data: Dictionary = Forge.AMULETS[key]
		var cost: Array = data.cost
		var affordable := stone_fragments >= int(cost[0]) and effort >= float(cost[1])
		if amulet == key:
			button.text = "✓ %s\n%s\nPORTÉE" % [data.name, data.detail]
		elif amulet_lock != "":
			button.text = "%s\n%s" % [data.name, amulet_lock]
		else:
			button.text = "%s\n%s\n%s" % [data.name, data.detail, Forge.cost_label(cost)]
		button.disabled = amulet == key or amulet_lock != "" or not affordable

func _currency_amount(currency: String) -> float:
	match currency:
		"eclats": return float(stone_fragments)
		"savoir": return knowledge
	return effort

func _spend_currency(currency: String, amount: float) -> void:
	match currency:
		"eclats": stone_fragments -= int(amount)
		"savoir": knowledge -= amount
		_: effort -= amount

func _upgrade_description(key: String) -> String:
	if not Progression.NODES.has(key):
		return ""
	var node: Dictionary = Progression.NODES[key]
	var level := int(upgrade_levels.get(key, 0))
	var text := "%s — rang %d / %d\nChaque rang : %s" % [node.name, level, int(node.max), node.detail]
	if Progression.is_maxed(upgrade_levels, key):
		text += "\nRang maximal atteint."
	else:
		text += "\nCoût du prochain rang : %s" % Progression.cost_label(key, level)
	var lock_reason := _upgrade_lock_reason(key)
	if lock_reason != "":
		text += "\n" + lock_reason
	return text

func _refresh_tree_button(button: Button, key: String, compact: bool) -> void:
	if not is_instance_valid(button) or not Progression.NODES.has(key):
		return
	var node: Dictionary = Progression.NODES[key]
	var level := int(upgrade_levels.get(key, 0))
	var lock_reason := _upgrade_lock_reason(key)
	var maxed := Progression.is_maxed(upgrade_levels, key)
	var affordable := not maxed and _currency_amount(str(node.currency)) >= Progression.cost(key, level)
	button.tooltip_text = _upgrade_description(key)
	var cost_text := "RANG MAX" if maxed else Progression.cost_label(key, level)
	if compact:
		button.text = "%s  %s  %d/%d — %s" % [node.icon, node.name, level, int(node.max), cost_text]
	elif Progression.is_hidden(upgrade_levels, key):
		button.text = "?\n— scellé —\n%s" % lock_reason
	else:
		var state := "SCELLÉ PAR LES DIEUX" if lock_reason != "" else cost_text
		var detail_text := str(node.detail)
		if key == "obstination" and Progression.next_obstination_milestone(upgrade_levels) > 0:
			detail_text += "\nProchain ×2 au rang %d · Foi ×%.1f" % [Progression.next_obstination_milestone(upgrade_levels), Progression.obstination_multiplier(upgrade_levels)]
		elif Progression.next_rank_milestone(upgrade_levels, key) > 0:
			detail_text += "\nProchain ×2 au rang %d · déjà ×%.0f" % [Progression.next_rank_milestone(upgrade_levels, key), Progression.rank_milestone_multiplier(upgrade_levels, key)]
		button.text = "%s  %s\n%d / %d\n%s\n%s" % [node.icon, node.name, level, int(node.max), detail_text, state]
	button.disabled = lock_reason != "" or maxed or not affordable
	if lock_reason != "":
		button.self_modulate = Color(0.55, 0.5, 0.46)
	elif maxed:
		button.self_modulate = Color(1.0, 0.86, 0.5)
	elif affordable:
		button.self_modulate = Color(1.0, 0.97, 0.88)
	else:
		button.self_modulate = Color(0.82, 0.76, 0.68)

func _set_upgrade_purchase_mode(mode: String) -> void:
	if not ["one", "five", "max"].has(mode):
		return
	upgrade_purchase_mode = mode
	_update_ui()

func _apply_node_rank(key: String) -> void:
	match key:
		"arms": push_power += 0.75
		"atelier": passive_power += Progression.ATELIER_PASSIVE
		"machinerie": passive_power += Progression.MACHINERIE_PASSIVE
		"method": passive_power += 0.12
		"rest": stamina_recovery += 2.5
		"stonework": passive_power += 0.18
		"assistant": passive_power += 0.22
		"winch": passive_power += 0.42
		"scribe": passive_knowledge += 0.12
		"contrepoids": passive_power += 0.5

const GOD_TAUNTS := [
	"Zeus a ri.",
	"Héra n’a pas levé les yeux.",
	"Hadès a compté les jours.",
	"Thanatos attend au pied de la pente.",
	"Hermès l’a noté, pour l’oublier.",
	"Les dieux ont froncé les sourcils.",
]

# V15.72 — les Fidèles (Témoins rang 5+) rachètent l'Obstination eux-mêmes,
# seulement si le rang coûte moins de 10 % de la Foi en réserve (les choix restent au joueur).
const DISCIPLES_RANK := 5
const DISCIPLES_SHARE := 0.1
var disciples_timer := 0.0
var disciples_announced := false

func _disciples_step(delta: float) -> void:
	disciples_timer += delta
	if disciples_timer < 1.0:
		return
	disciples_timer = 0.0
	if Progression.level_of(upgrade_levels, "temoins") < DISCIPLES_RANK or Progression.is_maxed(upgrade_levels, "obstination"):
		return
	var bought := 0
	while bought < 20 and not Progression.is_maxed(upgrade_levels, "obstination"):
		var price := Progression.cost("obstination", int(upgrade_levels["obstination"]))
		if price > effort * DISCIPLES_SHARE:
			break
		effort -= price
		_apply_node_rank("obstination")
		upgrade_levels["obstination"] = int(upgrade_levels["obstination"]) + 1
		bought += 1
	if bought > 0 and not disciples_announced:
		disciples_announced = true
		_show_banner("LES FIDÈLES PRENNENT TA PLACE — ils rachètent l'Obstination pour toi", 4.0)
		chronicle_entries.append("%.0f m — Les Fidèles rachètent l'Obstination d'eux-mêmes." % distance_m)

func _buy_upgrade(key: String) -> void:
	if key.begins_with("divine_"):
		_buy_divine_blessing(key.trim_prefix("divine_"))
		return
	if not Progression.NODES.has(key) or game_paused:
		return
	var purchase_limit := 1 if upgrade_purchase_mode == "one" else 5 if upgrade_purchase_mode == "five" else 1000
	var currency := str(Progression.NODES[key].currency)
	var purchased := 0
	while purchased < purchase_limit:
		if _upgrade_lock_reason(key) != "" or Progression.is_maxed(upgrade_levels, key):
			break
		var level: int = int(upgrade_levels[key])
		var price := Progression.cost(key, level)
		if _currency_amount(currency) < price:
			break
		_spend_currency(currency, price)
		_apply_node_rank(key)
		upgrade_levels[key] = level + 1
		purchased += 1
	if purchased <= 0:
		return
	match key:
		"stonework": _rebuild_stonework_station()
		"assistant": _rebuild_assistants()
		"winch": _rebuild_winches()
		"scribe": _rebuild_scribe_station()
	var taunt: String = GOD_TAUNTS[(int(distance_m) + int(upgrade_levels[key])) % GOD_TAUNTS.size()]
	chronicle_entries.append("%.0f m — %s, rang %d. %s" % [distance_m, Progression.NODES[key].name, int(upgrade_levels[key]), taunt])
	_play_sfx(purchase_sfx)
	_update_ui()
	_save_game()

func _divine_blessing_cost(level: int) -> int:
	return int(ceil(1.0 * pow(1.8, level)))

func _relic_cost(level: int) -> int:
	return int(ceil(3.0 * pow(1.7, level)))

func _choose_divine_pact(god: String) -> void:
	if ascension_count < 1 or divine_pact != "" or game_paused or not ["zeus", "athena", "hephaestus"].has(god):
		return
	if divine_favor - divine_favor_spent < 3:
		return
	divine_favor_spent += 3
	divine_pact = god
	var pact_names := {"zeus":"Serment de Zeus", "athena":"Serment d’Athéna", "hephaestus":"Serment d’Héphaïstos"}
	chronicle_entries.append("%.0f m — Pacte divin conclu : %s." % [distance_m, pact_names[god]])
	_play_sfx(prestige_sfx)
	_update_ui()
	_save_game()

func _buy_relic(relic: String) -> void:
	if not divine_relics.has(relic) or ascension_count < 1 or game_paused:
		return
	var level := int(divine_relics[relic])
	if level >= 5:
		return
	var cost := _relic_cost(level)
	if divine_favor - divine_favor_spent < cost:
		return
	divine_favor_spent += cost
	divine_relics[relic] = level + 1
	var names := {"laurel":"Couronne du conquérant", "hourglass":"Sablier des cycles", "tablet":"Tablette de mémoire"}
	chronicle_entries.append("%.0f m — Relique éternelle renforcée : %s (rang %d)." % [distance_m, names[relic], level + 1])
	_play_sfx(prestige_sfx)
	_update_ui()
	_save_game()

func _buy_divine_blessing(god: String) -> void:
	if not divine_blessings.has(god):
		return
	var level := int(divine_blessings[god])
	var cost := _divine_blessing_cost(level)
	if divine_favor - divine_favor_spent < cost:
		return
	divine_favor_spent += cost
	divine_blessings[god] = level + 1
	match god:
		"zeus":
			push_power += 0.45
		"athena":
			passive_knowledge += 0.05
		"hephaestus":
			passive_power += 0.20
	_play_sfx(purchase_sfx)
	_update_ui()
	_save_game()

func _winch_cost(level: int) -> int:
	return int(ceil(12.0 * pow(1.75, level)))

func _assistant_cost(level: int) -> int:
	return int(ceil(10.0 * pow(1.7, level)))

func _stonework_cost(level: int) -> int:
	return int(ceil(3.0 * pow(1.8, level)))

func _scribe_cost(level: int) -> float:
	return 70.0 * pow(1.9, level)

func _upgrade_cost(key: String, level: int) -> float:
	var base := 25.0
	match key:
		"method": base = 35.0
		"rest": base = 30.0
	return base * pow(1.65, level)

func _process_milestones() -> void:
	for milestone in MILESTONES:
		var target := int(milestone.distance)
		if distance_m >= float(target) and not milestone_claimed.has(target):
			milestone_claimed.append(target)
			effort += float(milestone.effort)
			knowledge += float(milestone.knowledge)
			stone_fragments += int(milestone.fragments)
			milestone_notice = "SERMENT ACCOMPLI : %s — récompense reçue." % str(milestone.name)
			_play_sfx(event_sfx)


func _process_divine_trials() -> void:
	if ascension_count < 1:
		return
	var engineering_levels := _engineering_levels()
	var completed := {"titans": distance_m >= 3000.0, "athena": knowledge >= 120.0, "hephaestus": engineering_levels >= 4}
	var trial_names := {"titans":"Épreuve des Titans", "athena":"Archives d’Athéna", "hephaestus":"Forge d’Héphaïstos"}
	for trial_key_variant in completed.keys():
		var trial_key := str(trial_key_variant)
		if bool(completed[trial_key]) and not divine_trials_claimed.has(trial_key):
			divine_trials_claimed.append(trial_key)
			divine_favor += 2
			chronicle_entries.append("%.0f m — Épreuve divine accomplie : %s (+2 faveurs)." % [distance_m, trial_names[trial_key]])
			offline_summary = "Épreuve accomplie : %s — +2 faveurs divines." % trial_names[trial_key]
			_play_sfx(event_sfx)
			_save_game()
func _process_mountain_trials() -> void:
	var engineering_levels := _engineering_levels()
	var trials := [
		{"key":"arms", "name":"Le Supplice du bras", "unlocked":distance_m >= 500.0, "done":lifetime_active_push_seconds >= 30.0, "progress":minf(lifetime_active_push_seconds, 30.0), "target":30.0, "reward":1},
		{"key":"breath", "name":"Le Souffle des pins", "unlocked":distance_m >= 1000.0, "done":lifetime_stamina_recovered >= 150.0, "progress":minf(lifetime_stamina_recovered, 150.0), "target":150.0, "reward":1},
		{"key":"ember", "name":"Le Cœur du brasier", "unlocked":distance_m >= 1500.0, "done":lifetime_high_momentum_seconds >= 15.0, "progress":minf(lifetime_high_momentum_seconds, 15.0), "target":15.0, "reward":2},
		{"key":"craft", "name":"Les mains du bâtisseur", "unlocked":distance_m >= 2000.0, "done":engineering_levels >= 4, "progress":float(mini(engineering_levels, 4)), "target":4.0, "reward":2}
	]
	for trial in trials:
		var key := str(trial.key)
		if bool(trial.unlocked) and bool(trial.done) and not mountain_trials_claimed.has(key):
			mountain_trials_claimed.append(key)
			var reward := int(trial.reward) * 2
			revolt += reward
			chronicle_entries.append("%.0f m — Épreuve de la montagne accomplie : %s (+%d Révolte)." % [distance_m, str(trial.name), reward])
			offline_summary = "%s — +%d Révolte." % [str(trial.name), reward]
			_play_sfx(event_sfx)
			_save_game()

func _sync_guardian_visuals() -> void:
	if not is_instance_valid(zone):
		return
	var guardian_ids := {"atlas":"Atlas", "cerberus":"Cerberus", "athena":"AthenaSentinel", "hades":"TartarusWarden"}
	for key in guardian_trials_claimed:
		if guardian_ids.has(key):
			zone.set_guardian_defeated(str(guardian_ids[key]))

func _process_guardian_trials() -> void:
	# V15.13 : les gardiens sont des rencontres jouées pendant la montée (voir _physics_process).
	if encounter != null and ascent_phase != "climb":
		encounter = null

func _process_apotheosis() -> void:
	if apotheosis_claimed or distance_m < 15000.0:
		return
	if int(pantheon_devotion["zeus"]) < 5 or int(pantheon_devotion["athena"]) < 5 or int(pantheon_devotion["hephaestus"]) < 5:
		return
	apotheosis_claimed = true
	divine_favor += 10
	chronicle_entries.append("%.0f m — APOTHÉOSE : les trois dieux reconnaissent ton ascension. +10 faveurs et +5 %% à toutes les voies, de façon permanente." % distance_m)
	offline_summary = "APOTHÉOSE ACCOMPLIE — +10 faveurs divines, +5 % à toutes les voies."
	_play_sfx(prestige_sfx)
	if is_instance_valid(guardian_banner_label):
		guardian_banner_label.text = "APOTHÉOSE ACCOMPLIE — +10 FAVEURS DIVINES"
		guardian_banner_label.modulate = Color("f6dfaa")
		guardian_banner_label.visible = true
		guardian_banner_timer = 5.0
		guardian_impact_timer = 0.65
	_save_game()

func _guardian_trial_status() -> Dictionary:
	if encounter != null:
		return {"text":encounter.status_text(), "progress":encounter.gauge}
	var gate_info := Guardians.next_gate(guardian_trials_claimed, climb_position_m())
	if gate_info.is_empty():
		var remaining := 0
		for guardian_key in Guardians.ORDER:
			if not guardian_trials_claimed.has(guardian_key):
				remaining += 1
		if remaining == 0:
			return {"text":"GARDIENS : tous vaincus pour cette ascension", "progress":100.0}
		return {"text":"GARDIENS : %d t’attendent à la prochaine montée" % remaining, "progress":0.0}
	var spec: Dictionary = Guardians.SPECS[str(gate_info.key)]
	var gate := float(gate_info.gate)
	return {"text":"PROCHAIN GARDIEN : %s à %.0f m" % [str(spec.name).to_upper(), gate], "progress":clampf(climb_position_m() / gate * 100.0, 0.0, 100.0)}

# V15.36 : la poussée héroïque n'a plus de touche ; atteindre la série ×10 la déclenche
# (gratuitement). L'appel direct (joueur simulé) garde l'ancien coût d'endurance.
func _heroic_charge_seconds() -> float:
	return HeroicCharges.CHARGE_SECONDS * Progression.heroic_cooldown_multiplier(upgrade_levels) * Forge.heroic_cooldown_multiplier(tools, tool_variants)

func _update_heroic_charges(delta: float) -> void:
	heroic.set_max(HeroicCharges.max_for(Progression.level_of(upgrade_levels, "rage")))
	if ascent_phase != "climb":
		return
	var streak_ok: bool = cadence.streak >= Forge.heroic_streak(tools, tool_variants, PushCadence.MAX_STREAK) and heroic_burst_timer <= 0.0
	if heroic.update(delta, streak_ok, _heroic_charge_seconds()):
		_show_banner("SÉRIE ×%d — POUSSÉE HÉROÏQUE PRÊTE (%d) : E pour la lâcher" % [cadence.streak, heroic.charges], 2.2)

# Touche E : lâche une charge (refusée sans charge, pendant une héroïque ou hors de la montée).
func _release_heroic() -> bool:
	if ascent_phase != "climb" or game_paused or exhausted or heroic_burst_timer > 0.0 or heroic.charges <= 0:
		return false
	if is_instance_valid(event_panel) and event_panel.visible:
		return false
	heroic.release()
	heroic_burst_cooldown = 0.0
	_activate_heroic_burst(true)
	return heroic_burst_timer > 0.0

func _activate_heroic_burst(from_streak: bool = false) -> void:
	if ascent_phase != "climb":
		return
	if game_paused or exhausted or heroic_burst_cooldown > 0.0 or heroic_burst_timer > 0.0 or (stamina < 25.0 and not from_streak):
		return
	if is_instance_valid(event_panel) and event_panel.visible:
		return
	if not from_streak:
		stamina -= 25.0
	else:
		_show_banner("POUSSÉE HÉROÏQUE : le rocher traverse les éboulis", 1.8)
	heroic_burst_timer = 5.0 * Progression.heroic_duration_multiplier(upgrade_levels)
	heroic_burst_timer += Forge.heroic_extra_seconds(tools, tool_variants)
	# V15.63 : la recharge commence à la fin de la poussée (avant, avec Rage, elles partaient en rafale).
	heroic_burst_cooldown = heroic_burst_timer + 35.0 * Progression.heroic_cooldown_multiplier(upgrade_levels) * Forge.heroic_cooldown_multiplier(tools, tool_variants)
	if is_instance_valid(push_feedback):
		push_feedback.on_heroic_burst()
	else:
		_play_sfx(_create_tone(180.0, 0.32, 0.42))
	var prometheus := Progression.prometheus_impulse(upgrade_levels)
	if prometheus > 0.0 and is_instance_valid(boulder):
		boulder.apply_central_impulse(Vector3(0.0, CLIMB_SLOPE, -1.0).normalized() * prometheus)
		_show_banner("☄ COLÈRE DE PROMÉTHÉE — le rocher est arraché à la pente", 2.0)
	_update_ui()
	_save_game()

func _update_ui() -> void:
	Progression.summits_reached = summit_count
	if not is_instance_valid(ui_label):
		return
	if is_instance_valid(legacy_status_label):
		legacy_status_label.text = "MÉMOIRE DES ASCENSIONS — Champion %d/10 · Ingénieur %d/10 · Chroniqueur %d/10 · Oracle %d/10\nChaque rang hérité est permanent : +2,5 %% à sa voie (Oracle +1 %% à tout ; Champion +1,5 %% récupération)." % [int(ascension_legacy["champion"]), int(ascension_legacy["engineer"]), int(ascension_legacy["chronicler"]), int(ascension_legacy["oracle"])]
		pantheon_devotion_label.text = "FAVEUR DU PANTHÉON — Zeus %d/20 · Athéna %d/20 · Héphaïstos %d/20\nChaque rang : +0,5 %% à la voie correspondante, permanent." % [int(pantheon_devotion["zeus"]), int(pantheon_devotion["athena"]), int(pantheon_devotion["hephaestus"])]
		apotheosis_status_label.text = "APOTHÉOSE — acquise : +5 %% à toutes les voies" if apotheosis_claimed else "APOTHÉOSE — 15 000 m et 5 rangs de dévotion par dieu requis."
	if is_instance_valid(specialization_trial_label):
		specialization_trial_label.text = _specialization_trial_status() + ("\n✓ ÉPREUVE ACCOMPLIE — +2 faveurs au prochain prestige" if _specialization_trial_completed() else "\nÉpreuve non terminée : le prestige reste possible sans bonus.")
	if is_instance_valid(ascension_history_label):
		var history_lines: Array[String] = ["REGISTRE DES ASCENSIONS — les 5 dernières traces"]
		var shown := mini(5, ascension_records.size())
		if shown == 0:
			history_lines.append("Aucun prestige enregistré. Le premier héritage attend le sommet.")
		else:
			var spec_names := {"champion":"Champion", "engineer":"Ingénieur", "chronicler":"Chroniqueur", "oracle":"Oracle"}
			var doctrine_names := {"traction":"Traction", "archive":"Archivistes", "cooperative":"Coopérative", "":"Sans doctrine"}
			for i in range(shown):
				var record: Dictionary = ascension_records[i]
				var spec_name := str(spec_names.get(str(record.get("specialization", "")), "Sans spécialisation"))
				var doctrine_name := str(doctrine_names.get(str(record.get("doctrine", "")), "Sans doctrine"))
				var mastery_mark := " · maîtrise" if bool(record.get("mastery", false)) else ""
				history_lines.append("#%d · %.0f m · %s%s · %s · %d infra · %d gardiens" % [int(record.get("number", 0)), float(record.get("distance", 0.0)), spec_name, mastery_mark, doctrine_name, int(record.get("infrastructure", 0)), int(record.get("guardian_count", 0))])
		ascension_history_label.text = "\n".join(history_lines)
	ui_label.text = hud_reveal.stats_text()
	stamina_bar.max_value = _max_stamina()
	stamina_bar.value = stamina
	if is_instance_valid(heroic_burst_button):
		if heroic_burst_timer > 0.0:
			heroic_burst_button.text = "POUSSÉE HÉROÏQUE — %.1f s" % heroic_burst_timer
			heroic_burst_button.disabled = true
		elif heroic_burst_cooldown > 0.0:
			heroic_burst_button.text = "POUSSÉE HÉROÏQUE — recharge %.0f s" % heroic_burst_cooldown
			heroic_burst_button.disabled = true
		else:
			heroic_burst_button.text = "POUSSÉE HÉROÏQUE — 25 endurance · MAJ"
			heroic_burst_button.disabled = game_paused or exhausted or stamina < 25.0 or (is_instance_valid(event_panel) and event_panel.visible)
	if is_instance_valid(momentum_bar) and is_instance_valid(momentum_label):
		momentum_bar.value = push_momentum
		momentum_label.text = "ÉLAN : %.0f%% — force active +%.0f%%" % [push_momentum, push_momentum * 0.35]
	fragment_bar.value = fposmod(distance_m, 100.0)
	if is_instance_valid(conversion_status_label):
		var exchange_unlocked := distance_m >= 3000.0
		conversion_status_label.text = "Autel actif : convertis tes ressources sans créer de valeur gratuitement." if exchange_unlocked else "Autel scellé — %.0f m restantes." % maxf(0.0, 3000.0 - distance_m)
		conversion_effort_button.text = "300 Foi → %.0f savoir" % (20.0 * _exchange_multiplier("knowledge"))
		conversion_knowledge_button.text = "60 savoir → %d éclats" % roundi(15.0 * _exchange_multiplier("fragments"))
		conversion_fragments_button.text = "30 éclats → %.0f Foi" % (250.0 * _exchange_multiplier("effort"))
		conversion_effort_button.disabled = not exchange_unlocked or effort < 300.0
		conversion_knowledge_button.disabled = not exchange_unlocked or knowledge < 60.0
		conversion_fragments_button.disabled = not exchange_unlocked or stone_fragments < 30
	for mode_key in purchase_mode_buttons:
		var mode_button := purchase_mode_buttons[mode_key] as Button
		mode_button.button_pressed = str(mode_key) == upgrade_purchase_mode
	if is_instance_valid(zone) and is_instance_valid(biome_label) and is_instance_valid(biome_bar):
		biome_label.text = "BIOME : %s" % zone.get_zone_name()
		biome_effect_label.text = _biome_effect_description()
		if zone.current_zone >= 3:
			biome_label.text += " — dernière étape"
			biome_bar.value = 100.0
		else:
			var biome_progress := fposmod(distance_m, 500.0)
			biome_label.text += " — prochain : %.0f m" % (500.0 - biome_progress)
			biome_bar.value = biome_progress / 500.0 * 100.0
	if is_instance_valid(milestone_label) and is_instance_valid(milestone_bar):
		var next_milestone: Dictionary = {}
		for milestone in MILESTONES:
			if not milestone_claimed.has(int(milestone.distance)):
				next_milestone = milestone
				break
		if next_milestone.is_empty():
			milestone_label.text = "SERMENTS : tous accomplis pour cette ascension."
			milestone_bar.value = 100.0
		else:
			var target_distance := float(next_milestone.distance)
			var previous_distance := 0.0
			for milestone in MILESTONES:
				if int(milestone.distance) < int(target_distance):
					previous_distance = float(milestone.distance)
			var span := maxf(1.0, target_distance - previous_distance)
			var progress := clampf((distance_m - previous_distance) / span, 0.0, 1.0)
			milestone_label.text = "SERMENT : %s — %.0f / %.0f m\nRécompense : %.0f Foi · %d éclats" % [str(next_milestone.name), distance_m, target_distance, float(next_milestone.effort) + float(next_milestone.knowledge) * KNOWLEDGE_TO_FAITH, int(next_milestone.fragments)]
			if milestone_notice != "":
				milestone_label.text += "\n" + milestone_notice
			milestone_bar.value = progress * 100.0
	if is_instance_valid(guardian_status_label) and is_instance_valid(guardian_progress_bar):
		var guardian_status := _guardian_trial_status()
		guardian_status_label.text = str(guardian_status.get("text", "GARDIENS"))
		guardian_progress_bar.value = float(guardian_status.get("progress", 0.0))
	var is_push_effective := _push_is_effective()
	if is_push_effective and heroic_burst_timer > 0.0:
		push_status_label.text = "SURSAUT HÉROÏQUE — la pierre cède"
		push_status_label.add_theme_color_override("font_color", Color("ffe08a"))
	elif is_push_effective and stamina < 18.0:
		push_status_label.text = "À BOUT DE FORCES — le rocher va glisser"
		push_status_label.add_theme_color_override("font_color", Color("e08a5c"))
	elif is_push_effective and rollback_speed > 0.05:
		push_status_label.text = "RAIDILLON — la fatalité pèse plus que tes bras"
		push_status_label.add_theme_color_override("font_color", Color("e08a5c"))
	elif is_push_effective:
		push_status_label.text = "POUSSÉE ACTIVE — " + ("plein élan" if push_momentum >= 75.0 else ("élan croissant" if push_momentum >= 30.0 else "la pierre résiste"))
		push_status_label.add_theme_color_override("font_color", Color("e6a56d"))
	elif bracing:
		push_status_label.text = "ROCHER CALÉ — tu reprends ton souffle"
		push_status_label.add_theme_color_override("font_color", Color("d7b27c"))
	elif rollback_speed > 0.05:
		push_status_label.text = "LE ROCHER RECULE — tiens Z pour pousser, S pour le retenir"
		push_status_label.add_theme_color_override("font_color", Color("e0705c"))
	elif exhausted:
		push_status_label.text = "ÉPUISÉ — Sisyphe reprend son souffle (%d %%)" % int(round(stamina / maxf(1.0, _max_stamina()) * 100.0))
		push_status_label.add_theme_color_override("font_color", Color("d97868"))
	else:
		push_status_label.text = "AU REPOS — progression automatique" if physical_speed > 0.05 else "AU REPOS — le rocher tient, pousse (clic / espace)"
		push_status_label.add_theme_color_override("font_color", Color("9cc6a0"))
	if ascent_phase == "fall":
		push_status_label.text = "AU PIED — tout est à refaire" if fall_impacted else "LE ROCHER DÉVALE — les dieux ont parlé"
		if is_instance_valid(cry) and cry.beats() > 0:
			push_status_label.text += "\n" + (RevoltCry.HINT + " · " if summit_count <= 1 else "") + cry.status_text()
		push_status_label.add_theme_color_override("font_color", Color("f6dfaa"))
	elif ascent_phase == "descent":
		push_status_label.text = "REDESCENTE — éclats : %d / %d · Q/D : se déplacer · Z : presser le pas" % [descent_collected, descent_total]
		push_status_label.add_theme_color_override("font_color", Color("e8c27a"))
	else:
		push_status_label.text += "\nTERRAIN : %s · SOMMET N°%d : %.0f / %.0f m" % [SlopeProfile.label_for(current_slope_kind), summit_count + 1, climb_position_m(), current_summit_m()]
		if memory_active:
			push_status_label.text += "\nMÉMOIRE DU CHEMIN — montée ×%.1f jusqu'à ton record (%.0f m)" % [_memory_force_multiplier(), distance_m]
	if is_instance_valid(prestige_button):
		# V15.34 : l'Offrande (ancien prestige qui effaçait tout) n'est plus proposée ;
		# le cycle sommet / chute est la seule remise à zéro.
		prestige_button.visible = false
		prestige_button.disabled = distance_m < 2000.0
		prestige_button.text = "Offrande — tout recommencer · +%d faveur" % maxi(1, int(floor(sqrt(distance_m / 1000.0))))
	for key_variant in upgrade_button_refs.keys():
		_refresh_tree_button(upgrade_button_refs[key_variant] as Button, str(key_variant), false)
	for key_variant in quick_button_refs.keys():
		_refresh_tree_button(quick_button_refs[key_variant] as Button, str(key_variant), true)
	if is_instance_valid(progression_tab):
		var ready_mark := "  ●" if progression_collapsed and _any_quick_purchase_ready() else ""
		progression_tab.text = ("◂ PROGRESSION · Tab" if progression_collapsed else "▸ REPLIER · Tab") + ready_mark
	_refresh_forge_ui()
	_refresh_fates_ui()
	_refresh_constructions_ui()
	if is_instance_valid(skill_tree_status):
		var unlocked := 0
		var ranks := 0
		for key_variant in Progression.NODES.keys():
			ranks += int(upgrade_levels.get(key_variant, 0))
			if Progression.lock_reason(upgrade_levels, str(key_variant)) == "":
				unlocked += 1
		skill_tree_status.text = "Nœuds accessibles : %d / %d    ·    Rangs arrachés : %d    ·    Foi : %s (+%.1f/s)    ·    Révolte disponible : %d" % [unlocked, Progression.NODES.size(), ranks, Progression.format_amount(effort), _passive_faith(), _available_revolt()]
	for choice_key_variant in specialization_button_refs.keys():
		var choice_key := str(choice_key_variant)
		var choice_button := specialization_button_refs[choice_key_variant] as Button
		var choice_names := {"champion":"CHAMPION", "engineer":"INGÉNIEUR", "chronicler":"CHRONIQUEUR", "oracle":"ÉLU DES DIEUX"}
		var choice_effects := {"champion":"+20 % poussée · +15 % récupération", "engineer":"+20 % force automatique", "chronicler":"+25 % savoir", "oracle":"+10 % force et savoir"}
		if specialization == choice_key:
			choice_button.text = "✓ %s\n%s\nCHOISI" % [choice_names[choice_key], choice_effects[choice_key]]
		else:
			choice_button.text = "%s\n%s" % [choice_names[choice_key], choice_effects[choice_key]]
		choice_button.disabled = specialization != "" or distance_m < 500.0
	if is_instance_valid(specialization_mastery_button):
		var mastery_names := {"champion":"Volonté de fer — -25 % de dépense d’endurance", "engineer":"Réseau mécanique — +20 % force passive si assistant + treuil", "chronicler":"Mémoire vivante — +20 % production de savoir et +10 savoir par récit", "oracle":"Résonance divine — +12 % force active, passive et savoir"}
		var mastery_costs := {"champion":"60 savoir", "engineer":"18 éclats", "chronicler":"60 savoir", "oracle":"4 faveurs divines"}
		if specialization == "":
			specialization_mastery_button.text = "MAÎTRISE : choisis d’abord une spécialisation."
			specialization_mastery_button.disabled = true
		elif specialization_mastery:
			specialization_mastery_button.text = "MAÎTRISE ACQUISE — " + mastery_names[specialization]
			specialization_mastery_button.disabled = true
		else:
			var cost_ok := false
			match specialization:
				"champion", "chronicler": cost_ok = knowledge >= 60.0
				"engineer": cost_ok = stone_fragments >= 18
				"oracle": cost_ok = divine_favor - divine_favor_spent >= 4
			specialization_mastery_button.text = "MAÎTRISE (1 000 m) — %s · %s" % [mastery_names[specialization], mastery_costs[specialization]]
			specialization_mastery_button.disabled = distance_m < 1000.0 or not cost_ok
	if is_instance_valid(synergy_status):
		var active_synergies := _active_synergy_names()
		synergy_status.text = "SYNERGIES : " + (" · ".join(active_synergies) if not active_synergies.is_empty() else "aucune — combine les branches pour en débloquer")
		if automation_doctrine != "":
			var doctrine_names := {"traction":"Chaîne de traction (+28 % force passive)", "archive":"Cercle des archivistes (+30 % savoir)", "cooperative":"Atelier coopératif (+18 % force passive, +15 % récupération)"}
			synergy_status.text += "\nDOCTRINE ACTIVE : " + doctrine_names[automation_doctrine]
	for doctrine_key_variant in automation_doctrine_buttons.keys():
		var doctrine_key := str(doctrine_key_variant)
		var doctrine_button := automation_doctrine_buttons[doctrine_key_variant] as Button
		var doctrine_names := {"traction":"CHAÎNE DE TRACTION", "archive":"CERCLE DES ARCHIVISTES", "cooperative":"ATELIER COOPÉRATIF"}
		var doctrine_effects := {"traction":"+28 % force passive\nPrérequis : aide + treuil\nCoût : 12 éclats", "archive":"+30 % production de savoir\nPrérequis : aide + scribe\nCoût : 80 savoir", "cooperative":"+18 % force passive · +15 % récupération\nPrérequis : atelier Nv.2 + aide Nv.2 + treuil\nCoût : 18 éclats + 45 savoir"}
		var requirements_met := _automation_doctrine_requirements(doctrine_key)
		var cost_met := false
		match doctrine_key:
			"traction": cost_met = stone_fragments >= 12
			"archive": cost_met = knowledge >= 80.0
			"cooperative": cost_met = stone_fragments >= 18 and knowledge >= 45.0
		if automation_doctrine == doctrine_key:
			doctrine_button.text = "✓ " + doctrine_names[doctrine_key] + "\nDOCTRINE ACTIVE\n" + doctrine_effects[doctrine_key]
		elif automation_doctrine != "":
			doctrine_button.text = doctrine_names[doctrine_key] + "\nUne doctrine par ascension\n" + doctrine_effects[doctrine_key]
		else:
			doctrine_button.text = doctrine_names[doctrine_key] + "\n" + doctrine_effects[doctrine_key]
		doctrine_button.disabled = automation_doctrine != "" or distance_m < 1500.0 or not requirements_met or not cost_met
	for relic_key_variant in relic_button_refs.keys():
		var relic_key := str(relic_key_variant)
		var relic_button := relic_button_refs[relic_key_variant] as Button
		var relic_level := int(divine_relics[relic_key])
		var relic_cost := _relic_cost(relic_level)
		var relic_names := {"laurel":"COURONNE DU CONQUÉRANT", "hourglass":"SABLIER DES CYCLES", "tablet":"TABLETTE DE MÉMOIRE"}
		var relic_effects := {"laurel":"+2 % force active / rang", "hourglass":"+2 % force passive / rang", "tablet":"+2 % savoir / rang"}
		relic_button.text = "%s\nRang %d / 5 · %s\n%s" % [relic_names[relic_key], relic_level, relic_effects[relic_key], ("MAXIMUM ATTEINT" if relic_level >= 5 else ("Coût : %d faveur" % relic_cost))]
		relic_button.tooltip_text = "Relique permanente : %s. Déblocage après le premier prestige. Bonus conservé entre les ascensions." % relic_names[relic_key]
		relic_button.disabled = ascension_count < 1 or relic_level >= 5 or divine_favor - divine_favor_spent < relic_cost
	if is_instance_valid(divine_pact_status):
		var pact_names := {"":"Aucun pacte choisi", "zeus":"Zeus : +18 % poussée active, mais +20 % dépense d’endurance", "athena":"Athéna : +25 % savoir, mais −8 % poussée active", "hephaestus":"Héphaïstos : +20 % force automatique, mais −10 % récupération"}
		divine_pact_status.text = "PACTE ACTUEL — " + str(pact_names.get(divine_pact, "Aucun")) + ("\n" + _divine_pact_resonance_name() + "\nUn seul pacte par ascension ; il sera renouvelable après le prochain prestige." if divine_pact != "" else "\nChoisis une puissance contrepartie incluse. Le choix coûte 3 faveurs.")
	for pact_key_variant in divine_pact_buttons.keys():
		var pact_key := str(pact_key_variant)
		var pact_button := divine_pact_buttons[pact_key_variant] as Button
		var pact_names := {"zeus":"ZEUS", "athena":"ATHÉNA", "hephaestus":"HÉPHAÏSTOS"}
		var pact_effects := {"zeus":"+18 % actif · +20 % coût endurance", "athena":"+25 % savoir · −8 % actif", "hephaestus":"+20 % passif · −10 % récupération"}
		pact_button.text = "%s\n%s" % [pact_names[pact_key], pact_effects[pact_key]]
		pact_button.disabled = ascension_count < 1 or divine_pact != "" or divine_favor - divine_favor_spent < 3
	if is_instance_valid(divine_trial_status):
		var engineering_levels := _engineering_levels()
		var trial_lines := ["ÉPREUVES DE LA MONTAGNE — récompenses par ascension"]
		var mountain_specs := [
			{"key":"arms", "name":"Supplice du bras", "unlock":500.0, "progress":minf(lifetime_active_push_seconds, 30.0), "target":30.0, "unit":"s", "reward":1},
			{"key":"breath", "name":"Souffle des pins", "unlock":1000.0, "progress":minf(lifetime_stamina_recovered, 150.0), "target":150.0, "unit":"endurance", "reward":1},
			{"key":"ember", "name":"Cœur du brasier", "unlock":1500.0, "progress":minf(lifetime_high_momentum_seconds, 15.0), "target":15.0, "unit":"s d’élan", "reward":2},
			{"key":"craft", "name":"Mains du bâtisseur", "unlock":2000.0, "progress":float(mini(engineering_levels, 4)), "target":4.0, "unit":"niveaux", "reward":2}
		]
		for spec in mountain_specs:
			var key := str(spec.key)
			var completed := mountain_trials_claimed.has(key)
			var locked := distance_m < float(spec.unlock)
			var progress_text := "verrouillée à %.0f m" % float(spec.unlock) if locked else ("accomplie" if completed else "%.0f / %.0f %s" % [float(spec.progress), float(spec.target), str(spec.unit)])
			trial_lines.append("%s %s — %s · +%d faveur" % ["✓" if completed else "○", str(spec.name), progress_text, int(spec.reward)])
		trial_lines.append("ÉPREUVES DIVINES — +2 faveurs chacune, après le premier prestige")
		trial_lines.append("%s Épreuve des Titans : %.0f / 3 000 m" % ["✓" if divine_trials_claimed.has("titans") else "○", minf(distance_m, 3000.0)])
		trial_lines.append("%s Archives d’Athéna : %.0f / 120 savoir détenu" % ["✓" if divine_trials_claimed.has("athena") else "○", minf(knowledge, 120.0)])
		trial_lines.append("%s Forge d’Héphaïstos : %d / 4 niveaux d’ingénierie" % ["✓" if divine_trials_claimed.has("hephaestus") else "○", mini(engineering_levels, 4)])
		if ascension_count < 1:
			trial_lines.append("Débloquées après ton premier prestige.")
		divine_trial_status.text = "\n".join(trial_lines)
	for divine_key_variant in divine_button_refs.keys():
		var god_key := str(divine_key_variant).trim_prefix("divine_")
		var divine_node_button := divine_button_refs[divine_key_variant] as Button
		var divine_level := int(divine_blessings[god_key])
		var divine_cost := _divine_blessing_cost(divine_level)
		var divine_available := divine_favor - divine_favor_spent
		var god_names := {"zeus":"Foudre de Zeus", "athena":"Sagesse d’Athéna", "hephaestus":"Forge d’Héphaïstos"}
		var god_effects := {"zeus":"+0,45 force active", "athena":"+0,05 savoir / seconde", "hephaestus":"+0,20 force passive"}
		divine_node_button.text = "%s\nNiveau %d  ·  %s\nCoût : %d faveur divine" % [god_names[god_key], divine_level, god_effects[god_key], divine_cost]
		divine_node_button.tooltip_text = "%s\nNiveau actuel : %d → %d\nEffet : %s par niveau\nFaveur disponible : %d\nCoût : %d" % [god_names[god_key], divine_level, divine_level + 1, god_effects[god_key], divine_available, divine_cost]
		divine_node_button.disabled = divine_available < divine_cost

func _exchange_multiplier(kind: String) -> float:
	var multiplier := 1.0
	if specialization == "oracle":
		multiplier *= 1.05
	match specialization:
		"champion":
			if kind == "knowledge": multiplier *= 1.10
		"engineer":
			if kind == "effort": multiplier *= 1.15
		"chronicler":
			if kind == "fragments": multiplier *= 1.15
	if automation_doctrine == "traction" and kind == "effort": multiplier *= 1.05
	if automation_doctrine == "archive" and kind == "fragments": multiplier *= 1.08
	if automation_doctrine == "cooperative" and kind == "effort": multiplier *= 1.05
	if divine_pact == "zeus" and kind == "knowledge": multiplier *= 1.05
	if divine_pact == "athena" and kind == "fragments": multiplier *= 1.05
	if divine_pact == "hephaestus" and kind == "effort": multiplier *= 1.05
	return multiplier

func _exchange_effort_to_knowledge() -> void:
	if distance_m < 3000.0 or effort < 300.0:
		return
	effort -= 300.0
	var output := 20.0 * _exchange_multiplier("knowledge")
	knowledge += output
	chronicle_entries.append("%.0f m — Autel : 300 Foi convertis en %.0f savoir." % [distance_m, output])
	_play_sfx(purchase_sfx)
	_update_ui()
	_save_game()

func _exchange_knowledge_to_fragments() -> void:
	if distance_m < 3000.0 or knowledge < 60.0:
		return
	knowledge -= 60.0
	var output := maxi(1, roundi(15.0 * _exchange_multiplier("fragments")))
	stone_fragments += output
	chronicle_entries.append("%.0f m — Autel : 60 savoir convertis en %d éclats." % [distance_m, output])
	_play_sfx(purchase_sfx)
	_update_ui()
	_save_game()

func _exchange_fragments_to_effort() -> void:
	if distance_m < 3000.0 or stone_fragments < 30:
		return
	stone_fragments -= 30
	var output := 250.0 * _exchange_multiplier("effort")
	effort += output
	chronicle_entries.append("%.0f m — Autel : 30 éclats convertis en %.0f Foi." % [distance_m, output])
	_play_sfx(purchase_sfx)
	_update_ui()
	_save_game()

func _perform_prestige() -> void:
	if distance_m < 2000.0:
		return
	var gained := maxi(1, int(floor(sqrt(distance_m / 1000.0))))
	var specialization_trial_reward := 2 if _specialization_trial_completed() else 0
	var pact_resonance_reward := 2 if divine_pact != "" and _divine_pact_resonance() and distance_m >= 5000.0 else 0
	var infrastructure_levels := _engineering_levels()
	var zeus_devotion_gain := 1 if lifetime_active_push_seconds >= 300.0 and int(pantheon_devotion["zeus"]) < 20 else 0
	var athena_devotion_gain := 1 if lifetime_knowledge_generated >= 1500.0 and int(pantheon_devotion["athena"]) < 20 else 0
	var hephaestus_devotion_gain := 1 if infrastructure_levels >= 8 and int(pantheon_devotion["hephaestus"]) < 20 else 0
	pantheon_devotion["zeus"] = mini(20, int(pantheon_devotion["zeus"]) + zeus_devotion_gain)
	pantheon_devotion["athena"] = mini(20, int(pantheon_devotion["athena"]) + athena_devotion_gain)
	pantheon_devotion["hephaestus"] = mini(20, int(pantheon_devotion["hephaestus"]) + hephaestus_devotion_gain)
	var pantheon_devotion_gained := {"zeus":zeus_devotion_gain, "athena":athena_devotion_gain, "hephaestus":hephaestus_devotion_gain}
	if zeus_devotion_gain > 0: chronicle_entries.append("%.0f m — Dévotion à Zeus : rang permanent %d/20 (+0,5 %% poussée)." % [distance_m, int(pantheon_devotion["zeus"])])
	if athena_devotion_gain > 0: chronicle_entries.append("%.0f m — Dévotion à Athéna : rang permanent %d/20 (+0,5 %% savoir)." % [distance_m, int(pantheon_devotion["athena"])])
	if hephaestus_devotion_gain > 0: chronicle_entries.append("%.0f m — Dévotion à Héphaïstos : rang permanent %d/20 (+0,5 %% passif)." % [distance_m, int(pantheon_devotion["hephaestus"])])
	var ascension_record := {"number": ascension_count + 1, "distance": distance_m, "specialization": specialization, "mastery": specialization_mastery, "doctrine": automation_doctrine, "infrastructure": infrastructure_levels, "guardians_defeated": guardian_trials_claimed.duplicate(), "guardian_count": guardian_trials_claimed.size(), "pantheon_devotion": pantheon_devotion.duplicate(), "pantheon_devotion_gained": pantheon_devotion_gained, "apotheosis_claimed": apotheosis_claimed, "favor_gained": gained + specialization_trial_reward + pact_resonance_reward, "specialization_trial": specialization_trial_reward > 0, "divine_pact": divine_pact, "pact_resonance": _divine_pact_resonance(), "pact_resonance_reward": pact_resonance_reward}
	ascension_records.push_front(ascension_record)
	while ascension_records.size() > 12:
		ascension_records.pop_back()
	chronicle_entries.append("%.0f m — Registre : ascension #%d archivée (%s, %d niveaux d’infrastructure)." % [distance_m, ascension_count + 1, _specialization_name(), infrastructure_levels])
	if specialization != "" and ascension_legacy.has(specialization):
		ascension_legacy[specialization] = mini(10, int(ascension_legacy[specialization]) + 1)
		chronicle_entries.append("%.0f m — Héritage : la voie %s gagne un rang permanent (%d/10)." % [distance_m, specialization, ascension_legacy[specialization]])
	if specialization_trial_reward > 0:
		chronicle_entries.append("%.0f m — Épreuve de spécialisation accomplie : +2 faveurs divines permanentes pour cette ascension." % distance_m)
	if pact_resonance_reward > 0:
		chronicle_entries.append("%.0f m — Résonance du pacte divin : +2 faveurs de prestige supplémentaires." % distance_m)
	var total_prestige_reward := gained + specialization_trial_reward + pact_resonance_reward
	chronicle_entries.append("%.0f m — Prestige : les dieux accordent %d faveur(s) divine(s)." % [distance_m, total_prestige_reward])
	divine_favor += total_prestige_reward
	ascension_count += 1
	divine_trials_claimed.clear()
	mountain_trials_claimed.clear()
	guardian_trials_claimed.clear()
	guardian_trial_baselines.clear()
	lifetime_active_push_seconds = 0.0
	lifetime_knowledge_generated = 0.0
	lifetime_stamina_recovered = 0.0
	lifetime_high_momentum_seconds = 0.0
	distance_m = 0.0
	if is_instance_valid(boulder):
		boulder.global_position = Vector3(0.15, 1.84, -1.15)
		boulder.linear_velocity = Vector3.ZERO
		boulder.angular_velocity = Vector3.ZERO
		boulder.sleeping = false
		last_boulder_z = -1.15
		boulder_peak_z = -1.15
		boulder.freeze = false
	# Le cycle d'ascension repart du premier sommet.
	_clear_descent_shards()
	if is_instance_valid(cry):
		cry.cancel()
	if is_instance_valid(steles):
		steles.clear()
	ascent_phase = "climb"
	encounter = null
	summit_count = 0
	cycle_peak_z = -1.15
	memory_active = false
	physical_speed = 0.0
	var kept_faith := effort * minf(0.6, Progression.faith_kept_on_prestige(upgrade_levels) + Forge.faith_kept_bonus(amulet) + Fates.faith_kept(fate_ranks))
	if kept_faith > 0.0:
		chronicle_entries.append("%.0f m — Mémoire du rocher : %s Foi survit à l’Offrande." % [distance_m, Progression.format_amount(kept_faith)])
	effort = kept_faith
	knowledge = 0.0
	stone_fragments = 0
	next_fragment_distance = 100.0
	milestone_claimed.clear()
	milestone_notice = ""
	stamina = 100.0
	push_momentum = 0.0
	heroic_burst_timer = 0.0
	heroic_burst_cooldown = 0.0
	active_push = false
	push_power = 2.4 + float(divine_favor) * 0.08 + float(divine_blessings["zeus"]) * 0.45
	passive_power = 0.18 + float(divine_favor) * 0.12 + float(divine_blessings["hephaestus"]) * 0.20
	passive_knowledge = 0.04 + float(divine_favor) * 0.01 + float(divine_blessings["athena"]) * 0.05
	stamina_recovery = 7.0
	var keep_works := Progression.level_of(upgrade_levels, "rampe") > 0
	upgrade_levels = Progression.empty_levels()
	tools = Forge.empty_tools()
	tool_variants = Forge.empty_variants()
	amulet = ""
	if keep_works:
		chronicle_entries.append("La Rampe des Titans tient : cales et marches restent dans la montagne.")
	else:
		construction_state.cales = []
		construction_state.marches = []
	_rebuild_constructions()
	_apply_tool_visuals()
	specialization = ""
	specialization_mastery = false
	automation_doctrine = ""
	divine_pact = ""
	_rebuild_assistants()
	_rebuild_winches()
	_rebuild_scribe_station()
	if is_instance_valid(events):
		events.seen.clear()
	last_zone = 0
	if is_instance_valid(zone):
		zone.set_zone(0)
		zone.reset_guardians()
		_apply_zone_atmosphere(0)
	offline_summary = "Ascension #%d — Offrande accomplie. Faveur : +%d." % [ascension_count, gained]
	_play_sfx(prestige_sfx)
	_update_ui()
	_save_game()

func _show_event(data: Dictionary) -> void:
	event_title.text = str(data.get("title", "Un événement"))
	event_text.text = str(data.get("text", ""))
	for child in event_buttons.get_children():
		child.queue_free()
	for i in range(data.get("choices", []).size()):
		var button := Button.new()
		button.text = str(data.choices[i])
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_choose_event.bind(int(data.get("id", 0)), i))
		event_buttons.add_child(button)
	event_panel.visible = true
	active_push = false

func _choose_event(event_id: int, choice_index: int) -> void:
	var chosen_text := "Choix inconnu"
	if choice_index >= 0 and choice_index < event_buttons.get_child_count():
		var chosen_button := event_buttons.get_child(choice_index) as Button
		if is_instance_valid(chosen_button):
			chosen_text = chosen_button.text
	chronicle_entries.append("%.0f m — %s : %s" % [distance_m, event_title.text, chosen_text])
	if specialization == "chronicler" and specialization_mastery:
		knowledge += 10.0
	if chronicle_entries.size() > 40:
		chronicle_entries.pop_front()
	if is_instance_valid(chronicle_panel) and chronicle_panel.visible:
		_refresh_chronicle()
	match event_id:
		1:
			if choice_index == 0: effort += 20.0
			else: knowledge += 5.0
		2:
			if choice_index == 0:
				knowledge += 12.0
				passive_power += 0.08
			else: effort += 35.0
		3:
			if choice_index == 0: push_power += 1.0
			else: knowledge += 18.0
		4:
			if choice_index == 0: effort += 80.0
			else: knowledge += 30.0
		5:
			if choice_index == 0:
				stamina = _max_stamina()
				stamina_recovery += 0.8
			else:
				knowledge += 45.0
				passive_knowledge += 0.03
		6:
			if choice_index == 0:
				passive_power += 0.18
				stone_fragments += 3
			else:
				push_power += 1.4
				effort += 100.0
		7:
			if choice_index == 0:
				revolt += 1
				push_power += 0.08
				passive_power += 0.12
			else:
				knowledge += 70.0
				passive_knowledge += 0.04
		8:
			if choice_index == 0:
				revolt += 2
				push_power += 0.16
				passive_power += 0.24
				passive_knowledge += 0.02
			else:
				stamina = _max_stamina()
				effort += 250.0
		9:
			if choice_index == 0:
				revolt += 3
			else:
				knowledge += 120.0
				passive_knowledge += 0.08
		10:
			if choice_index == 0:
				push_power += 2.0
				effort += 200.0
			else:
				passive_power += 0.65
				stone_fragments += 6
		11:
			if choice_index == 0:
				revolt += 4
			else:
				knowledge += 180.0
				passive_knowledge += 0.12
		12:
			if choice_index == 0:
				passive_power += 1.1
				stone_fragments += 12
			else:
				push_power += 3.0
				effort += 350.0
		13:
			if choice_index == 0:
				revolt += 5
				passive_knowledge += 0.20
			else:
				push_power += 4.0
				passive_power += 1.4
		14:
			if choice_index == 0:
				revolt += 6
				passive_power += 0.8
			else:
				knowledge += 260.0
				passive_knowledge += 0.22
		15:
			if choice_index == 0:
				passive_power += 2.0
				stone_fragments += 20
			else:
				push_power += 5.0
				effort += 500.0
		16:
			if choice_index == 0:
				revolt += 7
			else:
				knowledge += 320.0
				passive_knowledge += 0.30
		17:
			if choice_index == 0:
				revolt += 8
				passive_knowledge += 0.35
			else:
				push_power += 6.0
				passive_power += 3.0
		18:
			var workshop_level := int(upgrade_levels.get("machinerie", 0))
			if choice_index == 0:
				passive_power += 2.2 if workshop_level >= 3 else 1.1
				stone_fragments += 18 if workshop_level >= 3 else 9
			else:
				knowledge += 420.0
				passive_knowledge += 0.38
		19:
			if choice_index == 0:
				match automation_doctrine:
					"traction":
						passive_power += 2.0
					"archive":
						knowledge += 500.0
						passive_knowledge += 0.45
					"cooperative":
						passive_power += 1.2
						stamina_recovery += 1.0
					_:
						push_power += 2.5
						passive_power += 0.8
			else:
				revolt += 5
		20:
			var network_level := int(upgrade_levels.get("atelier", 0)) + 2 * int(upgrade_levels.get("machinerie", 0))
			if choice_index == 0:
				knowledge += 650.0
				passive_knowledge += 0.55
				stamina_recovery += 0.5 if network_level >= 8 else 0.25
			else:
				push_power += 8.0 if network_level >= 8 else 5.0
				passive_power += 4.0 if network_level >= 8 else 2.0
		21:
			if choice_index == 0:
				match divine_pact:
					"zeus": push_power += 12.0
					"athena":
						knowledge += 900.0
						passive_knowledge += 0.70
					"hephaestus": passive_power += 6.0
					_:
						push_power += 4.0
						passive_power += 2.0
						knowledge += 250.0
			else:
				revolt += 6
		22:
			if choice_index == 0:
				stamina = _max_stamina()
				stamina_recovery += 1.5
				push_momentum = 100.0
			else:
				knowledge += 1200.0
				passive_knowledge += 0.8
		23:
			if choice_index == 0:
				revolt += 10
				if divine_pact == "zeus":
					push_power += 8.0
				elif divine_pact == "athena":
					passive_knowledge += 0.6
				elif divine_pact == "hephaestus":
					passive_power += 5.0
				else:
					push_power += 3.0
					passive_power += 2.0
			else:
				stone_fragments += 120
				knowledge += 1500.0
		24:
			if choice_index == 0:
				push_power += 15.0
				passive_power += 8.0
			else:
				revolt += 12
				passive_knowledge += 1.0
	event_panel.visible = false
	_play_sfx(event_sfx)
	# Si une progression hors ligne a franchi plusieurs zones, les événements
	# manquants sont présentés un par un après chaque choix, sans en perdre.
	if is_instance_valid(events):
		events.try_trigger(last_zone, self)
	_update_ui()
	_save_game()

func _save_game() -> void:
	var data := {"divine_pact": divine_pact, "ascension_count": ascension_count, "ascension_legacy": ascension_legacy, "ascension_records": ascension_records, "divine_relics": divine_relics, "divine_trials_claimed": divine_trials_claimed, "mountain_trials_claimed": mountain_trials_claimed, "guardian_trials_claimed": guardian_trials_claimed, "guardian_trial_baselines": guardian_trial_baselines, "upgrade_purchase_mode": upgrade_purchase_mode, "pantheon_devotion": pantheon_devotion, "apotheosis_claimed": apotheosis_claimed, "lifetime_knowledge_generated": lifetime_knowledge_generated, "lifetime_active_push_seconds": lifetime_active_push_seconds, "lifetime_stamina_recovered": lifetime_stamina_recovered, "lifetime_high_momentum_seconds": lifetime_high_momentum_seconds, "tutorial_seen": tutorial_seen, "shadows_enabled": shadows_enabled, "fullscreen_enabled": fullscreen_enabled, "audio_volume_step": audio_volume_step, "quality_preset": quality_preset, "fps_cap": fps_cap, "heroic_burst_cooldown": heroic_burst_cooldown, "specialization": specialization, "specialization_mastery": specialization_mastery, "automation_doctrine": automation_doctrine, "distance_m": distance_m, "summit_count": summit_count, "climb_position_m": climb_position_m(), "effort": effort, "knowledge": knowledge, "divine_favor": divine_favor, "divine_favor_spent": divine_favor_spent, "divine_blessings": divine_blessings, "stone_fragments": stone_fragments, "stamina": stamina, "push_momentum": push_momentum, "upgrade_levels": upgrade_levels, "tools": tools, "tool_variants": tool_variants, "amulet": amulet, "fate_ranks": fate_ranks, "constructions": construction_state, "revolt": revolt, "revolt_spent": revolt_spent, "gods_bored": gods_bored, "own_fall": own_fall, "seen_events": events.seen if is_instance_valid(events) else {}, "push_power": push_power, "passive_power": passive_power, "passive_knowledge": passive_knowledge, "stamina_recovery": stamina_recovery, "milestones_claimed": milestone_claimed, "chronicle_entries": chronicle_entries, "heroic_charges": heroic.to_save(), "saved_at": int(Time.get_unix_time_from_system())}
	if is_instance_valid(rites):
		data["rites"] = rites.to_save()
	if is_instance_valid(hazards):
		data["path"] = hazards.to_save()
	data["furrow"] = furrow.to_save(distance_m)
	if is_instance_valid(cry):
		data["cry"] = cry.to_save()
	var temp_path := SAVE_PATH + ".tmp"
	var temp_file := FileAccess.open(temp_path, FileAccess.WRITE)
	if temp_file == null:
		push_warning("Impossible d’ouvrir le fichier temporaire de sauvegarde.")
		return
	temp_file.store_string(JSON.stringify(data))
	temp_file.flush()
	temp_file.close()
	var save_absolute := ProjectSettings.globalize_path(SAVE_PATH)
	var temp_absolute := ProjectSettings.globalize_path(temp_path)
	var backup_path := SAVE_PATH + ".bak"
	var backup_absolute := ProjectSettings.globalize_path(backup_path)
	if FileAccess.file_exists(SAVE_PATH):
		if FileAccess.file_exists(backup_path):
			DirAccess.remove_absolute(backup_absolute)
		var backup_error := DirAccess.rename_absolute(save_absolute, backup_absolute)
		if backup_error != OK:
			push_warning("La sauvegarde précédente n’a pas pu être déplacée vers le backup.")
			return
	var save_error := DirAccess.rename_absolute(temp_absolute, save_absolute)
	if save_error != OK:
		if FileAccess.file_exists(backup_path):
			DirAccess.rename_absolute(backup_absolute, save_absolute)
		push_warning("Échec du remplacement de la sauvegarde ; restauration du backup tentée.")

# V15.84 — lectures tolérantes : une clé au mauvais type retombe sur sa valeur par défaut,
# sans erreur de script ; une sauvegarde saine se lit exactement comme avant.
func _save_bool(parsed: Dictionary, key: String, default_value: bool) -> bool:
	var value = parsed.get(key, default_value)
	if value is bool:
		return value
	if value is int or value is float:
		return value != 0
	return default_value

func _save_dict(parsed: Dictionary, key: String) -> Dictionary:
	var value = parsed.get(key, {})
	return value if value is Dictionary else {}

func _load_game() -> void:
	# V15.40 : user:// ne dépend plus de la version ; au premier lancement, on reprend
	# la partie restée dans un ancien dossier versionné (copie, rien n'est effacé).
	# Pas pendant les tests headless (-s), qui ne doivent pas lire la vraie partie.
	if get_tree() != null and get_tree().get_script() == null:
		var imported := SaveMigration.import_legacy(SAVE_PATH)
		if imported != "":
			print("Sauvegarde reprise depuis l'ancien dossier : " + imported)
	var parsed: Dictionary = {}
	var loaded_backup := false
	for candidate_path in [SAVE_PATH, SAVE_PATH + ".bak"]:
		if not FileAccess.file_exists(candidate_path):
			continue
		var candidate_file := FileAccess.open(candidate_path, FileAccess.READ)
		if candidate_file == null:
			continue
		var candidate_data = JSON.parse_string(candidate_file.get_as_text())
		candidate_file.close()
		if typeof(candidate_data) == TYPE_DICTIONARY:
			parsed = candidate_data
			loaded_backup = candidate_path != SAVE_PATH
			break
	if parsed.is_empty():
		last_boulder_z = boulder.global_position.z
		boulder_peak_z = last_boulder_z
		cycle_peak_z = last_boulder_z
		return
	if loaded_backup:
		print("Sauvegarde principale invalide : restauration depuis le backup.")
	quality_preset = clampi(int(parsed.get("quality_preset", 1)), 0, 2)
	fps_cap = int(parsed.get("fps_cap", 120))
	if not [0, 60, 120, 240].has(fps_cap):
		fps_cap = 120
	tutorial_seen = _save_bool(parsed, "tutorial_seen", false)
	if is_instance_valid(rites):
		rites.load_from(parsed.get("rites", {}))
	if is_instance_valid(hazards):
		hazards.load_from(parsed.get("path", {}))
	if is_instance_valid(cry):
		cry.load_from(parsed.get("cry", {}))
	shadows_enabled = _save_bool(parsed, "shadows_enabled", true)
	fullscreen_enabled = _save_bool(parsed, "fullscreen_enabled", false)
	audio_volume_step = clampi(int(parsed.get("audio_volume_step", 2)), 0, 3)
	heroic_burst_cooldown = clampf(float(parsed.get("heroic_burst_cooldown", 0.0)), 0.0, 35.0)
	divine_pact = str(parsed.get("divine_pact", ""))
	if divine_pact not in ["", "zeus", "athena", "hephaestus"]:
		divine_pact = ""
	specialization = str(parsed.get("specialization", "")) if parsed.get("specialization", "") is String else ""
	if not specialization in ["", "champion", "engineer", "chronicler", "oracle"]:
		specialization = ""
	specialization_mastery = _save_bool(parsed, "specialization_mastery", false)
	automation_doctrine = str(parsed.get("automation_doctrine", ""))
	if automation_doctrine not in ["", "traction", "archive", "cooperative"]:
		automation_doctrine = ""
	distance_m = float(parsed.get("distance_m", 0.0))
	# V15.9 : position dans le cycle (anciennes sauvegardes : au record, sommets déjà dépassés comptés).
	var loaded_position := clampf(float(parsed.get("climb_position_m", distance_m)), 0.0, distance_m)
	summit_count = maxi(0, int(parsed.get("summit_count", AscentCycle.summits_below(distance_m))))
	furrow.load_from(parsed.get("furrow", null), distance_m)
	furrow_dirty = true
	ascent_phase = "climb"
	effort = float(parsed.get("effort", 0.0))
	knowledge = float(parsed.get("knowledge", 0.0))
	divine_favor = int(parsed.get("divine_favor", 0))
	divine_favor_spent = int(parsed.get("divine_favor_spent", 0))
	ascension_count = maxi(0, int(parsed.get("ascension_count", 0)))
	ascension_records.clear()
	for record_variant in parsed.get("ascension_records", []):
		if typeof(record_variant) == TYPE_DICTIONARY:
			ascension_records.append(record_variant)
	while ascension_records.size() > 12:
		ascension_records.pop_back()
	var saved_legacy: Dictionary = _save_dict(parsed, "ascension_legacy")
	for legacy_key in ascension_legacy.keys():
		ascension_legacy[legacy_key] = clampi(int(saved_legacy.get(legacy_key, 0)), 0, 10)
	var saved_relics: Dictionary = _save_dict(parsed, "divine_relics")
	for relic_key in divine_relics.keys():
		divine_relics[relic_key] = clampi(int(saved_relics.get(relic_key, 0)), 0, 5)
	divine_trials_claimed.clear()
	for trial_key in parsed.get("divine_trials_claimed", []):
		if str(trial_key) in ["titans", "athena", "hephaestus"]:
			divine_trials_claimed.append(str(trial_key))
	mountain_trials_claimed.clear()
	for trial_key in parsed.get("mountain_trials_claimed", []):
		if str(trial_key) in ["arms", "breath", "ember", "craft"]:
			mountain_trials_claimed.append(str(trial_key))
	guardian_trials_claimed.clear()
	for guardian_key in parsed.get("guardian_trials_claimed", []):
		if str(guardian_key) in ["atlas", "cerberus", "athena", "hades"]:
			guardian_trials_claimed.append(str(guardian_key))
	apotheosis_claimed = _save_bool(parsed, "apotheosis_claimed", false)
	var saved_pantheon_devotion: Dictionary = _save_dict(parsed, "pantheon_devotion")
	for god_key in ["zeus", "athena", "hephaestus"]:
		pantheon_devotion[god_key] = clampi(int(saved_pantheon_devotion.get(god_key, 0)), 0, 20)
	lifetime_knowledge_generated = maxf(0.0, float(parsed.get("lifetime_knowledge_generated", 0.0)))
	upgrade_purchase_mode = str(parsed.get("upgrade_purchase_mode", "one"))
	if not ["one", "five", "max"].has(upgrade_purchase_mode):
		upgrade_purchase_mode = "one"
	guardian_trial_baselines.clear()
	var saved_guardian_baselines: Dictionary = _save_dict(parsed, "guardian_trial_baselines")
	for baseline_key in ["atlas", "cerberus", "athena", "hades"]:
		var baseline_value = saved_guardian_baselines.get(baseline_key, {})
		if typeof(baseline_value) == TYPE_DICTIONARY:
			guardian_trial_baselines[baseline_key] = baseline_value
	lifetime_active_push_seconds = maxf(0.0, float(parsed.get("lifetime_active_push_seconds", 0.0)))
	lifetime_stamina_recovered = maxf(0.0, float(parsed.get("lifetime_stamina_recovered", 0.0)))
	lifetime_high_momentum_seconds = maxf(0.0, float(parsed.get("lifetime_high_momentum_seconds", 0.0)))
	var saved_blessings: Dictionary = _save_dict(parsed, "divine_blessings")
	for god in divine_blessings.keys():
		divine_blessings[god] = int(saved_blessings.get(god, 0))
	stone_fragments = int(parsed.get("stone_fragments", 0))
	chronicle_entries.clear()
	for entry in parsed.get("chronicle_entries", []):
		chronicle_entries.append(str(entry))
	next_fragment_distance = (floor(distance_m / 100.0) + 1.0) * 100.0
	stamina = maxf(0.0, float(parsed.get("stamina", 100.0)))
	push_momentum = clampf(float(parsed.get("push_momentum", 0.0)), 0.0, 100.0)
	var saved_levels: Dictionary = _save_dict(parsed, "upgrade_levels")
	for key in upgrade_levels.keys():
		upgrade_levels[key] = clampi(int(saved_levels.get(key, 0)), 0, int(Progression.NODES[key].max) if Progression.NODES.has(key) else 1000)
	stamina = clampf(stamina, 0.0, _max_stamina())
	heroic.set_max(HeroicCharges.max_for(Progression.level_of(upgrade_levels, "rage")))
	heroic.load_from(parsed.get("heroic_charges", 0))
	var saved_tools: Dictionary = _save_dict(parsed, "tools")
	for slot in tools.keys():
		tools[slot] = clampi(int(saved_tools.get(slot, 0)), 0, Forge.MAX_TIER)
	var saved_variants = parsed.get("tool_variants", null)
	tool_variants = Forge.empty_variants()
	if typeof(saved_variants) == TYPE_DICTIONARY:
		for slot in tool_variants.keys():
			tool_variants[slot] = Forge.variant_of(saved_variants, slot)
	elif Forge.tier_of(tools, "mains") > 0:
		# V15.46 — Sauvegarde d'avant la Forge par verbes : les mains donnaient +12 % de
		# poussée par palier. Pour ne rien perdre, le même gain revient en rangs gratuits de
		# Coup juste (+6 % par coup parfait et par rang : deux rangs par palier).
		var free_ranks := 2 * Forge.tier_of(tools, "mains")
		upgrade_levels["frappe"] = mini(int(Progression.NODES.frappe.max), int(upgrade_levels.get("frappe", 0)) + free_ranks)
		chronicle_entries.append("La Forge a changé : tes mains forgées deviennent %d rang(s) gratuits de Coup juste." % free_ranks)
	amulet = str(parsed.get("amulet", ""))
	var saved_fates: Dictionary = _save_dict(parsed, "fate_ranks")
	for god in fate_ranks.keys():
		fate_ranks[god] = clampi(int(saved_fates.get(god, 0)), 0, Fates.MAX_RANK)
	gods_bored = _save_bool(parsed, "gods_bored", false)
	# Clé optionnelle (V15.59) : une partie déjà terminée sans elle verra la scène au sommet suivant.
	own_fall = _save_bool(parsed, "own_fall", false) and gods_bored
	construction_state = Constructions.sanitize(parsed.get("constructions", {}))
	var construction_saved_at := int(parsed.get("saved_at", 0))
	if construction_saved_at > 0:
		_advance_construction_clocks(clampf(float(Time.get_unix_time_from_system() - construction_saved_at), 0.0, 86400.0))
	if parsed.has("revolt"):
		revolt = maxi(0, int(parsed.get("revolt", 0)))
		revolt_spent = clampi(int(parsed.get("revolt_spent", 0)), 0, revolt)
	else:
		# Migration V15.9 : chaque ascension passée vaut 5 Révolte (pactes, reliques,
		# spécialisations et doctrines ne sont plus proposés).
		revolt = maxi(0, int(parsed.get("ascension_count", 0))) * 5
		revolt_spent = 0
	if not Forge.AMULETS.has(amulet):
		amulet = ""
	if parsed.has("push_power") and parsed.has("passive_power") and parsed.has("stamina_recovery"):
		push_power = float(parsed.get("push_power", 2.4))
		passive_power = float(parsed.get("passive_power", 0.18))
		passive_knowledge = float(parsed.get("passive_knowledge", 0.04 + float(divine_favor) * 0.01))
		stamina_recovery = float(parsed.get("stamina_recovery", 7.0))
	else:
		push_power = 2.4 + float(divine_favor) * 0.08 + float(upgrade_levels["arms"]) * 0.75 + float(divine_blessings["zeus"]) * 0.45
		passive_power = 0.18 + float(divine_favor) * 0.12 + float(upgrade_levels["method"]) * 0.12 + float(upgrade_levels["stonework"]) * 0.18 + float(upgrade_levels["assistant"]) * 0.22 + float(upgrade_levels["winch"]) * 0.42 + float(divine_blessings["hephaestus"]) * 0.20
		passive_knowledge = 0.04 + float(divine_favor) * 0.01 + float(upgrade_levels["scribe"]) * 0.12 + float(divine_blessings["athena"]) * 0.05
		stamina_recovery = 7.0 + float(upgrade_levels["rest"]) * 2.5
	_migrate_legacy_nodes()
	milestone_claimed.clear()
	for milestone_value in parsed.get("milestones_claimed", []):
		milestone_claimed.append(int(milestone_value))
	var saved_at := int(parsed.get("saved_at", 0))
	if saved_at > 0:
		var elapsed := clampf(float(Time.get_unix_time_from_system() - saved_at), 0.0, 28800.0)
		heroic_burst_cooldown = maxf(0.0, heroic_burst_cooldown - elapsed)
		if elapsed >= 60.0:
			var previous_distance := distance_m
			# V15.5 : même règle qu'en jeu (vitesse mesurée, raidillons infranchissables sans force suffisante).
			# V15.9 : moitié du rythme en ligne, arrêt sous le sommet du cycle, Foi passive et savoir à 50 %.
			var climbed := SlopeProfile.offline_distance(loaded_position, passive_power * _passive_force_multiplier(), elapsed, _offline_cap_m(loaded_position))
			loaded_position += climbed
			var offline_gain := maxf(0.0, loaded_position - distance_m)
			var memory_meters := climbed - offline_gain
			# V15.35 : la production de savoir est comptée dans la Foi sans pousser.
			var offline_knowledge := passive_knowledge * _knowledge_multiplier() * elapsed * SlopeProfile.OFFLINE_RATE
			distance_m += offline_gain
			var offline_faith := (offline_gain + memory_meters * _memory_faith_rate()) * _faith_per_meter(0.0, false) + _passive_faith() * elapsed * SlopeProfile.OFFLINE_RATE
			effort += offline_faith
			lifetime_knowledge_generated += offline_knowledge
			stone_fragments += maxi(0, int(floor(distance_m / 100.0)) - int(floor(previous_distance / 100.0)))
			# Le palier suivant doit tenir compte des mètres déjà gagnés hors ligne,
			# sinon le premier traitement en jeu attribue une seconde fois les mêmes éclats.
			next_fragment_distance = (floor(distance_m / 100.0) + 1.0) * 100.0
			offline_summary = "Hors ligne : +%.1f m gravis / +%s Foi" % [climbed, Progression.format_amount(offline_faith)]
			absence_report = {"elapsed": elapsed, "capped": float(Time.get_unix_time_from_system() - saved_at) > 28800.0,
				"climbed": climbed, "record_gain": offline_gain, "faith": offline_faith,
				"fragments": maxi(0, int(floor(distance_m / 100.0)) - int(floor(previous_distance / 100.0))),
				"stopped_at_summit": climbed > 0.0 and loaded_position >= _offline_cap_m(loaded_position - climbed) - 0.5,
				"altar_full": bool(construction_state.altar) and float(construction_state.altar_fill) >= 1.0,
				"reserve_full": bool(construction_state.reserve) and float(construction_state.reserve_fill) >= 1.0}
	_process_milestones()
	# V15.35 : le savoir d'une ancienne sauvegarde devient de la Foi (la clé reste lue).
	_melt_knowledge()
	_process_divine_trials()
	_process_mountain_trials()
	last_zone = int(distance_m / 500.0)
	if is_instance_valid(events):
		events.seen = _save_dict(parsed, "seen_events")
	if is_instance_valid(zone):
		zone.set_zone(last_zone)
	var restored_z := -1.15 - distance_m * WORLD_Z_PER_METER
	var position_z := -1.15 - clampf(loaded_position, 0.0, distance_m) * WORLD_Z_PER_METER
	var restored_surface := 0.6 + (1.0 - position_z) * CLIMB_SLOPE
	boulder.global_position = Vector3(0.15, restored_surface + 0.95, position_z)
	boulder.linear_velocity = Vector3.ZERO
	boulder.angular_velocity = Vector3.ZERO
	last_boulder_z = position_z
	cycle_peak_z = position_z
	boulder_peak_z = restored_z

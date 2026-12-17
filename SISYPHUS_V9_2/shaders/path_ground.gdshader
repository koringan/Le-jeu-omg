shader_type spatial;
// V15.34 — Terre battue du sentier (photo ambientCG Ground081, CC0) projetée
// en coordonnées monde, et « Sillon » : l'ornière creusée par les montées
// passées, lue dans une texture RG8 fournie par le gameplay (R = x du sillon
// sur ±rut_lane_max ramené à 0..1, G = profondeur 0..1, une tranche de
// rut_slice_m mètres de jeu par texel). Sans texture, l'effet est neutre.
// Purement visuel : ni la géométrie ni la collision ne changent.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_tex : hint_roughness_gray, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float uv_scale = 0.22;
uniform float roughness_base = 0.96;
uniform float specular_amount = 0.18;
uniform vec3 emission_color : source_color = vec3(0.0);
uniform float emission_energy = 0.0;

uniform sampler2D rut_tex : hint_default_black, filter_linear, repeat_disable;
uniform float rut_origin_m = 0.0;
uniform float rut_slice_m = 10.0;
uniform float rut_slices = 256.0;
uniform float rut_lane_max = 2.57;
uniform float rut_start_z = -1.15;
uniform float rut_z_per_m = 0.0792208;
uniform float rut_half_width = 0.95;

// V15.58 : bord du chemin irrégulier. Près du bord, la terre battue se fond
// dans la poussière du talus (edge_color) selon un bruit le long du chemin :
// plus de ligne droite entre le chemin et le terrain.
uniform vec3 edge_color : source_color = vec3(0.58, 0.51, 0.44);
uniform float edge_start = 3.0;
uniform float edge_end = 3.95;
uniform float edge_strength = 0.85;

varying vec3 world_pos;

float edge_hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

float edge_noise(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(edge_hash(i), edge_hash(i + 1.0), f);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = world_pos.xz * uv_scale;
	vec3 albedo = texture(albedo_tex, uv).rgb * tint.rgb;
	float rough = texture(roughness_tex, uv).r * roughness_base;

	// Sillon.
	float d_m = (rut_start_z - world_pos.z) / rut_z_per_m;
	float u = (d_m - rut_origin_m) / (rut_slice_m * rut_slices);
	float inside = step(0.0, u) * step(u, 1.0);
	vec2 rut = texture(rut_tex, vec2(clamp(u, 0.0, 1.0), 0.5)).rg;
	float rut_x = (rut.r * 2.0 - 1.0) * rut_lane_max;
	float dx = world_pos.x - rut_x;
	float band = 1.0 - smoothstep(rut_half_width * 0.45, rut_half_width, abs(dx));
	// V15.66 : sillon lisible en avant du rocher (« sillon invisible » en partie
	// réelle) sans creux noir juste derrière lui (« creux sombre sous le rocher ») :
	// la présence du sillon compte plus que sa profondeur ; un sillon érodé à 40 %
	// reste net, un sillon frais n'est guère plus sombre. Bourrelets de terre
	// claire rejetée de part et d'autre, traces de roulement dans l'axe.
	float depth = smoothstep(0.02, 0.25, rut.g) * (0.65 + 0.35 * rut.g) * inside;
	float core = band * depth;
	float wall = band * (1.0 - band) * 4.0 * depth;
	float bank = smoothstep(rut_half_width * 0.85, rut_half_width * 1.15, abs(dx)) * (1.0 - smoothstep(rut_half_width * 1.3, rut_half_width * 1.85, abs(dx))) * depth;
	float streaks = 0.5 + 0.5 * sin(dx * 46.0 + edge_noise(world_pos.z * 2.0) * 3.0);
	// Fond tassé plus sombre et plus lisse, bords ombrés, bourrelets clairs.
	albedo *= 1.0 - 0.26 * core - 0.14 * wall - 0.07 * core * streaks;
	albedo *= 1.0 + 0.22 * bank;
	rough = mix(rough, 0.55, core * 0.8);

	// Bord irrégulier : avancées de poussière et de gravier vers le milieu.
	float side_seed = world_pos.x > 0.0 ? 17.0 : 53.0;
	float wobble = (edge_noise(world_pos.z * 0.3 + side_seed) - 0.5) * 1.5
		+ (edge_noise(world_pos.z * 1.4 + side_seed * 2.0) - 0.5) * 0.5;
	float lum = dot(texture(albedo_tex, uv * 0.37 + vec2(0.31, 0.17)).rgb, vec3(0.2126, 0.7152, 0.0722));
	float edge_mask = smoothstep(edge_start + wobble, edge_end, abs(world_pos.x)) * edge_strength;
	albedo = mix(albedo, edge_color * (0.65 + 1.1 * lum), edge_mask);
	ALBEDO = albedo;
	ROUGHNESS = rough;
	SPECULAR = specular_amount + 0.12 * core;
	EMISSION = emission_color * emission_energy;
	// Parois du creux : la normale penche vers le milieu du sillon.
	vec3 tilt_world = vec3(-sign(dx) * (wall * 0.9 - bank * 0.35), 0.0, 0.0);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(tilt_world, 0.0)).xyz);
	NORMAL_MAP = texture(normal_tex, uv).rgb;
}

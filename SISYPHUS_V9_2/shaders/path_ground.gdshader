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
uniform float rut_half_width = 0.78;

varying vec3 world_pos;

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
	float depth = rut.g * inside;
	float core = band * depth;
	float wall = band * (1.0 - band) * 4.0 * depth;
	// Fond tassé plus sombre et plus lisse, bords ombrés.
	albedo *= 1.0 - 0.34 * core - 0.12 * wall;
	rough = mix(rough, 0.55, core * 0.8);

	ALBEDO = albedo;
	ROUGHNESS = rough;
	SPECULAR = specular_amount + 0.12 * core;
	EMISSION = emission_color * emission_energy;
	// Parois du creux : la normale penche vers le milieu du sillon.
	vec3 tilt_world = vec3(-sign(dx) * wall * 0.45, 0.0, 0.0);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(tilt_world, 0.0)).xyz);
	NORMAL_MAP = texture(normal_tex, uv).rgb;
}

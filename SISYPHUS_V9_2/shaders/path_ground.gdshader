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
// V15.90 : le Dévers (scripts/devers_marks.gd). R = force 0..1, G = côté
// (0 vallée x < 0, 1 paroi x > 0), une tranche de devers_slice_m mètres par texel.
// Rigoles d'orage en biais vers le côté bas, terre lavée et gravier au bord bas.
uniform sampler2D devers_tex : hint_default_black, filter_linear, repeat_disable;
uniform float devers_origin_m = 0.0;
uniform float devers_slice_m = 5.0;
uniform float devers_slices = 256.0;
uniform float devers_strength = 1.0;
uniform vec3 edge_color : source_color = vec3(0.58, 0.51, 0.44);
uniform float edge_start = 3.0;
uniform float edge_end = 3.95;
uniform float edge_strength = 0.85;
// 1 = le bord suit les langues de terre du talus (terrain avec path_spill).
uniform float spill_match = 1.0;
uniform vec3 spill_color : source_color = vec3(0.46, 0.36, 0.25);

// V16.05 : sentier lisible comme sur l'image de référence. Une trace de pas plus
// claire et plus lisse serpente au milieu ; hors de la trace, terre plus grossière et
// gravier ; grandes taches de poussière ; par endroits, restes d'un dallage antique
// (dalles de calcaire à demi enfouies, joints de terre, dalles manquantes).
uniform float worn_strength = 1.0;
uniform float paving_strength = 1.0;
uniform vec3 paving_color : source_color = vec3(0.72, 0.66, 0.57);

varying vec3 world_pos;

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x),
		mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Dalles : distance au germe le plus proche, au second, et tirage de la dalle.
vec3 slabs(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	float d1 = 8.0;
	float d2 = 8.0;
	float id = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = vec2(hash2(i + g), hash2(i + g + 17.3)) * 0.7 + 0.15;
			vec2 r = g + o - f;
			float d = dot(r, r);
			if (d < d1) {
				d2 = d1;
				d1 = d;
				id = hash2(i + g + 3.7);
			} else if (d < d2) {
				d2 = d;
			}
		}
	}
	return vec3(sqrt(d1), sqrt(d2), id);
}

float edge_hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

float edge_noise(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(edge_hash(i), edge_hash(i + 1.0), f);
}

// V16.16 : même portée que les langues de terre du talus
// (shaders/mountain_terrain.gdshader, path_spill) ; garder les deux identiques.
float spill_reach(float z, float side_seed) {
	return 0.2 + 1.9 * edge_noise(z * 0.09 + side_seed) + 0.5 * edge_noise(z * 0.43 + side_seed + 11.0);
}

// Gravier lavé : taches claires tirées de la photo du sol, à une autre échelle.
float lum_pebbles(vec2 uv) {
	return dot(texture(albedo_tex, uv * 2.3 + vec2(0.47, 0.11)).rgb, vec3(0.2126, 0.7152, 0.0722)) * 1.6;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = world_pos.xz * uv_scale;
	vec3 albedo = texture(albedo_tex, uv).rgb * tint.rgb;
	float rough = texture(roughness_tex, uv).r * roughness_base;

	// Trace de pas : bande claire et tassée qui serpente au milieu du sentier.
	float track_x = (edge_noise(world_pos.z * 0.07 + 3.0) - 0.5) * 1.8;
	float worn = (1.0 - smoothstep(0.6, 1.5, abs(world_pos.x - track_x))) * worn_strength;
	float macro = value_noise(world_pos.xz * vec2(0.3, 0.1) + 5.0);
	float coarse = smoothstep(0.6, 0.85, lum_pebbles(uv * 0.7)) * (1.0 - worn);
	albedo *= (0.9 + 0.18 * macro) * (1.0 + 0.13 * worn - 0.05 * (1.0 - worn) + 0.22 * coarse);
	rough = mix(rough, rough * 0.85, worn);

	// Restes de dallage, par plaques, effacés au loin pour ne pas fourmiller.
	vec2 slab_p = world_pos.xz * vec2(1.05, 0.8);
	vec3 slab = slabs(slab_p);
	float slab_aa = length(fwidth(slab_p));
	float patch = smoothstep(0.58, 0.68, value_noise(world_pos.xz * vec2(0.11, 0.045) + 12.5));
	float present = step(0.3, slab.z) * patch * (1.0 - smoothstep(2.9, 3.6, abs(world_pos.x)));
	float gap = slab.y - slab.x;
	float stone = smoothstep(0.05, 0.11 + slab_aa, gap) * present * (1.0 - smoothstep(0.25, 0.6, slab_aa)) * paving_strength;
	float joint = (1.0 - smoothstep(0.02, 0.09 + slab_aa, gap)) * present * (1.0 - smoothstep(0.25, 0.6, slab_aa)) * paving_strength;
	float slab_lum = dot(texture(albedo_tex, uv * 1.7 + vec2(slab.z * 3.0)).rgb, vec3(0.2126, 0.7152, 0.0722));
	// Dalles usées : plus claires au milieu de la trace, salies de terre au bord.
	vec3 slab_color = paving_color * (0.55 + 0.75 * slab_lum) * (0.84 + 0.16 * slab.z) * (0.92 + 0.12 * worn);
	// Terre tassée sur les bords des dalles, plus propre au milieu.
	float slab_core = smoothstep(0.08, 0.22, gap);
	albedo = mix(albedo, slab_color, stone * (0.4 + 0.38 * slab_core));
	albedo *= 1.0 - 0.3 * joint - 0.1 * stone * (1.0 - slab_core);
	rough = mix(rough, 0.72, stone * 0.6);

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

	// Dévers : rigoles en biais qui descendent vers le côté bas (vers +z, l'aval),
	// d'autant plus marquées qu'on s'approche du bord bas ; le gravier lavé
	// s'amasse le long de ce bord. Effacées au loin (fwidth) pour ne pas fourmiller.
	float dvu = (d_m - devers_origin_m) / (devers_slice_m * devers_slices);
	vec2 dv = texture(devers_tex, vec2(clamp(dvu, 0.0, 1.0), 0.5)).rg * step(0.0, dvu) * step(dvu, 1.0);
	// Racine : une pente se lit déjà bien, un raidillon un peu plus.
	float lean = sqrt(dv.r) * devers_strength;
	float low_side = dv.g > 0.5 ? 1.0 : -1.0;
	float across = clamp(world_pos.x * low_side / edge_end, -1.0, 1.0);
	float low_w = smoothstep(-0.5, 1.0, across) * (1.0 - smoothstep(0.92, 1.05, abs(world_pos.x) / edge_end));
	float rill_period = 1.7;
	float rill_phase = (world_pos.z - world_pos.x * low_side * 0.95
		+ (edge_noise(world_pos.x * 1.1 + world_pos.z * 0.3) - 0.5) * 0.6) / rill_period;
	float rill_aa = fwidth(rill_phase);
	float rill_d = abs(fract(rill_phase) - 0.5) * 2.0;
	float rill = 1.0 - smoothstep(0.11, 0.17 + rill_aa * 2.0, rill_d);
	float lip = (1.0 - smoothstep(0.2, 0.32 + rill_aa * 2.0, rill_d)) - rill;
	// Les rigoles naissent vers le côté haut et s'élargissent vers le bas.
	float rill_break = smoothstep(0.15, 0.45, edge_noise(world_pos.x * 0.55 + floor(rill_phase) * 7.31) + across * 0.25);
	float rill_w = lean * (0.45 + 0.55 * low_w) * rill_break * (1.0 - smoothstep(0.12, 0.45, rill_aa));
	float grit = smoothstep(0.5, 0.8, lum_pebbles(uv)) * smoothstep(0.45, 0.95, across) * lean;
	albedo *= 1.0 - 0.5 * rill * rill_w;
	albedo *= 1.0 + 0.28 * lip * rill_w + 0.25 * grit;
	// Côté haut plus clair, côté bas lavé et plus sombre.
	albedo *= 1.0 - 0.11 * lean * across;
	rough = mix(rough, 1.0, 0.4 * rill * rill_w);

	// Bord irrégulier : avancées de poussière et de gravier vers le milieu.
	float side_seed = world_pos.x > 0.0 ? 17.0 : 53.0;
	float wobble = (edge_noise(world_pos.z * 0.3 + side_seed) - 0.5) * 1.5
		+ (edge_noise(world_pos.z * 1.4 + side_seed * 2.0) - 0.5) * 0.5;
	float lum = dot(texture(albedo_tex, uv * 0.37 + vec2(0.31, 0.17)).rgb, vec3(0.2126, 0.7152, 0.0722));
	float edge_mask = smoothstep(edge_start + wobble, edge_end, abs(world_pos.x)) * edge_strength;
	// Là où la terre du chemin déborde sur le talus, le bord prend la teinte de ces
	// langues de terre (sans le gravier de la photo) au lieu d'un liseré clair : la
	// limite visible passe sur le talus, irrégulière, et plus au bord du terrain.
	float spill_here = smoothstep(0.25, 0.6, spill_reach(world_pos.z, world_pos.x > 0.0 ? 0.0 : 37.0)) * spill_match;
	vec3 edge_target = mix(edge_color, spill_color, spill_here);
	albedo = mix(albedo, edge_target * (0.65 + 1.1 * lum), edge_mask);
	ALBEDO = albedo;
	ROUGHNESS = rough;
	SPECULAR = specular_amount + 0.12 * core;
	EMISSION = emission_color * emission_energy;
	// Parois du creux : la normale penche vers le milieu du sillon.
	vec3 tilt_world = vec3(-sign(dx) * (wall * 0.9 - bank * 0.35) + low_side * 0.12 * lean, 0.0, 0.0);
	// Creux des rigoles : la normale penche vers l'aval de chaque rigole.
	tilt_world.z += rill * rill_w * 0.35;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(tilt_world, 0.0)).xyz);
	NORMAL_MAP = texture(normal_tex, uv).rgb;
	// V16.16 : le relief du gravier s'efface avec le bord, comme sa couleur ; sinon
	// il s'arrête net au bord du terrain et trace une ligne droite.
	NORMAL_MAP_DEPTH = 1.0 - 0.85 * edge_mask;
}

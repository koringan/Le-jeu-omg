shader_type spatial;
// V16.0 — Matériau unifié du terrain, des falaises et des blocs rocheux.
// Compatible renderer Compatibility (GLES3) : uniquement des échantillonnages
// de textures et des calculs simples, sans fonctionnalité Forward+.
// - Projection triplanaire en coordonnées monde : plus d'étirement sur les pentes.
// - Mélange sol / roche piloté par la pente, avec un bord irrégulier.
// - Strates minérales calculées depuis l'élévation au-dessus de la route.
// - Une palette par biome (poussière ocre, humus et mousse, basalte et braises, marbre et neige).
render_mode cull_disabled;

uniform sampler2D detail_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_normal : hint_normal, filter_linear_mipmap, repeat_enable;
// V15.9 : textures photo PBR (ambientCG, CC0). Recolorées vers la palette du biome.
uniform sampler2D soil_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D soil_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float use_photo_textures = 1.0;
// 0 = couleurs photo d'origine, 1 = luminance photo × palette du biome.
uniform float photo_recolor = 0.2;
uniform float photo_soil_scale = 0.16;
uniform float photo_rock_scale = 0.09;

uniform vec4 soil_color : source_color = vec4(0.54, 0.44, 0.33, 1.0);
uniform vec4 dust_color : source_color = vec4(0.72, 0.6, 0.46, 1.0);
uniform vec4 rock_color : source_color = vec4(0.55, 0.48, 0.42, 1.0);
uniform vec4 rock_dark_color : source_color = vec4(0.29, 0.25, 0.22, 1.0);
uniform vec4 strata_color : source_color = vec4(0.66, 0.57, 0.48, 1.0);
uniform vec4 vegetation_color : source_color = vec4(0.42, 0.42, 0.26, 1.0);
uniform vec4 snow_color : source_color = vec4(0.86, 0.89, 0.93, 1.0);
uniform vec4 ember_color : source_color = vec4(1.0, 0.35, 0.12, 1.0);

uniform float vegetation_amount = 0.35;
uniform float snow_amount = 0.0;
uniform float ember_strength = 0.0;
uniform float ground_scale = 0.11;
uniform float rock_scale = 0.075;
// 0 = terrain naturel (pente), 1 = roche pure (falaises, blocs).
uniform float rock_bias = 0.0;
uniform float normal_strength = 0.65;
// 1 = multiplie l'albédo par la couleur de sommet / d'instance (occlusion, variations de blocs).
uniform float use_vertex_tint = 1.0;
// V16.16 : la terre du chemin déborde sur le talus en langues irrégulières, pour
// que le bord du terrain ne trace plus une ligne droite le long du sentier.
// 0 = désactivé (falaises, masse rocheuse) ; 1 = terrain qui borde le chemin.
uniform float path_spill = 0.0;
uniform vec3 path_spill_color : source_color = vec3(0.58, 0.51, 0.44);
// Pente de la route (tan 8°) : sert à mesurer l'élévation locale pour les strates.
uniform float slope_tan = 0.140541;

varying vec3 world_pos;

float spill_hash(float n) {
	return fract(sin(n * 127.1) * 43758.5453);
}

float spill_noise(float x) {
	float i = floor(x);
	float f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(spill_hash(i), spill_hash(i + 1.0), f);
}
varying vec3 world_nrm;

// Espace objet : la texture suit l'objet (rocher qui roule) au lieu du monde.
uniform bool object_space = false;

void vertex() {
	if (object_space) {
		world_pos = VERTEX;
		world_nrm = NORMAL;
	} else {
		world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		world_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	}
}

void fragment() {
	vec3 n = normalize(world_nrm);
	if (!FRONT_FACING) {
		n = -n;
	}
	vec3 blend_w = pow(abs(n), vec3(4.0));
	blend_w /= max(blend_w.x + blend_w.y + blend_w.z, 0.0001);

	// Roche : projection triplanaire.
	vec2 uv_x = world_pos.zy * rock_scale;
	vec2 uv_y = world_pos.xz * rock_scale;
	vec2 uv_z = world_pos.xy * rock_scale;
	vec4 rock_s = texture(detail_tex, uv_x) * blend_w.x
		+ texture(detail_tex, uv_y) * blend_w.y
		+ texture(detail_tex, uv_z) * blend_w.z;

	// Sol : projection verticale à deux échelles pour casser la répétition.
	vec4 g_fine = texture(detail_tex, world_pos.xz * ground_scale);
	vec4 g_macro = texture(detail_tex, world_pos.xz * ground_scale * 0.23 + vec2(0.37, 0.71));
	float macro = g_macro.a;

	float plane_y = 0.6 + (1.0 - world_pos.z) * slope_tan;
	float elevation = world_pos.y - plane_y;
	float edge = clamp((abs(world_pos.x) - 3.9) / 32.1, 0.0, 1.0);
	float steep = 1.0 - clamp(n.y, 0.0, 1.0);

	// Bord sol/roche irrégulier : la texture de fissures décale le seuil.
	// V15.32 : la roche nue commence vers 45° ; les talus plus doux restent
	// couverts de terre et d'herbe sèche (avant : roche dès 35°, talus « sable »).
	float rock_mask = smoothstep(0.27, 0.45, steep + (rock_s.g - 0.5) * 0.12 + (macro - 0.5) * 0.1);
	rock_mask = clamp(rock_mask + rock_bias, 0.0, 1.0);

	vec3 soil = mix(soil_color.rgb, dust_color.rgb, smoothstep(0.32, 0.78, g_macro.r));
	soil *= 0.74 + 0.48 * g_fine.r;
	// Photo du sol à deux échelles tournées : la répétition disparaît.
	vec2 soil_uv = world_pos.xz * photo_soil_scale;
	vec2 soil_uv_b = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8)) * world_pos.xz * photo_soil_scale * 0.37;
	vec3 soil_photo = mix(texture(soil_albedo, soil_uv).rgb, texture(soil_albedo, soil_uv_b).rgb, smoothstep(0.35, 0.65, macro));
	float soil_photo_lum = dot(soil_photo, vec3(0.2126, 0.7152, 0.0722));
	vec3 soil_recolored = soil_photo_lum / 0.28 * mix(soil_color.rgb, dust_color.rgb, smoothstep(0.32, 0.78, g_macro.r));
	soil = mix(soil, mix(soil_photo, soil_recolored, photo_recolor), use_photo_textures);
	// Poussière piétinée au bord du chemin.
	soil = mix(soil, dust_color.rgb * (0.9 + 0.2 * g_fine.b), (1.0 - smoothstep(0.0, 0.09, edge)) * 0.5);
	// V15.32 : prairie sèche plus couvrante, jusqu'au bord du sentier, en
	// plaques dorées et vert olive (DA, lot 5).
	float veg = smoothstep(0.4, 0.68, macro + (g_fine.b - 0.5) * 0.3)
		* (1.0 - smoothstep(0.2, 0.36, steep))
		* smoothstep(0.0, 0.05, edge)
		* vegetation_amount;
	vec3 veg_color = mix(vegetation_color.rgb, vegetation_color.rgb * vec3(1.3, 1.15, 0.82), smoothstep(0.35, 0.65, g_macro.g));
	soil = mix(soil, veg_color * (0.7 + 0.55 * g_fine.r), clamp(veg * 1.7, 0.0, 1.0));
	// V16.16 : langues de terre du sentier sur le talus (0,2 à 2,6 m), à deux
	// échelles le long du chemin, effrangées par le grain du sol.
	float spill_side = world_pos.x > 0.0 ? 0.0 : 37.0;
	// Même portée que spill_reach() dans shaders/path_ground.gdshader.
	float reach = 0.2 + 1.9 * spill_noise(world_pos.z * 0.09 + spill_side)
		+ 0.5 * spill_noise(world_pos.z * 0.43 + spill_side + 11.0);
	float spill_dx = abs(world_pos.x) - 3.9 + (g_fine.r - 0.5) * 0.7 + (macro - 0.5) * 0.5;
	float spill = (1.0 - smoothstep(reach - 0.3, reach + 0.3, spill_dx)) * path_spill;
	vec3 spill_soil = path_spill_color * (0.62 + 1.1 * soil_photo_lum) * (0.92 + 0.16 * g_fine.b);
	soil = mix(soil, spill_soil, spill);

	// Calcaire : grandes plaques claires, fissures fines et sombres, strates.
	float cracks = rock_s.g;
	float crack_line = 1.0 - smoothstep(0.04, 0.2, cracks);
	float strata_wave = sin(elevation * 1.9 + (rock_s.a - 0.5) * 3.2 + world_pos.z * 0.011);
	float strata = smoothstep(0.35, 0.9, strata_wave);
	float strata_groove = 1.0 - smoothstep(-0.98, -0.82, strata_wave);
	vec3 rock = mix(rock_color.rgb, strata_color.rgb, strata * 0.5);
	rock *= 0.78 + 0.36 * rock_s.b + (rock_s.r - 0.5) * 0.22;
	vec2 ruv_x = world_pos.zy * photo_rock_scale;
	vec2 ruv_y = world_pos.xz * photo_rock_scale;
	vec2 ruv_z = world_pos.xy * photo_rock_scale;
	vec3 rock_photo = texture(rock_albedo, ruv_x).rgb * blend_w.x
		+ texture(rock_albedo, ruv_y).rgb * blend_w.y
		+ texture(rock_albedo, ruv_z).rgb * blend_w.z;
	float rock_photo_lum = dot(rock_photo, vec3(0.2126, 0.7152, 0.0722));
	vec3 rock_recolored = rock_photo_lum / 0.42 * mix(rock_color.rgb, strata_color.rgb, strata * 0.5);
	rock = mix(rock, mix(rock_photo, rock_recolored, photo_recolor), use_photo_textures);
	rock = mix(rock, rock_dark_color.rgb, clamp(crack_line * 0.85 + strata_groove * 0.55, 0.0, 1.0));
	vec3 albedo = mix(soil, rock, rock_mask);
	float snow = snow_amount * (1.0 - smoothstep(0.06, 0.26, steep)) * smoothstep(0.35, 0.62, macro + elevation * 0.035 + (g_fine.r - 0.5) * 0.2);
	snow = clamp(snow, 0.0, 1.0);
	albedo = mix(albedo, snow_color.rgb, snow);
	albedo *= mix(vec3(1.0), COLOR.rgb, use_vertex_tint);

	ALBEDO = albedo;
	ROUGHNESS = clamp(mix(0.97, 0.84, rock_mask) - snow * 0.25, 0.0, 1.0);

	float ember = ember_strength * rock_mask * crack_line * (0.55 + 0.45 * macro);
	EMISSION = ember_color.rgb * ember;

	// Normales de détail triplanaires (mélange « whiteout »), sans tangentes.
	vec2 nx = texture(detail_normal, uv_x).xy * 2.0 - 1.0;
	vec2 ny = texture(detail_normal, uv_y).xy * 2.0 - 1.0;
	vec2 nz = texture(detail_normal, uv_z).xy * 2.0 - 1.0;
	vec3 detail = vec3(0.0, nx.y, nx.x) * blend_w.x
		+ vec3(ny.x, 0.0, ny.y) * blend_w.y
		+ vec3(nz.x, nz.y, 0.0) * blend_w.z;
	float strength = normal_strength * mix(0.45, 1.0, rock_mask) * (1.0 - snow * 0.7);
	vec3 photo_detail = vec3(0.0);
	if (use_photo_textures > 0.5) {
		vec2 pnx = texture(rock_normal, ruv_x).xy * 2.0 - 1.0;
		vec2 pny = texture(rock_normal, ruv_y).xy * 2.0 - 1.0;
		vec2 pnz = texture(rock_normal, ruv_z).xy * 2.0 - 1.0;
		vec3 rock_detail = vec3(0.0, pnx.y, pnx.x) * blend_w.x + vec3(pny.x, 0.0, pny.y) * blend_w.y + vec3(pnz.x, pnz.y, 0.0) * blend_w.z;
		vec2 sn = texture(soil_normal, soil_uv).xy * 2.0 - 1.0;
		vec3 soil_detail = vec3(sn.x, 0.0, sn.y);
		photo_detail = mix(soil_detail, rock_detail, rock_mask) * (1.0 - snow * 0.7);
		strength *= 0.35;
	}
	vec3 world_detail_normal = normalize(n + detail * strength + photo_detail * 0.9);
	vec3 lit_normal = object_space ? normalize((MODEL_MATRIX * vec4(world_detail_normal, 0.0)).xyz) : world_detail_normal;
	NORMAL = normalize((VIEW_MATRIX * vec4(lit_normal, 0.0)).xyz);
}

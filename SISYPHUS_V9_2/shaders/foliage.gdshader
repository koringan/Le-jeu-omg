shader_type spatial;
// Feuillages et herbes en rameaux découpés (alpha scissor, compatible
// Compatibility) : rafales de vent, translucidité à contre-jour, teinte par biome.
render_mode cull_disabled, depth_draw_opaque;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float alpha_cut = 0.45;
uniform float wind_strength = 0.06;
// Hauteur (espace objet) à partir de laquelle le balancement est complet.
uniform float sway_height = 3.0;
// 1 = herbes : normales verticales, et une case de la planche 4 × 2 par touffe
// (rangée du haut : herbes ; rangée du bas : fleurs, en nappes d'une seule espèce).
uniform float meadow = 0.0;
uniform float flower_share = 0.0;
// Budget par qualité (scripts/plant_budget.gd) : portée en mètres (0 = sans limite)
// et part des plantes gardées. Les autres sont repliées sur leur pied. Réservé aux
// plantes sans ombre portée : la passe d'ombre a sa propre caméra.
uniform float reach = 0.0;
uniform float density = 1.0;
uniform vec3 backlight_color : source_color = vec3(0.55, 0.53, 0.34);

varying vec3 plant_tint;
varying float plant_height;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	vec3 origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float kept = step(hash(origin.xz * 2.37 + 11.0), density);
	if (reach > 0.0) {
		kept *= 1.0 - smoothstep(reach * 0.72, reach, distance(origin, CAMERA_POSITION_WORLD));
	}
	float h = clamp(VERTEX.y / sway_height, 0.0, 1.0);
	// Rafales : de larges vagues qui traversent le versant, plus un frisson local.
	float gust = 0.5 + 0.5 * sin(TIME * 0.9 - origin.x * 0.11 + origin.z * 0.07 + 1.7 * sin(origin.z * 0.023 + TIME * 0.21));
	float t = TIME * 1.7 + origin.x * 0.23 + origin.z * 0.17 + VERTEX.x * 0.6;
	float bend = wind_strength * h * (0.45 + 1.1 * gust);
	VERTEX.x += (sin(t) * 0.7 + gust * 0.6) * bend;
	VERTEX.z += cos(t * 0.83) * bend * 0.6;
	VERTEX.y += sin(t * 3.1 + VERTEX.z * 5.0) * bend * 0.12;
	VERTEX *= kept;

	plant_tint = tint.rgb * COLOR.rgb;
	plant_height = 1.0;
	if (meadow > 0.5) {
		NORMAL = vec3(0.0, 1.0, 0.0);
		plant_height = 1.0 - UV.y;
		vec2 patch_id = floor(origin.xz / 2.6);
		float own = hash(origin.xz * 7.13);
		vec2 cell = vec2(floor(own * 3.999), 0.0);
		if (hash(patch_id + 17.0) < flower_share && hash(origin.zx * 3.71) < 0.6) {
			float kind = hash(patch_id * 1.37 + 5.0);
			cell = vec2(kind < 0.34 ? 0.0 : (kind < 0.62 ? 1.0 : (kind < 0.8 ? 2.0 : 3.0)), 1.0);
			// Les pétales gardent leur couleur : à peine teintés par le biome.
			plant_tint = mix(vec3(1.0), tint.rgb, 0.25);
		} else {
			plant_tint *= 0.86 + 0.26 * hash(origin.xz * 1.9 + 4.0);
		}
		UV = (UV + cell) * vec2(0.25, 0.5);
	}
}

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	// Une carte vue par la tranche disparaît au lieu de tracer un trait.
	vec3 face = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	float edge_on = smoothstep(0.04, 0.24, abs(dot(face, normalize(VERTEX))));
	float shade = mix(0.62, 1.0, smoothstep(0.0, 0.55, plant_height));
	ALBEDO = c.rgb * plant_tint * shade;
	ALPHA = c.a * edge_on;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	// Cartes à deux faces : la normale du volume, pas celle de la carte.
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = 0.78;
	SPECULAR = 0.22;
	BACKLIGHT = backlight_color * plant_tint * shade;
}

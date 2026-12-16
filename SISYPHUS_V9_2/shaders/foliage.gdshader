shader_type spatial;
// V15.22 — Feuillage et herbes en cartes découpées (alpha scissor, compatible
// Compatibility) : balancement au vent, translucidité en contre-jour, teinte par biome.
render_mode cull_disabled, depth_draw_opaque;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float alpha_cut = 0.45;
uniform float wind_strength = 0.06;
// Hauteur (espace objet) à partir de laquelle le balancement est complet.
uniform float sway_height = 3.0;
// 1 = normales verticales (herbes : éclairage homogène des deux faces).
uniform float up_normals = 0.0;
uniform vec3 backlight_color : source_color = vec3(0.32, 0.3, 0.16);

void vertex() {
	vec3 world_origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h = clamp(VERTEX.y / sway_height, 0.0, 1.0);
	float t = TIME * 1.4 + world_origin.x * 0.23 + world_origin.z * 0.17 + VERTEX.x * 0.6;
	VERTEX.x += sin(t) * wind_strength * h;
	VERTEX.z += cos(t * 0.83) * wind_strength * 0.6 * h;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), up_normals));
}

void fragment() {
	vec4 c = texture(albedo_tex, UV);
	ALBEDO = c.rgb * tint.rgb * COLOR.rgb;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_cut;
	ROUGHNESS = 0.82;
	SPECULAR = 0.2;
	BACKLIGHT = backlight_color * tint.rgb;
}

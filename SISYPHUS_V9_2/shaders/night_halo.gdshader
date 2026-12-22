shader_type spatial;
// Halo doré des repères de jeu la nuit (V15.49) : éclats de la redescente.
// Carte toujours face à la caméra, additive, dégradé radial.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 halo_color : source_color = vec3(1.0, 0.78, 0.36);
uniform float strength = 0.0;
// Avance la carte vers la caméra (mètres), pour que le sol ne la coupe pas.
uniform float pull = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	float away = length(MODELVIEW_MATRIX[3].xyz);
	MODELVIEW_MATRIX[3].xyz *= 1.0 - clamp(pull / max(away, 0.01), 0.0, 0.5);
}

void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	float glow = pow(clamp(1.0 - r, 0.0, 1.0), 2.2);
	ALBEDO = halo_color;
	ALPHA = clamp(glow * strength, 0.0, 1.0);
}

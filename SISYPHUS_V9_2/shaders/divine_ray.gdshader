shader_type spatial;
// Rayon d'or des faveurs divines (lot 9) : cône ouvert, additif, sans ombre.
// Plus dense au cœur (face à la caméra), fondu en bas et en haut.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 ray_color : source_color = vec3(0.95, 0.76, 0.31);
uniform float strength = 1.0;

void fragment() {
	float v = UV.y;
	float along = smoothstep(0.0, 0.06, v) * (1.0 - smoothstep(0.35, 1.0, v));
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float core = pow(facing, 2.2);
	ALBEDO = ray_color;
	ALPHA = clamp(along * core * strength * 0.45, 0.0, 1.0);
}

shader_type spatial;
// Rayon de soleil rasant : longue carte alignée sur la lumière et tournée vers
// la caméra autour de cet axe. Additif et très léger, plus vif à contre-jour.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 shaft_color : source_color = vec3(1.0, 0.86, 0.62);
uniform vec3 sun_travel = vec3(0.0, -1.0, 0.0);
uniform float strength = 0.0;
uniform float seed = 0.0;

void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	vec3 axis = normalize(sun_travel);
	vec3 side = normalize(cross(axis, CAMERA_POSITION_WORLD - center));
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	vec3 at = center + side * VERTEX.x * size.x - axis * VERTEX.y * size.y;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	// Filets plus ou moins clairs dans l'épaisseur du rayon.
	float strands = 0.5 + 0.5 * sin(UV.x * 17.0 + seed * 5.0 + sin(TIME * 0.23 + seed) * 1.6);
	strands = mix(0.3, 1.0, strands * (0.6 + 0.4 * sin(UV.x * 41.0 - seed * 3.0)));
	float along = smoothstep(0.0, 0.3, UV.y) * (1.0 - smoothstep(0.55, 1.0, UV.y));
	vec3 travel_view = (VIEW_MATRIX * vec4(normalize(sun_travel), 0.0)).xyz;
	float backlit = 0.45 + 0.55 * pow(max(dot(normalize(-VERTEX), travel_view), 0.0), 2.0);
	float depth = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
#endif
	vec4 behind = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	float soft = smoothstep(0.0, 2.5, VERTEX.z - behind.z / behind.w) * smoothstep(5.0, 13.0, -VERTEX.z);
	float breath = 0.8 + 0.2 * sin(TIME * 0.4 + seed * 3.0);
	ALBEDO = shaft_color;
	ALPHA = clamp(pow(across, 1.6) * strands * along * backlit * soft * breath * strength, 0.0, 1.0);
}

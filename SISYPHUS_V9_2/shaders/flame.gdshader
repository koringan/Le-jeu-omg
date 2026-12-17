shader_type spatial;
// Flamme vivante (finitions DA) : carte toujours tournée vers la caméra autour
// de l'axe vertical, additive, découpée en goutte par un bruit qui monte.
// Remplace la flamme pleine de l'autel et les sphères des braseros.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec3 core_color : source_color = vec3(1.0, 0.86, 0.56);
uniform vec3 edge_color : source_color = vec3(1.0, 0.42, 0.1);
uniform float intensity = 1.5;
uniform float seed = 0.0;

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	// Panneau tourné vers la caméra, axe Y conservé (comme BILLBOARD_FIXED_Y).
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
		vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0),
		vec4(0.0, 1.0, 0.0, 0.0),
		vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0),
		MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
		vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
		vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
		vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 uv = vec2(UV.x, 1.0 - UV.y); // 0 en bas, 1 en haut
	float t = TIME * 1.9 + seed * 7.3;
	float n = noise(vec2(uv.x * 4.0 + seed, uv.y * 3.0 - t * 1.7)) * 0.65
		+ noise(vec2(uv.x * 9.0 - seed, uv.y * 7.0 - t * 2.9)) * 0.35;
	float width = mix(0.36, 0.03, pow(uv.y, 0.85));
	float sway = (n - 0.5) * 0.28 * uv.y + sin(t * 1.3) * 0.03 * uv.y;
	float dx = abs(uv.x - 0.5 + sway);
	float body = 1.0 - smoothstep(width * 0.5, width, dx);
	body *= smoothstep(0.0, 0.1, uv.y) * (1.0 - smoothstep(0.55 + 0.3 * n, 1.0, uv.y));
	float core = (1.0 - smoothstep(0.0, width * 0.55, dx)) * (1.0 - smoothstep(0.15, 0.55, uv.y));
	ALBEDO = mix(edge_color, core_color, core) * intensity;
	ALPHA = clamp(body * (0.6 + 0.5 * n), 0.0, 1.0);
}

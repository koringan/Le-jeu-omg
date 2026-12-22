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
	float t = TIME * 1.7 + seed * 7.3;
	// Le bruit monte et tord la flamme : large au foyer, langues qui se détachent.
	float slow = noise(vec2(uv.x * 2.6 + seed, uv.y * 2.2 - t * 1.4));
	float fine = noise(vec2(uv.x * 6.5 - seed, uv.y * 5.0 - t * 2.6));
	float n = slow * 0.62 + fine * 0.38;
	float x = (uv.x - 0.5) + (slow - 0.5) * 0.42 * uv.y + sin(t * 1.3 + uv.y * 4.0) * 0.035 * uv.y;
	// Profil de goutte : resserré au foyer, ventru au tiers, effilé en pointe.
	float profile = 0.33 * pow(1.0 - uv.y, 0.75) * smoothstep(-0.12, 0.2, uv.y) + 0.015;
	float heat = 1.0 - abs(x) / profile;
	heat += (n - 0.5) * (0.5 + 1.7 * uv.y);
	heat *= smoothstep(0.0, 0.05, uv.y) * (1.0 - smoothstep(0.72, 1.0, uv.y));
	float body = smoothstep(0.0, 0.6, heat);
	float core = smoothstep(0.4, 0.95, heat) * (1.0 - smoothstep(0.3, 0.8, uv.y));
	vec3 tongue = mix(edge_color * vec3(0.95, 0.75, 0.6), mix(edge_color, core_color, 0.25), smoothstep(0.05, 0.6, heat));
	ALBEDO = mix(tongue, core_color, core) * intensity * (0.92 + 0.08 * sin(TIME * 11.0 + seed * 5.0));
	ALPHA = clamp(body * mix(0.95, 0.6, uv.y), 0.0, 1.0);
}

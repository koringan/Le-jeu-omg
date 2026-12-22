shader_type spatial;
// Nappe de brume couchée dans la vallée : bruit en coordonnées monde qui dérive
// lentement, fondu sur les bords, au loin et au contact du relief.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 mist_color : source_color = vec3(0.86, 0.77, 0.62);
uniform float strength = 0.4;
uniform float seed = 0.0;

varying vec3 world;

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
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world.xz * 0.021 + vec2(TIME * 0.012 + seed, TIME * 0.005 - seed * 1.7);
	float n = noise(p) * 0.55 + noise(p * 2.3 + 4.1) * 0.29 + noise(p * 5.1 - 2.7) * 0.16;
	float banks = smoothstep(0.36, 0.72, n);
	vec2 rim = min(UV, 1.0 - UV);
	float fade = smoothstep(0.0, 0.22, rim.x) * smoothstep(0.0, 0.16, rim.y);
	float far = length(VERTEX);
	fade *= (1.0 - smoothstep(140.0, 205.0, far)) * smoothstep(18.0, 45.0, far);
	// Contact doux avec les pentes et les arbres.
	float depth = texture(depth_tex, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
#endif
	vec4 behind = INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	fade *= smoothstep(0.0, 14.0, VERTEX.z - behind.z / behind.w);
	ALBEDO = mist_color;
	ALPHA = clamp(banks * fade * strength, 0.0, 1.0);
}

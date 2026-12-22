shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Laine et lin tissés (Sisyphe, Fidèles). UV en mètres de tissu.
// COLOR.r = creux des plis (0 fond, 1 crête), COLOR.g = proximité de l'ourlet, COLOR.b = lisière du haut.
uniform vec3 tint : source_color = vec3(0.72, 0.63, 0.48);
uniform vec3 shade : source_color = vec3(0.36, 0.28, 0.2);
uniform vec3 band : source_color = vec3(0.45, 0.16, 0.12);
uniform vec3 dust : source_color = vec3(0.55, 0.44, 0.31);
uniform float band_amount = 1.0;
uniform float dust_amount = 0.5;
uniform float thread = 420.0;
uniform float weave = 0.5;
// Sueur : l'étoffe fonce et colle dans le dos.
uniform float wet : hint_range(0.0, 1.0) = 0.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 t = UV * thread;
	// Le tissage s'efface avant de scintiller.
	float near = 1.0 - smoothstep(0.25, 0.7, max(fwidth(t.x), fwidth(t.y)));
	vec2 cell = floor(t);
	float over = mod(cell.x + cell.y, 2.0);
	vec2 q = fract(t) - 0.5;
	vec3 bump = vec3(q.x * mix(1.4, 0.35, over), q.y * mix(0.35, 1.4, over), 0.0) * weave * near;
	float slub = noise(vec2(UV.x * 26.0, UV.y * 420.0)) * 0.5 + noise(vec2(UV.x * 380.0, UV.y * 21.0)) * 0.5;
	float patchy = noise(UV * 9.0) * 0.6 + noise(UV * 31.0) * 0.4;
	float cav = smoothstep(0.02, 0.85, COLOR.r);
	vec3 c = mix(shade, tint, mix(0.32, 1.0, cav));
	c *= 0.86 + 0.2 * slub + 0.12 * (patchy - 0.5);
	// Deux filets teints près de l'ourlet, un sur la lisière du haut.
	float g = COLOR.g;
	float stripe = smoothstep(0.42, 0.47, g) * (1.0 - smoothstep(0.7, 0.75, g)) + smoothstep(0.83, 0.86, g) * (1.0 - smoothstep(0.92, 0.95, g));
	stripe = max(stripe, smoothstep(0.35, 0.6, COLOR.b));
	c = mix(c, band * mix(0.55, 1.0, cav) * (0.8 + 0.4 * slub), clamp(stripe, 0.0, 1.0) * band_amount * 0.85);
	c = mix(c, dust * mix(0.7, 1.0, cav), dust_amount * smoothstep(0.0, 1.0, g) * (0.35 + 0.65 * patchy));
	c = mix(c, c * 0.55, wet * smoothstep(0.35, 0.75, patchy + 0.15));
	if (!FRONT_FACING) {
		c *= 0.6;
	}
	ALBEDO = c;
	ROUGHNESS = mix(0.94, 0.7, wet);
	SPECULAR = 0.2;
	AO = mix(0.55, 1.0, cav);
	AO_LIGHT_AFFECT = 0.35;
	NORMAL_MAP = normalize(vec3(bump.xy, 1.0)) * 0.5 + 0.5;
	BACKLIGHT = c * 0.18;
}

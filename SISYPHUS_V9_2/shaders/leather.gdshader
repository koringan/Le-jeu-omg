shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Cuir tanné (sandales, brassards, sangles). UV en mètres, COLOR.r = valeur de la pièce.
uniform vec3 tint : source_color = vec3(0.45, 0.3, 0.2);
uniform float metal = 0.0;
uniform float rough = 0.72;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	float grain = noise(UV * 900.0);
	float wear = noise(UV * 60.0) * 0.6 + noise(UV * 190.0) * 0.4;
	float near = 1.0 - smoothstep(0.3, 0.9, fwidth(UV.x * 900.0) + fwidth(UV.y * 900.0));
	vec3 c = tint * COLOR.r * 1.35 * (0.72 + 0.5 * wear);
	c = mix(c, c * (0.8 + 0.4 * grain), near);
	ALBEDO = c;
	METALLIC = metal;
	ROUGHNESS = clamp(rough + (wear - 0.5) * 0.3, 0.15, 1.0);
	SPECULAR = 0.4;
}

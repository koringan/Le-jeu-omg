shader_type spatial;
// Feuille, pétale ou cendre portés par le vent : une petite carte pliée qui
// tournoie, chaque particule à son rythme.
render_mode cull_disabled, shadows_disabled;

uniform vec3 color_a : source_color = vec3(0.55, 0.6, 0.45);
uniform vec3 color_b : source_color = vec3(0.7, 0.55, 0.3);

varying vec3 leaf_color;

void vertex() {
	float id = fract(float(INSTANCE_ID) * 0.6180339);
	float a = TIME * (2.0 + 3.0 * id) + id * 40.0;
	float b = TIME * (1.3 + 2.0 * id) + id * 17.0;
	mat3 spin = mat3(vec3(cos(a), sin(a), 0.0), vec3(-sin(a), cos(a), 0.0), vec3(0.0, 0.0, 1.0));
	mat3 roll = mat3(vec3(1.0, 0.0, 0.0), vec3(0.0, cos(b), sin(b)), vec3(0.0, -sin(b), cos(b)));
	VERTEX = roll * spin * VERTEX;
	NORMAL = roll * spin * NORMAL;
	leaf_color = mix(color_a, color_b, step(0.55, id)) * COLOR.rgb;
}

void fragment() {
	ALBEDO = leaf_color;
	ROUGHNESS = 0.8;
	BACKLIGHT = leaf_color * 0.5;
}

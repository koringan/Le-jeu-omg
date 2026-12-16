shader_type sky;
// Ciel HDRI (Poly Haven, CC0) : le panorama tourne pour que son soleil reste
// aligné sur la DirectionalLight du jeu, puis il est teinté par biome.
uniform sampler2D panorama : filter_linear, repeat_enable, hint_default_black;
// Position horizontale du soleil dans le panorama (0–1).
uniform float panorama_sun_u = 0.6162;
// Direction vers le soleil du jeu (axe Z de la DirectionalLight).
uniform vec3 sun_direction = vec3(0.0, 0.34, -0.94);
uniform float energy = 1.0;
uniform vec4 tint : source_color = vec4(1.0);
uniform float tint_amount = 0.0;
uniform float desaturate = 0.0;

void sky() {
	vec3 d = normalize(EYEDIR);
	float eye_azimuth = atan(d.x, -d.z);
	float sun_azimuth = atan(sun_direction.x, -sun_direction.z);
	float u = panorama_sun_u + (eye_azimuth - sun_azimuth) / (2.0 * PI);
	float v = acos(clamp(d.y, -1.0, 1.0)) / PI;
	vec3 color = texture(panorama, vec2(u, v)).rgb;
	float luminance = dot(color, vec3(0.2126, 0.7152, 0.0722));
	color = mix(color, vec3(luminance), desaturate);
	color = mix(color, luminance * tint.rgb * 1.6, tint_amount);
	COLOR = color * energy;
}

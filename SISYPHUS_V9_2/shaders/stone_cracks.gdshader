shader_type spatial;
// Fissures d'un bloc frappé (scripts/strike_effects.gd), en surcouche : la matière du
// bloc reste dessous. Elles partent du point de choc et s'étendent à chaque coup.
render_mode blend_mix, depth_draw_never, shadows_disabled;

// Point de choc dans le repère du bloc, échelle comprise (mètres).
uniform vec3 hit_at = vec3(0.0);
uniform vec3 block_scale = vec3(1.0);
// 0 = intact, 1 = prêt à céder.
uniform float damage : hint_range(0.0, 1.0) = 0.0;
uniform float seed = 0.0;
uniform vec3 dust_color : source_color = vec3(0.86, 0.8, 0.68);

varying vec3 stone_at;

vec3 hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

// Distance à l'arête entre deux cellules : un réseau de fractures.
float fracture(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = fract(p);
	float near = 8.0;
	float next = 8.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			for (int z = -1; z <= 1; z++) {
				vec3 g = vec3(float(x), float(y), float(z));
				float d = length(g + hash3(cell + g + 100.0) - f);
				if (d < near) {
					next = near;
					near = d;
				} else if (d < next) {
					next = d;
				}
			}
		}
	}
	return next - near;
}

void vertex() {
	stone_at = VERTEX * block_scale;
}

void fragment() {
	float away = distance(stone_at, hit_at);
	float spread = damage * 1.25;
	vec3 p = stone_at * 2.6 + seed;
	p += 0.18 * sin(stone_at.yzx * 9.0 + seed);
	// Larges près du choc, fines au bout.
	float width = mix(0.012, 0.075, damage) * (1.0 - smoothstep(0.0, spread + 0.01, away));
	float line = fracture(p);
	// Bord adouci sur un pixel ; une fissure plus fine qu'un pixel pâlit au lieu de
	// se casser en points.
	float pixel = max(fwidth(line), 0.0001);
	float crack = 1.0 - smoothstep(width - pixel, width + pixel, line);
	crack *= smoothstep(0.004, 0.02, width) * clamp(width * 2.0 / pixel, 0.0, 1.0);
	// Pierre écrasée, claire, au point de choc.
	float bruise = (1.0 - smoothstep(0.03, 0.1 + 0.1 * damage, away)) * smoothstep(0.0, 0.2, damage);
	ALBEDO = mix(dust_color, vec3(0.09, 0.065, 0.045), crack);
	ALPHA = max(crack * 0.92, bruise * 0.6);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

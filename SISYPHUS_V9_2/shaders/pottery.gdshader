shader_type spatial;

// V15.84 — Céramique attique à figures noires (amphores d'offrande, scripts/amphora.gd).
// Le tour met la hauteur réelle (m) en UV.y et le tour de panse (0-1) en UV.x : le décor
// est calculé ici, net à toute distance, sans texture : pied et col au vernis noir,
// rayons, frise de méandres, languettes sur l'épaule, et Sisyphe poussant son rocher,
// deux fois sur la panse. Terre cuite mate, vernis brillant, poussière au pied.

uniform vec3 terracotta : source_color = vec3(0.66, 0.4, 0.26);
uniform vec3 glaze : source_color = vec3(0.1, 0.075, 0.06);
uniform vec3 dust : source_color = vec3(0.71, 0.6, 0.47);
uniform float belly_radius = 0.28;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 w = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), w.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), w.x), w.y);
}

float capsule(vec2 p, vec2 a, vec2 b, float r) {
	vec2 ab = b - a;
	float h = clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0);
	return length(p - a - ab * h) - r;
}

// Distance (m) à la silhouette de Sisyphe et de son rocher ; négative dedans.
float sisyphus(vec2 p) {
	float d = length(p - vec2(0.1, -0.06)) - 0.095;
	d = min(d, capsule(p, vec2(-0.06, -0.05), vec2(0.01, 0.045), 0.03));
	d = min(d, length(p - vec2(0.04, 0.075)) - 0.024);
	d = min(d, capsule(p, vec2(0.01, 0.045), vec2(0.02, 0.0), 0.012));
	d = min(d, capsule(p, vec2(-0.06, -0.05), vec2(-0.03, -0.11), 0.014));
	d = min(d, capsule(p, vec2(-0.03, -0.11), vec2(-0.01, -0.165), 0.012));
	d = min(d, capsule(p, vec2(-0.06, -0.05), vec2(-0.11, -0.1), 0.014));
	d = min(d, capsule(p, vec2(-0.11, -0.1), vec2(-0.16, -0.165), 0.012));
	// Ligne de sol.
	d = min(d, max(abs(p.y + 0.173) - 0.005, abs(p.x) - 0.22));
	return d;
}

float coverage(float d) {
	float aa = max(fwidth(d), 0.0005);
	return 1.0 - smoothstep(-aa, aa, d);
}

float band(float y, float a, float b) {
	return coverage(max(a - y, y - b));
}

// Clé grecque : 6 × 6 cases par motif, 32 motifs sur le tour.
float meander(float u, float t) {
	vec2 g = vec2(fract(u * 32.0) * 6.0, (1.0 - t) * 6.0);
	ivec2 c = ivec2(clamp(floor(g), vec2(0.0), vec2(5.0)));
	int rows[6] = int[](63, 33, 45, 37, 61, 1);
	float key = float((rows[c.y] >> (5 - c.x)) & 1);
	// Au loin, le motif se fond en un gris moyen au lieu de scintiller.
	float far = clamp(max(fwidth(g.x), fwidth(g.y)) * 1.5 - 0.5, 0.0, 1.0);
	return mix(key, 0.55, far);
}

void fragment() {
	float u = UV.x;
	float y = UV.y;
	float m = 0.0;
	if (y < 0.12) {
		m = 1.0;
	} else if (y < 0.22) {
		float tri = 1.0 - abs(fract(u * 14.0) * 2.0 - 1.0);
		m = coverage((y - 0.12) / 0.1 - tri);
	} else if (y < 0.62) {
		m = band(y, 0.22, 0.245);
		float dmin = 1.0;
		for (int i = 0; i < 2; i++) {
			float centre = 0.25 + 0.5 * float(i);
			vec2 p = vec2((fract(u - centre + 0.5) - 0.5) * TAU * belly_radius, y - 0.43);
			dmin = min(dmin, sisyphus(p));
		}
		m = max(m, coverage(dmin));
	} else if (y < 0.84) {
		m = band(y, 0.62, 0.64);
		if (y > 0.64 && y < 0.715) {
			m = max(m, meander(u, (y - 0.64) / 0.075));
		}
		m = max(m, band(y, 0.715, 0.73));
		if (y > 0.73) {
			float f = fract(u * 28.0);
			float depth = (0.84 - y) / 0.11;
			float e = (f - 0.31) * (f - 0.31) / 0.096 + depth * depth - 1.0;
			m = max(m, coverage(max(e * 0.05, f - 0.62)));
		}
	} else {
		// Col et lèvre au vernis, un filet de terre cuite sous la lèvre.
		m = 1.0 - band(y, 1.015, 1.035);
	}
	float n = vnoise(vec2(u * 90.0, y * 60.0));
	vec3 clay = terracotta * (0.9 + 0.18 * n);
	vec3 black = glaze * (0.85 + 0.3 * n);
	vec3 col = mix(clay, black, m);
	col = mix(col, dust, clamp((0.2 - y) / 0.2, 0.0, 1.0) * 0.35);
	ALBEDO = col;
	ROUGHNESS = mix(0.74, 0.28, m);
	SPECULAR = 0.55;
	// Liseré doux : l'amphore se détache du chemin sans briller comme du plastique.
	RIM = 0.25;
	RIM_TINT = 0.5;
}

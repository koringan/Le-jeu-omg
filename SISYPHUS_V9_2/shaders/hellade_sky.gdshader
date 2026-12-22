shader_type sky;

// V15.28 — Ciel « Une journée d'Hellade » (DA style A).
// Dégradé zénith/horizon, halo du soleil, chaînes de montagnes lointaines
// étagées dans la brume (perspective aérienne de l'image de référence),
// nuages peints éclairés par le soleil (V15.80), lune et étoiles. Aucun TIME : la radiance
// n'est recalculée que quand l'heure change (scripts/time_of_day.gd).

uniform vec3 zenith_color : source_color = vec3(0.42, 0.6, 0.78);
uniform vec3 horizon_color : source_color = vec3(0.91, 0.83, 0.68);
uniform vec3 glow_color : source_color = vec3(1.0, 0.82, 0.55);
uniform vec3 haze_color : source_color = vec3(0.86, 0.76, 0.62);
uniform vec3 range_color : source_color = vec3(0.45, 0.42, 0.42);
uniform vec3 cloud_color : source_color = vec3(1.0, 0.93, 0.82);
uniform vec3 ground_color : source_color = vec3(0.42, 0.34, 0.26);
uniform float glow_size = 6.0;
uniform float glow_strength = 0.9;
uniform float sun_disk = 1.0;
uniform float cloud_amount = 0.35;
uniform float stars = 0.0;
uniform float energy = 1.0;
uniform float ranges = 1.0;
// V16.07 : cycle jour-nuit. La nuit, LIGHT0 est la lune ; son disque est peint à part.
uniform vec3 moon_direction = vec3(0.0, 0.4, -0.9);
uniform float moon = 0.0;
uniform float star_turn = 0.0;
uniform float cloud_drift = 0.0;
// Budget GPU : octaves du bruit (3 en Faible, 5 en Élevée).
uniform int octaves = 5;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	p *= p + p;
	return fract(p);
}

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise1(float x) {
	float i = floor(x);
	float f = fract(x);
	float u = f * f * (3.0 - 2.0 * f);
	return mix(hash11(i), hash11(i + 1.0), u);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Crête : bosses arrondies et arêtes vives (1 - |bruit|), quatre octaves.
float ridge(float x, float seed) {
	float h = 0.0;
	float amp = 0.55;
	float freq = 1.0;
	for (int i = 0; i < 4; i++) {
		float n = noise1(x * freq + seed * 17.0);
		n = 1.0 - abs(n * 2.0 - 1.0);
		h += n * n * amp;
		freq *= 2.1;
		amp *= 0.45;
	}
	return h;
}

float fbm2(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < octaves; i++) {
		v += noise2(p) * a;
		p = p * 2.03 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	// Moyenne des octaves absentes : même couverture nuageuse à toutes les qualités.
	return v + a - 0.015625;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float elevation = asin(clamp(dir.y, -1.0, 1.0));
	float azimuth = atan(dir.x, -dir.z);
	vec3 sun_dir = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.0, 0.3, -0.95);
	float sun_dot = max(dot(dir, sun_dir), 0.0);

	// Dégradé : horizon chaud et épais, zénith plus profond.
	float h = clamp(dir.y, 0.0, 1.0);
	// V15.60 : le bleu monte plus bas (exposant 0,42 au lieu de 0,55) : le ciel
	// n'est plus un aplat crème jusqu'à mi-hauteur.
	vec3 col = mix(horizon_color, zenith_color, pow(h, 0.42));
	// Halo autour du soleil, plus large près de l'horizon.
	float halo = pow(sun_dot, glow_size) * glow_strength + pow(sun_dot, glow_size * 12.0) * 0.6;
	col += glow_color * halo * (1.0 - h * 0.5);

	float cloud_alpha = 0.0;
	if (!AT_CUBEMAP_PASS) {
		// V15.80 : vrais nuages peints. Cumulus bas, plus nombreux vers l'horizon,
		// éclairés par le soleil (face dorée, ventre gris mauve, liseré d'argent
		// en contre-jour), puis voile de cirrus étirés en altitude.
		if (dir.y > 0.0 && cloud_amount > 0.0) {
			vec2 uv = dir.xz / (dir.y + 0.09) * 0.55 + vec2(cloud_drift, cloud_drift * 0.3);
			vec2 warp = vec2(fbm2(uv * 0.8 + vec2(5.2, 1.3)), fbm2(uv * 0.8 + vec2(8.3, 2.8)));
			vec2 p = uv + warp * 0.9;
			float d = fbm2(p * vec2(1.0, 1.6));
			// fbm2 vaut ~0,48 ± 0,12 : 0,32 → un tiers du ciel couvert près de l'horizon.
			float cover = 0.7 - cloud_amount * 0.55;
			float shape = smoothstep(cover, cover + 0.14, d);
			shape *= smoothstep(0.0, 0.05, dir.y) * (1.0 - smoothstep(0.35, 0.8, dir.y));
			// Ombre propre : la densité un peu plus loin vers le soleil.
			vec2 toward_sun = normalize(sun_dir.xz + vec2(0.0001, 0.0)) * 0.18;
			float d_sun = fbm2((p + toward_sun) * vec2(1.0, 1.6));
			float self_shadow = clamp((d_sun - d) * 5.0 + 0.5, 0.0, 1.0);
			// Ventre chaud et voilé (pas de gris d'orage), face au soleil dorée.
			vec3 shadow_col = mix(haze_color, range_color, 0.35) * 0.9;
			vec3 lit_col = cloud_color * (1.05 + 0.45 * pow(sun_dot, 3.0)) + glow_color * 0.08;
			vec3 ccol = mix(lit_col, shadow_col, self_shadow * 0.85);
			float edge = shape * (1.0 - smoothstep(cover + 0.02, cover + 0.12, d));
			ccol += glow_color * edge * pow(sun_dot, 6.0) * 1.6;
			cloud_alpha = shape * 0.92;
			col = mix(col, ccol, cloud_alpha);
			vec2 uv2 = dir.xz / (dir.y + 0.25) * 1.4 + vec2(cloud_drift * 0.6, 0.0);
			float c = fbm2(uv2 * vec2(0.5, 3.0) + vec2(3.1, 0.0));
			c = smoothstep(1.0 - cloud_amount * 0.8, 1.1 - cloud_amount * 0.3, c) * smoothstep(0.08, 0.3, dir.y);
			col = mix(col, cloud_color * (0.85 + 0.4 * pow(sun_dot, 4.0)), c * 0.45);
		}
		// Étoiles : la voûte tourne autour du pôle, au nord, devant le joueur.
		if (stars > 0.0 && dir.y > 0.02) {
			vec3 pole = normalize(vec3(0.0, 0.62, -0.78));
			float ct = cos(star_turn);
			float st = sin(star_turn);
			vec3 sd = dir * ct + cross(pole, dir) * st + pole * dot(pole, dir) * (1.0 - ct);
			// Grille sur la face du cube la plus proche : pas de pincement aux pôles.
			vec3 ad = abs(sd);
			vec2 face = ad.x > ad.y && ad.x > ad.z ? sd.yz / sd.x : (ad.y > ad.z ? sd.xz / sd.y : sd.xy / sd.z);
			float side = ad.x > ad.y && ad.x > ad.z ? 1.0 + step(0.0, sd.x) : (ad.y > ad.z ? 3.0 + step(0.0, sd.y) : 5.0 + step(0.0, sd.z));
			vec2 grid = face * 90.0;
			vec2 cell = floor(grid) + side * 211.0;
			float bright = hash21(cell);
			if (bright > 0.93) {
				float rank = (bright - 0.93) / 0.07;
				vec2 centre = 0.25 + 0.5 * vec2(hash21(cell + 3.0), hash21(cell + 7.0));
				float d_star = length(fract(grid) - centre);
				float star = 1.0 - smoothstep(0.03, 0.08 + 0.07 * rank * rank, d_star);
				vec3 tint = mix(vec3(1.0, 0.86, 0.72), vec3(0.78, 0.87, 1.0), hash21(cell + 11.0));
				col += tint * star * stars * (0.35 + 1.1 * rank * rank) * smoothstep(0.02, 0.2, dir.y) * (1.0 - cloud_alpha);
			}
		}
		// Lune : disque pâle, mers grises, halo court.
		if (moon > 0.0) {
			float md = dot(dir, moon_direction);
			vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), moon_direction));
			vec2 mp = vec2(dot(dir, right), dot(dir, cross(moon_direction, right))) / 0.026;
			float disk = 1.0 - smoothstep(0.93, 1.0, length(mp));
			float seas = smoothstep(0.42, 0.62, fbm2(mp * 1.6 + 4.0));
			vec3 moon_col = vec3(0.95, 0.96, 1.0) * mix(1.5, 1.0, seas);
			if (md > 0.0) {
				col += glow_color * pow(md, 900.0) * 0.35 * moon * (1.0 - cloud_alpha * 0.5);
				col = mix(col, moon_col, disk * moon * (1.0 - cloud_alpha));
			}
		}
	}

	// Chaînes de montagnes lointaines, de la plus lointaine à la plus proche.
	float open_sky = step(0.0, dir.y);
	if (ranges > 0.0) {
		for (int i = 0; i < 3; i++) {
			float fi = float(i);
			float base = 0.012 + fi * 0.004;
			float height = base + ridge(azimuth * (2.2 + fi * 1.6), fi + 1.0) * (0.05 + fi * 0.018);
			if (elevation < height) {
				// Plus la chaîne est proche, plus elle est dense et sombre.
				float depth = (fi + 1.0) / 3.0;
				// V15.60 : étagement plus franc (perspective aérienne de la référence).
				// V15.66 : moins de voile (« trop de brume ») : même la chaîne la plus
				// lointaine garde sa couleur de roche, la plus proche est franche.
				vec3 range_col = mix(haze_color, range_color, 0.4 + depth * 0.6);
				// Liseré éclairé côté soleil, ombre portée en bas de pente.
				float rim = smoothstep(height - 0.006, height, elevation);
				// La nuit (étoiles), le liseré de lune reste discret : sinon un trait clair
				// dessine toutes les crêtes sur le ciel sombre.
				range_col = mix(range_col, glow_color * 0.85 + haze_color * 0.25, rim * pow(sun_dot, 3.0) * 0.6 * (1.0 - 0.85 * clamp(stars, 0.0, 1.0)));
				range_col = mix(range_col, haze_color, smoothstep(height - 0.03, height - 0.07, elevation) * 0.35);
				col = mix(col, range_col, ranges);
				open_sky = 0.0;
			}
		}
	}

	// Sous l'horizon : le golfe de Corinthe, voilé de brume au loin, puis la plaine
	// côtière au pied de la montagne. Pas de TIME (radiance).
	if (dir.y < 0.0) {
		float down = -dir.y;
		vec2 at = dir.xz / max(down, 0.004);
		vec3 far_haze = mix(haze_color, range_color, 0.35);
		vec3 sea = mix(zenith_color, range_color, 0.45) * 0.72;
		vec3 plain = mix(ground_color, haze_color, 0.3);
		if (!AT_CUBEMAP_PASS) {
			float swell = fbm2(at * vec2(0.9, 2.6));
			sea *= 0.9 + 0.22 * swell;
			// Traînée du soleil sur l'eau.
			float toward = max(dot(normalize(dir.xz), normalize(sun_dir.xz + vec2(0.0001, 0.0))), 0.0);
			sea += glow_color * pow(toward, 40.0) * smoothstep(0.42, 0.66, swell) * smoothstep(-0.03, 0.1, sun_dir.y) * 0.55 * (1.0 - 0.8 * clamp(stars, 0.0, 1.0));
			plain *= 0.78 + 0.5 * fbm2(at * 1.7 + 3.0);
		}
		// Côte découpée : caps et baies.
		float coast = 0.1 + 0.05 * (noise1(azimuth * 5.0 + 3.0) - 0.5) + 0.022 * (noise1(azimuth * 17.0) - 0.5);
		float land = smoothstep(coast, coast + 0.006, down);
		float surf = smoothstep(coast - 0.005, coast, down) * (1.0 - land);
		col = mix(sea, plain, land) + haze_color * surf * 0.18;
		// La brume mange l'horizon et s'éclaircit vers le bas.
		col = mix(far_haze, col, 0.85 * smoothstep(0.0, 0.075, down));
	}

	// Disque solaire, caché par les montagnes quand il se couche.
	if (LIGHT0_ENABLED && sun_disk > 0.0) {
		float disk = smoothstep(0.9993, 0.99965, dot(dir, sun_dir));
		col += LIGHT0_COLOR * disk * sun_disk * 3.0 * (1.0 - cloud_alpha) * open_sky;
	}
	COLOR = col * energy;
}

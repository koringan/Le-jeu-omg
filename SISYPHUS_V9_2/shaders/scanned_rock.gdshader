shader_type spatial;
// V15.17 — Roches scannées (Poly Haven, CC0) recolorées vers la palette du biome.
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// R = occlusion, G = rugosité (texture « ARM » de Poly Haven).
uniform sampler2D arm_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(0.62, 0.58, 0.53, 1.0);
// 0 = couleur scannée d'origine, 1 = luminance × teinte du biome.
uniform float recolor = 0.7;
uniform float brightness = 1.0;
// V15.31 : luminance moyenne (linéaire) de la photo ; la roche recolorée a en
// moyenne la couleur du biome (avant : divisée par 0,3, donc deux à trois fois
// trop sombre, des blocs presque noirs au lieu du calcaire clair).
uniform float lum_ref = 0.3;
// Même mesure sur les valeurs sRGB : le rendu Compatibility lit la photo sans
// conversion linéaire (sinon les roches y sortent blanches).
uniform float lum_ref_srgb = 0.35;
// V15.34 : liseré chaud (bord éclairé quel que soit le soleil) pour détacher
// les éboulis à éviter de la terre ocre ; 0 pour le décor.
uniform vec3 rim_color : source_color = vec3(1.0, 0.72, 0.4);
uniform float rim_strength = 0.0;

void fragment() {
	vec3 photo = texture(albedo_tex, UV).rgb;
	float luminance = dot(photo, vec3(0.2126, 0.7152, 0.0722));
	float reference = OUTPUT_IS_SRGB ? lum_ref_srgb : lum_ref;
	ALBEDO = mix(photo, luminance / reference * tint.rgb, recolor) * brightness;
	vec3 arm = texture(arm_tex, UV).rgb;
	AO = arm.r;
	AO_LIGHT_AFFECT = 0.4;
	ROUGHNESS = arm.g;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = rim_color * fresnel * rim_strength;
}

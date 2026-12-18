shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Shader de terrain naturel, lisse et réaliste (60 FPS sur Intel UHD, zéro texture externe).
// - Palette naturelle désaturée (prairie tempérée olive/mousse, terre humide, roche mate)
//   sans vert fluo ni motif périodique artificiel.
// - Bruit organique multi-échelle lisse (FBM 2D/3D) pour des transitions douces
//   entre herbe, terre battue, gravier d'avant-poste et strates rocheuses.

uniform vec3 grass_low_color : source_color = vec3(0.16, 0.23, 0.13);
uniform vec3 grass_mid_color : source_color = vec3(0.24, 0.32, 0.17);
uniform vec3 grass_dry_color : source_color = vec3(0.32, 0.35, 0.20);
uniform vec3 grass_slope_color : source_color = vec3(0.21, 0.25, 0.15);
uniform vec3 packed_dirt_color : source_color = vec3(0.30, 0.24, 0.18);
uniform vec3 damp_soil_color : source_color = vec3(0.22, 0.17, 0.13);
uniform vec3 dark_rock_color : source_color = vec3(0.118, 0.125, 0.141);

uniform float grass_min_y = 0.8;
uniform float grass_max_y = 5.4;
uniform float destruction_override : hint_range(0.0, 1.0) = 0.0;
uniform float roughness_grass : hint_range(0.5, 1.0) = 0.89;
uniform float roughness_dirt : hint_range(0.5, 1.0) = 0.93;
uniform float roughness_rock : hint_range(0.5, 1.0) = 0.86;

varying vec3 world_pos;
varying vec3 world_normal;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise_2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm_2d(vec2 p) {
	float v = 0.0;
	float amp = 0.55;
	for (int i = 0; i < 3; i++) {
		v += amp * value_noise_2d(p);
		p = p * 2.07 + vec2(17.3, 9.1);
		amp *= 0.48;
	}
	return v;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 wn = normalize(world_normal);
	float destruction = clamp(max(COLOR.a, destruction_override), 0.0, 1.0);

	// 1. Nappes organiques naturelles (zéro répétition visible, zéro vert flashy)
	float macro_n = fbm_2d(world_pos.xz * 0.055);
	float mid_n = value_noise_2d(world_pos.xz * 0.32 + vec2(4.2, 8.7));
	float fine_n = value_noise_2d(world_pos.xz * 2.15 + world_pos.y * 0.8);

	float height_t = clamp((world_pos.y - grass_min_y) / max(0.001, grass_max_y - grass_min_y), 0.0, 1.0);
	float meadow_blend = clamp(height_t * 0.55 + macro_n * 0.45, 0.0, 1.0);

	// Dégradé doux : herbe fraîche d'ombre -> prairie naturelle -> herbe légèrement dorée/sèche
	vec3 grass_col = mix(grass_low_color, grass_mid_color, smoothstep(0.15, 0.65, meadow_blend));
	grass_col = mix(grass_col, grass_dry_color, smoothstep(0.55, 0.92, macro_n * 0.7 + height_t * 0.3) * 0.55);
	float up_mask = smoothstep(0.54, 0.86, wn.y);
	grass_col = mix(grass_slope_color, grass_col, up_mask);
	// Micro-grain très doux (lisse et organique)
	grass_col *= 1.0 + (mid_n - 0.5) * 0.08 + (fine_n - 0.5) * 0.045;

	// 2. Terre naturelle / gravier tassé (préserve le parvis clair devant la trémie)
	vec3 dirt_base = mix(damp_soil_color, packed_dirt_color, clamp(mid_n * 0.65 + macro_n * 0.35, 0.0, 1.0));
	// Si COLOR.rgb provient du parvis/gravier clair, l'intègre doucement
	float gravel_hint = smoothstep(0.30, 0.48, destruction) * (1.0 - smoothstep(0.48, 0.70, destruction));
	vec3 dirt_col = mix(dirt_base, COLOR.rgb, gravel_hint * 0.55);
	dirt_col *= 1.0 + (fine_n - 0.5) * 0.07;

	// 3. Strates géologiques souterraines (calcaire, roche ardoise #1E2024, basalte) naturelles et sans taches
	vec3 strata_rock = mix(COLOR.rgb, dark_rock_color, 0.16);
	float strata_band = value_noise_2d(vec2(world_pos.x * 0.25 + world_pos.z * 0.25, world_pos.y * 1.4));
	vec3 deep_rock_col = strata_rock * (0.92 + strata_band * 0.14 + (fine_n - 0.5) * 0.06);

	// 4. Transitions fluides Herbe -> Terre -> Roche selon pente et excavation
	float surface_dirt = 1.0 - smoothstep(0.48, 0.76, wn.y);
	float to_dirt = clamp(max(smoothstep(0.05, 0.42, destruction), surface_dirt * 0.78), 0.0, 1.0);
	float to_rock = smoothstep(0.50, 0.90, destruction);

	vec3 final_albedo = mix(grass_col, dirt_col, to_dirt);
	final_albedo = mix(final_albedo, deep_rock_col, to_rock);

	// Très légère occlusion de pente pour un relief doux et crédible
	float slope_ao = mix(0.88, 1.02, clamp(wn.y * 0.5 + 0.5, 0.0, 1.0));
	ALBEDO = clamp(final_albedo * slope_ao, vec3(0.02), vec3(0.92));

	float base_rough = mix(roughness_grass, roughness_dirt, to_dirt);
	base_rough = mix(base_rough, roughness_rock, to_rock);
	ROUGHNESS = clamp(base_rough + (fine_n - 0.5) * 0.06, 0.72, 0.98);
	SPECULAR = mix(0.12, 0.20, to_rock);
	METALLIC = 0.0;
}

shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Shader de terrain stylisé et ultra-léger (60 FPS sur Intel UHD, zéro texture externe).
// - Surface intacte : herbe propre avec dégradé de verts doux selon l'altitude et la pente,
//   sans bruit pixelisé ni texture étirée.
// - Destruction progressive (encodée dans COLOR.a par TerrainChunk + destruction_override) :
//   transition fluide herbe -> terre battue chaude -> roche sombre / strates géologiques.

uniform vec3 grass_low_color : source_color = vec3(0.24, 0.57, 0.31);
uniform vec3 grass_high_color : source_color = vec3(0.44, 0.74, 0.36);
uniform vec3 grass_slope_color : source_color = vec3(0.20, 0.48, 0.28);
uniform vec3 packed_dirt_color : source_color = vec3(0.48, 0.35, 0.23);
uniform vec3 dark_rock_color : source_color = vec3(0.21, 0.23, 0.27);

uniform float grass_min_y = 0.8;
uniform float grass_max_y = 5.4;
uniform float destruction_override : hint_range(0.0, 1.0) = 0.0;
uniform float roughness_grass : hint_range(0.4, 1.0) = 0.80;
uniform float roughness_rock : hint_range(0.4, 1.0) = 0.88;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	// Destruction progressive [0 = intact, 1 = creusé / excavé]
	float destruction = clamp(max(COLOR.a, destruction_override), 0.0, 1.0);

	// 1. Dégradé d'herbe stylisée selon la hauteur, la pente et de grandes nappes organiques douces
	float height_t = clamp((world_pos.y - grass_min_y) / max(0.001, grass_max_y - grass_min_y), 0.0, 1.0);
	float meadow_wave = 0.5 + 0.5 * (
		sin(world_pos.x * 0.13 + world_pos.z * 0.08) * 0.55
		+ cos(world_pos.z * 0.15 - world_pos.x * 0.07) * 0.45
	);
	vec3 grass_col = mix(grass_low_color, grass_high_color, clamp(height_t * 0.72 + meadow_wave * 0.28, 0.0, 1.0));
	float up_mask = smoothstep(0.52, 0.82, world_normal.y);
	grass_col = mix(grass_slope_color, grass_col, up_mask);

	// 2. Terre battue chaude + nuance subtile de relief (sans bruit haute fréquence)
	float macro_var = (meadow_wave - 0.5) * 0.06;
	vec3 dirt_col = clamp(packed_dirt_color + vec3(macro_var), vec3(0.05), vec3(1.0));

	// 3. Roche sombre / strates géologiques (préserve Calcaire, Granit profond et Basalte de Cobalt)
	vec3 strata_rock = mix(COLOR.rgb, dark_rock_color, 0.22);
	vec3 deep_rock_col = clamp(strata_rock + vec3(macro_var * 0.7), vec3(0.03), vec3(1.0));

	// 4. Transition progressive : Herbe -> Terre battue -> Roche sombre/strates
	// Les pentes raides exposent naturellement la terre/roche même en surface
	float surface_dirt = 1.0 - smoothstep(0.46, 0.72, world_normal.y);
	float to_dirt = clamp(max(smoothstep(0.04, 0.42, destruction), surface_dirt * 0.85), 0.0, 1.0);
	float to_rock = smoothstep(0.48, 0.92, destruction);

	vec3 final_albedo = mix(grass_col, dirt_col, to_dirt);
	final_albedo = mix(final_albedo, deep_rock_col, to_rock);

	// Légère atténuation douce dans les zones très pentues pour un relief mat lisible
	float slope_shade = mix(0.92, 1.02, clamp(world_normal.y * 0.5 + 0.5, 0.0, 1.0));
	ALBEDO = clamp(final_albedo * slope_shade, vec3(0.02), vec3(1.0));
	ROUGHNESS = mix(roughness_grass, roughness_rock, max(to_dirt * 0.6, to_rock));
	SPECULAR = 0.24;
	METALLIC = 0.02;
}

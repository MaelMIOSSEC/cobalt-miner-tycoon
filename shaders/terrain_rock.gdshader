shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Shader géologique triplanaire PBR "Mine Sculptée & Peinte" piloté par les 5 strates Blender :
// - Grass : prairie peinte chaleureuse (surface)
// - Dirt : terre sombre tassée incrustée de galets anguleux ocre (surface creusée, 0..-12 m,
//   et sols plats de galeries souterraines)
// - Limestone : parois rocheuses chaudes ocre-grès sculptées sans grille (-12..-28 m)
// - Slate : blocs rocheux facettés gris ardoise #1E2024 à poussière chaude (-28..-52 m)
// - Basalt : roche volcanique profonde sculptée et humide (-52..-78 m)
// Optimisé 60 FPS sur GPU intégré (Intel UHD) :
// - Textures 512x512 légères (~5 Mo VRAM), branchement par strate active (w > 0.01)
// - Décodage normal map compatible PNG brut et compression BC5/RGTC + fondu à distance.

uniform bool use_textures = false;

uniform sampler2D grass_albedo : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D grass_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D grass_roughness : hint_default_white, repeat_enable, filter_linear_mipmap;

uniform sampler2D dirt_albedo : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D dirt_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D dirt_roughness : hint_default_white, repeat_enable, filter_linear_mipmap;

uniform sampler2D limestone_albedo : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D limestone_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D limestone_roughness : hint_default_white, repeat_enable, filter_linear_mipmap;

uniform sampler2D slate_albedo : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D slate_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D slate_roughness : hint_default_white, repeat_enable, filter_linear_mipmap;

uniform sampler2D basalt_albedo : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D basalt_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D basalt_roughness : hint_default_white, repeat_enable, filter_linear_mipmap;

uniform float grass_uv_scale : hint_range(0.05, 1.5) = 0.28;
uniform float dirt_uv_scale : hint_range(0.05, 1.5) = 0.36;
uniform float limestone_uv_scale : hint_range(0.05, 1.5) = 0.20;
uniform float slate_uv_scale : hint_range(0.05, 1.5) = 0.24;
uniform float basalt_uv_scale : hint_range(0.05, 1.5) = 0.26;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.25;

// Paramètres de teinte macro / biomes / fallback procédural
uniform vec3 grass_low_color : source_color = vec3(0.16, 0.27, 0.13);
uniform vec3 grass_mid_color : source_color = vec3(0.27, 0.39, 0.17);
uniform vec3 grass_dry_color : source_color = vec3(0.41, 0.44, 0.21);
uniform vec3 packed_dirt_color : source_color = vec3(0.36, 0.27, 0.19);
uniform vec3 damp_soil_color : source_color = vec3(0.23, 0.17, 0.12);
uniform vec3 dark_rock_color : source_color = vec3(0.118, 0.125, 0.141);
uniform vec3 cave_moss_color : source_color = vec3(0.13, 0.24, 0.11);

uniform float grass_min_y = 0.8;
uniform float grass_max_y = 5.4;
uniform float destruction_override : hint_range(0.0, 1.0) = 0.0;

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

float triplanar_noise(vec3 p, vec3 w, float scale) {
	float nx = value_noise_2d(p.zy * scale);
	float ny = value_noise_2d(p.xz * scale);
	float nz = value_noise_2d(p.xy * scale);
	return nx * w.x + ny * w.y + nz * w.z;
}

// Décodage normal map OpenGL (+X droite, +Y haut PNG) compatible BC5/RGTC et PNG brut
vec3 unpack_normal_xy(vec2 rg, float strength) {
	vec2 xy = (rg * 2.0 - 1.0) * strength;
	float z = sqrt(max(0.0, 1.0 - clamp(dot(xy, xy), 0.0, 1.0)));
	return vec3(xy, z);
}

// Échantillonnage triplanaire cohérent sur les 6 faces (±X, ±Y, ±Z) avec Whiteout Normal Blend.
// Dans Godot 4, v=0 est le haut du PNG (soit +Y de la normal map OpenGL bakée sous Blender).
void sample_triplanar_pbr(
	sampler2D tex_albedo,
	sampler2D tex_normal,
	sampler2D tex_rough,
	vec3 wp,
	vec3 wn,
	vec3 tri_w,
	float uv_scale,
	float n_strength,
	out vec3 out_albedo,
	out vec3 out_normal_ws,
	out float out_roughness
) {
	float sx = wn.x >= 0.0 ? 1.0 : -1.0;
	float sy = wn.y >= 0.0 ? 1.0 : -1.0;
	float sz = wn.z >= 0.0 ? 1.0 : -1.0;

	vec2 uv_x = vec2(-wp.z * sx, -wp.y) * uv_scale;
	vec2 uv_y = vec2(wp.x, wp.z * sy) * uv_scale;
	vec2 uv_z = vec2(wp.x * sz, -wp.y) * uv_scale;

	vec3 ax = texture(tex_albedo, uv_x).rgb;
	vec3 ay = texture(tex_albedo, uv_y).rgb;
	vec3 az = texture(tex_albedo, uv_z).rgb;
	out_albedo = ax * tri_w.x + ay * tri_w.y + az * tri_w.z;

	float rx = texture(tex_rough, uv_x).r;
	float ry = texture(tex_rough, uv_y).r;
	float rz = texture(tex_rough, uv_z).r;
	out_roughness = rx * tri_w.x + ry * tri_w.y + rz * tri_w.z;

	vec3 tx = unpack_normal_xy(texture(tex_normal, uv_x).rg, n_strength);
	vec3 ty = unpack_normal_xy(texture(tex_normal, uv_y).rg, n_strength);
	vec3 tz = unpack_normal_xy(texture(tex_normal, uv_z).rg, n_strength);

	// Repères locaux directs (dU x (-dV) = +N) + Whiteout blend dans l'espace monde
	vec3 nx_ws = vec3(tx.z * wn.x, tx.y + wn.y, -tx.x * sx + wn.z);
	vec3 ny_ws = vec3(ty.x + wn.x, ty.z * wn.y, -ty.y * sy + wn.z);
	vec3 nz_ws = vec3(tz.x * sz + wn.x, tz.y + wn.y, tz.z * wn.z);
	out_normal_ws = normalize(nx_ws * tri_w.x + ny_ws * tri_w.y + nz_ws * tri_w.z);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 wn = normalize(world_normal);
	vec3 tri_w = pow(abs(wn), vec3(4.0));
	tri_w /= max(0.0001, tri_w.x + tri_w.y + tri_w.z);

	float destruction = clamp(max(COLOR.a, destruction_override), 0.0, 1.0);
	float dist_fade = 1.0 - smoothstep(28.0, 72.0, length(VERTEX));
	float eff_normal = normal_strength * dist_fade;

	// Variations macro anti-répétition à l'échelle de la plaine et des grandes galeries
	float macro_n = fbm_2d(world_pos.xz * 0.055);
	float rock_macro = triplanar_noise(world_pos, tri_w, 0.085);
	float height_t = clamp((world_pos.y - grass_min_y) / max(0.001, grass_max_y - grass_min_y), 0.0, 1.0);

	// Profondeur géologique ondulée alignée sur MineGenerationConfig (-12 m / -28 m / -52 m)
	float strata_y = world_pos.y + (rock_macro - 0.5) * 3.0;
	float t_to_lime = 1.0 - smoothstep(-14.0, -9.5, strata_y);
	float t_to_slate = 1.0 - smoothstep(-30.5, -25.0, strata_y);
	float t_to_basalt = 1.0 - smoothstep(-54.5, -49.0, strata_y);

	// Partition exacte des 4 couches souterraines (somme = 1.0 partout)
	float u_dirt = 1.0 - t_to_lime;
	float u_limestone = t_to_lime * (1.0 - t_to_slate);
	float u_slate = t_to_slate * (1.0 - t_to_basalt);
	float u_basalt = t_to_basalt;

	// Transition surface (Herbe) -> sous-sol (Terre / Strates rocheuses)
	float surface_dirt = 1.0 - smoothstep(0.46, 0.78, wn.y);
	float steep_cliff = 1.0 - smoothstep(0.18, 0.45, wn.y);
	float to_subsurface = clamp(max(smoothstep(0.05, 0.42, destruction), surface_dirt * 0.85), 0.0, 1.0);

	// Parois raides près de la surface : affleurement chaud de roche ocre-calcaire
	float is_forecourt_pad = smoothstep(0.30, 0.44, destruction) * (1.0 - smoothstep(0.48, 0.70, destruction));
	float cliff_rock = steep_cliff * u_dirt * (1.0 - is_forecourt_pad) * 0.45;
	float sub_dirt = max(0.0, u_dirt - cliff_rock);
	float sub_lime = u_limestone + cliff_rock;

	// Sols plats de galeries souterraines : lit de terre sombre & galets incrustés
	// face aux parois rocheuses sculptées (comme sur la référence de mine)
	float is_underground = 1.0 - smoothstep(-5.5, 0.0, world_pos.y);
	float cave_floor_mask = smoothstep(0.62, 0.88, wn.y) * is_underground;
	float mid_upper_cave = smoothstep(-48.0, -34.0, world_pos.y);
	float floor_patch = smoothstep(0.28, 0.68, fbm_2d(world_pos.xz * 0.22 + vec2(9.4, 3.8)));
	float cave_floor_dirt = cave_floor_mask * mid_upper_cave * mix(0.48, 0.82, floor_patch);

	// Déplace une fraction de la roche du plancher vers la strate terre/galets (conserve somme = 1.0)
	float floor_rock_keep = 1.0 - cave_floor_dirt;
	float w_grass = 1.0 - to_subsurface;
	float w_dirt = to_subsurface * (sub_dirt + (sub_lime + u_slate + u_basalt) * cave_floor_dirt);
	float w_limestone = to_subsurface * sub_lime * floor_rock_keep;
	float w_slate = to_subsurface * u_slate * floor_rock_keep;
	float w_basalt = to_subsurface * u_basalt * floor_rock_keep;
	float rock_weight = w_limestone + w_slate + w_basalt;

	// Touches discrètes de mousse souterraine en bordure des grottes supérieures
	float upper_cave = smoothstep(-26.0, -13.0, world_pos.y);
	float moss_patch = smoothstep(0.58, 0.84, fbm_2d(world_pos.xz * 0.28 + vec2(2.7, 6.1)));
	float cave_moss_mask = cave_floor_mask * upper_cave * moss_patch * to_subsurface;

	vec3 accum_albedo = vec3(0.0);
	vec3 accum_normal = vec3(0.0);
	float accum_rough = 0.0;
	float accum_w = 0.0;

	if (use_textures) {
		float moss_w = cave_moss_mask * 0.45;
		float sub_keep = 1.0 - moss_w;

		// 1. Herbe de surface (et touches de mousse de grottes supérieures)
		if (max(w_grass, moss_w) > 0.01) {
			vec3 ga;
			vec3 gn;
			float gr;
			sample_triplanar_pbr(
				grass_albedo, grass_normal, grass_roughness,
				world_pos, wn, tri_w, grass_uv_scale, eff_normal * 0.72,
				ga, gn, gr
			);
			vec3 meadow_tint = mix(vec3(0.84, 0.90, 0.84), vec3(1.16, 1.10, 0.88), smoothstep(0.22, 0.80, macro_n * 0.65 + height_t * 0.35));
			vec3 grass_shaded = ga * meadow_tint;

			if (w_grass > 0.01) {
				accum_albedo += grass_shaded * w_grass;
				accum_normal += gn * w_grass;
				accum_rough += gr * w_grass;
				accum_w += w_grass;
			}
			if (moss_w > 0.01) {
				vec3 moss_col = mix(ga * vec3(0.60, 0.84, 0.56), cave_moss_color, 0.42);
				accum_albedo += moss_col * moss_w;
				accum_normal += gn * moss_w;
				accum_rough += 0.92 * moss_w;
				accum_w += moss_w;
			}
		}

		float w_dirt_eff = w_dirt * sub_keep;
		float w_lime_eff = w_limestone * sub_keep;
		float w_slate_eff = w_slate * sub_keep;
		float w_basalt_eff = w_basalt * sub_keep;

		// 2. Terre sombre tassée & galets anguleux incrustés (0..-12 m & sols de grottes)
		if (w_dirt_eff > 0.01) {
			vec3 da;
			vec3 dn;
			float dr;
			sample_triplanar_pbr(
				dirt_albedo, dirt_normal, dirt_roughness,
				world_pos, wn, tri_w, dirt_uv_scale, eff_normal * 0.96,
				da, dn, dr
			);
			da *= mix(0.84, 1.12, macro_n);
			// En grotte profonde (-28..-48 m), assombrit légèrement la terre du sol pour l'accorder à l'ardoise
			float deep_floor_tint = smoothstep(-36.0, -24.0, world_pos.y);
			da *= mix(vec3(0.68, 0.67, 0.72), vec3(1.0, 0.98, 0.94), deep_floor_tint);
			// Préserve la teinte du parvis gravillonné (COLOR.a ≈ 0.44)
			da = mix(da, COLOR.rgb * 0.96, is_forecourt_pad * 0.62);
			accum_albedo += da * w_dirt_eff;
			accum_normal += dn * w_dirt_eff;
			accum_rough += dr * w_dirt_eff;
			accum_w += w_dirt_eff;
		}

		// 3. Parois ocre-grès sculptées (-12..-28 m)
		if (w_lime_eff > 0.01) {
			vec3 la;
			vec3 ln;
			float lr;
			sample_triplanar_pbr(
				limestone_albedo, limestone_normal, limestone_roughness,
				world_pos, wn, tri_w, limestone_uv_scale, eff_normal * 1.05,
				la, ln, lr
			);
			// Nuance macro chaude terre/ocre sur de grandes parois pour renforcer le côté peint à la main
			vec3 wall_tint = mix(vec3(0.82, 0.78, 0.72), vec3(1.14, 1.08, 0.96), rock_macro);
			la *= wall_tint;
			accum_albedo += la * w_lime_eff;
			accum_normal += ln * w_lime_eff;
			accum_rough += lr * w_lime_eff;
			accum_w += w_lime_eff;
		}

		// 4. Blocs d'ardoise sculptée #1E2024 (-28..-52 m)
		if (w_slate_eff > 0.01) {
			vec3 sa;
			vec3 sn;
			float sr;
			sample_triplanar_pbr(
				slate_albedo, slate_normal, slate_roughness,
				world_pos, wn, tri_w, slate_uv_scale, eff_normal * 1.08,
				sa, sn, sr
			);
			sa *= mix(0.84, 1.14, rock_macro);
			accum_albedo += sa * w_slate_eff;
			accum_normal += sn * w_slate_eff;
			accum_rough += sr * w_slate_eff;
			accum_w += w_slate_eff;
		}

		// 5. Basalte volcanique profond (-52..-78 m)
		if (w_basalt_eff > 0.01) {
			vec3 ba;
			vec3 bn;
			float br;
			sample_triplanar_pbr(
				basalt_albedo, basalt_normal, basalt_roughness,
				world_pos, wn, tri_w, basalt_uv_scale, eff_normal * 1.12,
				ba, bn, br
			);
			ba *= mix(0.82, 1.16, rock_macro);
			accum_albedo += ba * w_basalt_eff;
			accum_normal += bn * w_basalt_eff;
			accum_rough += br * w_basalt_eff;
			accum_w += w_basalt_eff;
		}

		float inv_w = 1.0 / max(0.0001, accum_w);
		accum_albedo *= inv_w;
		accum_rough *= inv_w;
	} else {
		vec3 grass_fb = mix(grass_low_color, grass_mid_color, clamp(height_t * 0.5 + macro_n * 0.5, 0.0, 1.0));
		grass_fb = mix(grass_fb, grass_dry_color, smoothstep(0.55, 0.88, macro_n) * 0.45);
		vec3 dirt_fb = mix(damp_soil_color, packed_dirt_color, macro_n);
		vec3 rock_fb = mix(COLOR.rgb, dark_rock_color, 0.16) * mix(0.88, 1.10, rock_macro);
		rock_fb = mix(rock_fb, cave_moss_color, cave_moss_mask * 0.55);

		accum_albedo = grass_fb * w_grass + dirt_fb * w_dirt + rock_fb * rock_weight;
		accum_normal = wn;
		accum_rough = 0.88 * w_grass + 0.90 * w_dirt + 0.80 * rock_weight;
	}

	// Humidité de grottes profondes & micro-éclats minéraux sous la lampe frontale
	float wetness_noise = triplanar_noise(world_pos + vec3(3.1, 6.5, 1.9), tri_w, 0.22);
	float wetness = smoothstep(0.50, 0.82, wetness_noise) * is_underground * rock_weight * (0.30 + u_basalt * 0.55 + cave_floor_mask * 0.25) * (1.0 - cave_moss_mask);
	accum_albedo *= mix(1.0, 0.76, wetness);

	float sparkle_n = triplanar_noise(world_pos, tri_w, 16.5);
	float mineral_sparkle = smoothstep(0.88, 0.96, sparkle_n) * (u_slate * 0.50 + u_basalt * 0.85) * rock_weight * (1.0 - cave_moss_mask);
	accum_albedo += vec3(0.09, 0.12, 0.17) * mineral_sparkle * 0.36;

	// Contraste directionnel marqué voûte/plancher pour accentuer les volumes sculptés en grotte
	float ceiling_depth_ao = mix(0.78, 1.04, clamp(wn.y * 0.5 + 0.5, 0.0, 1.0));
	float surface_ao = mix(0.88, 1.03, clamp(wn.y * 0.5 + 0.5, 0.0, 1.0));
	float slope_ao = mix(surface_ao, ceiling_depth_ao, is_underground);
	ALBEDO = clamp(accum_albedo * slope_ao, vec3(0.016), vec3(0.94));

	vec3 final_wn = length(accum_normal) > 0.001 ? normalize(accum_normal) : wn;
	NORMAL = normalize((VIEW_MATRIX * vec4(final_wn, 0.0)).xyz);

	float final_rough = mix(accum_rough, 0.34, wetness * 0.80);
	final_rough = mix(final_rough, 0.24, mineral_sparkle);
	ROUGHNESS = clamp(final_rough, 0.22, 0.97);
	SPECULAR = mix(0.16, mix(0.28, 0.58, max(wetness * 0.75, mineral_sparkle)), rock_weight);
	METALLIC = mineral_sparkle * 0.30;
}

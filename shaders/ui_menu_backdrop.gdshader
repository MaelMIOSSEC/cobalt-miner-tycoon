shader_type canvas_item;

// Arrière-plan atmosphérique de l'écran d'accueil :
// Flou subtil sur la scène 3D en direct, vignettage ardoise/cuivre chaud,
// léger dégradé directionnel côté menu pour garantir un contraste maximal,
// et poussières lumineuses dérivantes (braises cuivre & éclats bleu cobalt).

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;
uniform float blur_lod : hint_range(0.0, 4.0) = 1.65;
uniform float live_world_mix : hint_range(0.0, 1.0) = 0.86;
uniform vec4 tint_dark : source_color = vec4(0.095, 0.085, 0.078, 1.0);
uniform vec4 tint_copper : source_color = vec4(0.84, 0.50, 0.22, 1.0);
uniform vec4 tint_cobalt : source_color = vec4(0.18, 0.68, 1.0, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float dust_layer(vec2 uv, float scale, float speed, float time_val, float seed_offset) {
	vec2 p = uv * scale;
	p.y += time_val * speed;
	p.x += sin(time_val * 0.35 + p.y * 0.4 + seed_offset) * 0.35;
	vec2 id = floor(p);
	vec2 gv = fract(p) - 0.5;
	float rnd = hash21(id + seed_offset);
	vec2 offs = vec2(rnd - 0.5, fract(rnd * 37.13) - 0.5) * 0.62;
	float d = length(gv - offs);
	float radius = mix(0.025, 0.075, fract(rnd * 19.7));
	float twinkle = 0.55 + 0.45 * sin(time_val * (1.8 + rnd * 2.5) + rnd * 12.0);
	float glow = smoothstep(radius, radius * 0.15, d) * twinkle;
	return glow * step(0.68, rnd);
}

void fragment() {
	vec2 uv = SCREEN_UV;

	// Échantillonnage adouci du monde 3D en arrière-plan
	vec3 world_col = textureLod(screen_texture, uv, blur_lod).rgb;

	// Fond procédural de secours chaleureux (utilisé si la scène menu est lancée seule)
	float grad_y = smoothstep(0.0, 1.0, uv.y);
	vec3 fallback_col = mix(vec3(0.13, 0.115, 0.105), vec3(0.055, 0.068, 0.095), grad_y);
	float cavern_glow = exp(-length((uv - vec2(0.76, 0.58)) * vec2(1.4, 1.9)) * 2.4);
	fallback_col += tint_cobalt.rgb * cavern_glow * 0.22;

	vec3 base_col = mix(fallback_col, world_col, live_world_mix);

	// Traitement colorimétrique chaud & contraste panneau gauche
	float left_scrim = smoothstep(0.78, 0.12, uv.x);
	base_col = mix(base_col, tint_dark.rgb, 0.30 + left_scrim * 0.48);

	// Halo cuivre chaleureux en haut à gauche + lueur cobalt discrète à droite
	float copper_glow = exp(-length((uv - vec2(0.12, 0.16)) * vec2(1.3, 1.6)) * 2.2);
	float cobalt_glow = exp(-length((uv - vec2(0.84, 0.68)) * vec2(1.2, 1.4)) * 2.1);
	base_col += tint_copper.rgb * copper_glow * 0.14;
	base_col += tint_cobalt.rgb * cobalt_glow * 0.16;

	// Poussières minérales flottantes (cuivre & cobalt)
	float t = TIME;
	float embers = dust_layer(uv, 14.0, 0.22, t, 3.1);
	float cobalt_motes = dust_layer(uv, 11.0, 0.16, t, 17.7);
	base_col += tint_copper.rgb * embers * 0.55;
	base_col += tint_cobalt.rgb * cobalt_motes * 0.65;

	// Vignettage industriel subtil
	vec2 centered = uv - 0.5;
	float vig = smoothstep(0.82, 0.26, length(centered * vec2(1.15, 1.0)));
	base_col *= mix(0.62, 1.0, vig);

	// Lignes de trame industrielles ultra-subtiles
	float scan = sin(uv.y * 420.0) * 0.008;
	base_col += scan;

	COLOR = vec4(base_col, 1.0);
}

shader_type canvas_item;

// Panneau latéral gauche style industriel (Moon Sweepers / Mine de Cobalt) :
// - draw_mode = 0 : fond gris ardoise mat (#202226) avec grain discret (#191B1E)
//   découpé en diagonale (634/680 en haut -> 562/680 en bas)
// - draw_mode = 1 : bordure de chantier diagonale noir (#141414) / orange vif (#F58220)
//   + ombre douce projetée sur la scène 3D nette.

uniform int draw_mode = 0;
uniform vec4 panel_color : source_color = vec4(0.1255, 0.1333, 0.1490, 1.0);
uniform vec4 grain_color : source_color = vec4(0.0980, 0.1059, 0.1176, 1.0);
uniform vec4 stripe_amber : source_color = vec4(0.9608, 0.5098, 0.1255, 1.0);
uniform vec4 stripe_black : source_color = vec4(0.0784, 0.0784, 0.0784, 1.0);
uniform vec4 seam_color : source_color = vec4(0.0667, 0.0745, 0.0863, 1.0);
uniform float top_edge_ratio : hint_range(0.50, 0.98) = 0.935;
uniform float bottom_edge_ratio : hint_range(0.50, 0.98) = 0.835;
uniform float stripe_width_ratio : hint_range(0.015, 0.08) = 0.038;
uniform float stripe_period_px : hint_range(12.0, 48.0) = 24.0;
uniform float shadow_width_px : hint_range(0.0, 60.0) = 28.0;
uniform vec2 rect_size = vec2(408.0, 648.0);

float slate_grain(vec2 px) {
	vec2 cell = mod(px, 42.0);
	float d1 = smoothstep(2.4, 1.2, length(cell - vec2(8.0, 10.0)));
	float d2 = smoothstep(1.8, 0.9, length(cell - vec2(30.0, 7.0)));
	float d3 = smoothstep(2.8, 1.4, length(cell - vec2(19.0, 24.0)));
	float d4 = smoothstep(2.0, 1.0, length(cell - vec2(35.0, 32.0)));
	float d5 = smoothstep(1.7, 0.8, length(cell - vec2(7.0, 35.0)));
	return clamp(d1 + d2 + d3 + d4 + d5, 0.0, 1.0);
}

void fragment() {
	vec2 px = UV * rect_size;
	float edge_x = mix(top_edge_ratio, bottom_edge_ratio, UV.y) * rect_size.x;
	float stripe_w = max(11.0, stripe_width_ratio * rect_size.x);
	float dist = px.x - edge_x; // < 0 dans le panneau, > 0 dans la scène 3D

	if (draw_mode == 0) {
		if (dist > 0.0) {
			discard;
		}
		float g = slate_grain(px);
		vec3 col = mix(panel_color.rgb, grain_color.rgb, g * 0.82);
		float subtle_grad = mix(1.02, 0.96, UV.y);
		COLOR = vec4(col * subtle_grad, 1.0);
	} else {
		float seam_start = -stripe_w - 2.0;
		float stripe_start = -stripe_w;

		if (dist < seam_start) {
			discard;
		} else if (dist <= 0.0) {
			float diag = mod(px.x + px.y, stripe_period_px) / stripe_period_px;
			float aa = 1.4 / stripe_period_px;
			float is_amber = smoothstep(0.5 - aa, 0.5 + aa, diag) * (1.0 - smoothstep(1.0 - aa, 1.0, diag));
			vec3 hazard = mix(stripe_black.rgb, stripe_amber.rgb, is_amber);

			float stripe_mask = smoothstep(stripe_start - 0.8, stripe_start + 0.8, dist);
			vec3 col = mix(seam_color.rgb, hazard, stripe_mask);

			float outer_rim = smoothstep(-2.0, 0.0, dist);
			col = mix(col, seam_color.rgb, outer_rim * 0.85);
			COLOR = vec4(col, 1.0);
		} else if (dist < shadow_width_px) {
			float t = 1.0 - clamp(dist / max(1.0, shadow_width_px), 0.0, 1.0);
			COLOR = vec4(0.0, 0.0, 0.0, t * t * 0.42);
		} else {
			discard;
		}
	}
}

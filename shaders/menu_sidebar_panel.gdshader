shader_type canvas_item;

// Panneau latéral gauche style industriel (Moon Sweepers) :
// - draw_mode = 0 : fond gris ardoise mat (#1E2024) découpé en diagonale à droite
// - draw_mode = 1 : bordure de chantier diagonale noir (#141414) / ambre (#F59E0B)
//   + ombre douce projetée sur la scène 3D nette (permet aux boutons pleine largeur
//   d'affleurer exactement la bande diagonale à toute résolution).

uniform int draw_mode = 0;
uniform vec4 panel_color : source_color = vec4(0.118, 0.125, 0.141, 1.0);
uniform vec4 stripe_amber : source_color = vec4(0.961, 0.620, 0.043, 1.0);
uniform vec4 stripe_black : source_color = vec4(0.078, 0.078, 0.078, 1.0);
uniform vec4 seam_color : source_color = vec4(0.055, 0.058, 0.066, 1.0);
uniform float top_edge_ratio : hint_range(0.50, 0.98) = 0.92;
uniform float bottom_edge_ratio : hint_range(0.50, 0.98) = 0.88;
uniform float stripe_width_ratio : hint_range(0.015, 0.08) = 0.036;
uniform float stripe_period_px : hint_range(12.0, 48.0) = 24.0;
uniform float shadow_width_px : hint_range(0.0, 60.0) = 26.0;
uniform vec2 rect_size = vec2(480.0, 720.0);

void fragment() {
	vec2 px = UV * rect_size;
	float edge_x = mix(top_edge_ratio, bottom_edge_ratio, UV.y) * rect_size.x;
	float stripe_w = max(12.0, stripe_width_ratio * rect_size.x);
	float dist = px.x - edge_x; // < 0 dans le panneau, > 0 dans la scène 3D

	if (draw_mode == 0) {
		if (dist > 0.0) {
			discard;
		}
		float subtle_grad = mix(1.03, 0.95, UV.y);
		COLOR = vec4(panel_color.rgb * subtle_grad, 1.0);
	} else {
		float seam_start = -stripe_w - 2.5;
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
			col = mix(col, stripe_black.rgb * 0.65, outer_rim * 0.7);
			COLOR = vec4(col, 1.0);
		} else if (dist < shadow_width_px) {
			float t = 1.0 - clamp(dist / max(1.0, shadow_width_px), 0.0, 1.0);
			COLOR = vec4(0.02, 0.024, 0.032, t * t * 0.44);
		} else {
			discard;
		}
	}
}

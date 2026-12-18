shader_type canvas_item;

// Bande de chantier horizontale (6 px en tête des modales et cartes de statut) :
// Rayures diagonales -45° orange chantier (#F58220) et noir profond (#141414).

uniform vec4 stripe_orange : source_color = vec4(0.961, 0.510, 0.125, 1.0);
uniform vec4 stripe_black : source_color = vec4(0.078, 0.078, 0.078, 1.0);
uniform float period_px : hint_range(8.0, 48.0) = 22.0;
uniform vec2 rect_size = vec2(960.0, 6.0);

void fragment() {
	vec2 px = UV * rect_size;
	float diag = mod(px.x - px.y, period_px) / period_px;
	float aa = 1.2 / period_px;
	float is_orange = smoothstep(0.5 - aa, 0.5 + aa, diag) * (1.0 - smoothstep(1.0 - aa, 1.0, diag));
	vec3 col = mix(stripe_black.rgb, stripe_orange.rgb, is_orange);
	COLOR = vec4(col, 1.0);
}

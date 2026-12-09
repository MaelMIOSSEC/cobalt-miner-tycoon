shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Bande de chantier diagonale 3D noir (#141414) et ambre (#F59E0B) en coordonnées monde.
// Rendu mat/satiné stylisé sans texture externe ni étirement UV.

uniform vec3 amber_color : source_color = vec3(0.961, 0.620, 0.043);
uniform vec3 black_color : source_color = vec3(0.078, 0.078, 0.082);
uniform float stripe_scale = 1.15;
uniform float roughness_val : hint_range(0.3, 1.0) = 0.72;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float diag = fract((world_pos.x + world_pos.z + world_pos.y * 1.15) * stripe_scale);
	float aa = 0.035;
	float is_amber = smoothstep(0.5 - aa, 0.5 + aa, diag) * (1.0 - smoothstep(1.0 - aa, 1.0, diag));
	ALBEDO = mix(black_color, amber_color, is_amber);
	ROUGHNESS = roughness_val;
	METALLIC = 0.08;
	SPECULAR = 0.25;
}

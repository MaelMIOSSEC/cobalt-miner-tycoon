shader_type spatial;
render_mode cull_disabled, diffuse_burley;

// Shader ultra-léger pour les touffes d'herbe et fleurs en MultiMeshInstance3D.
// Légère ondulation au vent + normale adoucie vers le haut pour éviter les faces noires.

uniform float wind_speed = 2.0;
uniform float wind_strength = 0.055;
uniform float roughness_val : hint_range(0.4, 1.0) = 0.84;

void vertex() {
	vec3 world_origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float h_weight = clamp(VERTEX.y * 2.2, 0.0, 1.0);
	float phase = TIME * wind_speed + world_origin.x * 0.37 + world_origin.z * 0.29;
	VERTEX.x += sin(phase) * wind_strength * h_weight * h_weight;
	VERTEX.z += cos(phase * 0.83 + 1.2) * (wind_strength * 0.65) * h_weight * h_weight;
	// Adoucit l'éclairage des brins fins vers la verticale (look maquette chaleureux)
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.72));
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = roughness_val;
	SPECULAR = 0.12;
}

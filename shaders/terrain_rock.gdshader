shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// Shader procédural léger sans aucune texture externe.
// Utilise la couleur de sommet (strates + herbe) et ajoute un micro-grain minéral
// en coordonnées monde pour renforcer la lisibilité du relief dans les galeries.

uniform float roughness_base : hint_range(0.0, 1.0) = 0.88;
uniform float grain_strength : hint_range(0.0, 0.25) = 0.065;
uniform float grain_scale : hint_range(0.5, 16.0) = 3.2;

varying vec3 world_pos;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float value_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);

	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));

	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);

	float nxy0 = mix(nx00, nx10, f.y);
	float nxy1 = mix(nx01, nx11, f.y);
	return mix(nxy0, nxy1, f.z);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float grain = value_noise(world_pos * grain_scale);
	float micro = value_noise(world_pos * (grain_scale * 2.7));
	float variation = ((grain * 0.65 + micro * 0.35) - 0.5) * 2.0 * grain_strength;

	ALBEDO = clamp(COLOR.rgb + vec3(variation), vec3(0.02), vec3(1.0));
	ROUGHNESS = clamp(roughness_base - variation * 0.4, 0.45, 0.98);
	METALLIC = 0.04;
}

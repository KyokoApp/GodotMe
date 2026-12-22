shader_type spatial;
render_mode cull_disabled, diffuse_burley;
varying vec2 world_pos;
void vertex() { world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() {
	vec2 world = world_pos;
	float wave = sin(world.x * 0.11 + TIME * 0.65) * sin(world.y * 0.14 - TIME * 0.45);
	float shimmer = pow(max(0.0, sin(world.x * 0.17 + world.y * 0.23 + TIME * 0.65)), 12.0);
	ALBEDO = mix(vec3(0.035, 0.13, 0.19), vec3(0.08, 0.25, 0.30), wave * 0.5 + 0.5);
	ALBEDO += vec3(0.045, 0.07, 0.07) * shimmer;
	ROUGHNESS = 0.48;
	METALLIC = 0.08;
}

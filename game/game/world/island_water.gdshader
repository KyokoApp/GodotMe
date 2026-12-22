shader_type spatial;
render_mode cull_disabled, diffuse_burley;
varying vec2 world_pos;
void vertex() { world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() {
	// Coast outline matches Diorama.coast_radius. This is shading only: the
	// water and ground geometry, collision and walkable boundary are unchanged.
	float angle = atan(world_pos.y, world_pos.x);
	float coast = 135.0 * (1.0 + 0.085 * sin(angle * 3.0 + 0.6) + 0.045 * sin(angle * 5.0 - 1.2) + 0.025 * sin(angle * 8.0 + 1.4));
	float distance_from_coast = length(world_pos) - coast;
	float shallow = 1.0 - smoothstep(0.0, 18.0, max(distance_from_coast, 0.0));
	// Overlapping travelling ripples instead of the old large stationary grid.
	float wave_a = sin(dot(world_pos, vec2(0.17, 0.065)) - TIME * 0.58);
	float wave_b = sin(dot(world_pos, vec2(-0.08, 0.21)) - TIME * 0.42);
	float wave_c = sin(dot(world_pos, vec2(0.31, -0.16)) - TIME * 0.72);
	float ripples = wave_a * 0.48 + wave_b * 0.32 + wave_c * 0.20;
	vec3 deep = vec3(0.035, 0.14, 0.24);
	vec3 lagoon = vec3(0.08, 0.33, 0.36);
	vec3 color = mix(deep, lagoon, shallow * 0.75);
	color *= 0.91 + 0.13 * (ripples * 0.5 + 0.5);
	float glint = smoothstep(0.78, 0.98, ripples) * 0.10;
	color += vec3(0.26, 0.40, 0.43) * glint;
	// Very narrow, softly animated foam right at the shoreline.
	float foam_width = 0.55 + 0.25 * sin(TIME * 0.8 + angle * 7.0);
	float foam = 1.0 - smoothstep(foam_width, foam_width + 1.0, abs(distance_from_coast + 0.7 + wave_a * 0.18));
	color = mix(color, vec3(0.64, 0.79, 0.73), foam * 0.46);
	ALBEDO = color;
	ROUGHNESS = mix(0.38, 0.58, shallow);
	METALLIC = 0.04;
}

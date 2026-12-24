shader_type spatial;
render_mode unshaded, blend_mix, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
// A flying ball of water: clear in the middle, pale at the edge, with a glint.
uniform float seed = 0.0;
uniform float core = 0.0; // The big ball carries the violet of the monster.

void vertex() {
	VERTEX *= 1.0 + 0.07 * sin(VERTEX.y * 9.0 + TIME * 17.0 + seed) + 0.05 * sin(VERTEX.x * 11.0 - TIME * 13.0);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	float facing = clamp(dot(n, normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - facing, 1.7);
	float band = 0.5 + 0.5 * sin(n.y * 9.0 + n.x * 5.0 + TIME * 11.0 + seed);
	vec3 water = mix(vec3(0.03, 0.28, 0.95), vec3(0.12, 0.72, 1.15), band * 0.6);
	float turn = atan(n.y, n.x);
	float swirl = smoothstep(0.35, 0.8, 0.5 + 0.5 * sin(turn * 2.0 + (1.0 - facing) * 9.0 - TIME * 12.0)) * smoothstep(0.45, 0.9, facing);
	water = mix(water, vec3(0.38, 0.13, 1.20), swirl * core);
	water = mix(water, vec3(0.75, 1.15, 1.30), rim);
	float glint = smoothstep(0.955, 0.975, dot(n, normalize(vec3(-0.40, 0.62, 0.68))));
	glint = max(glint, smoothstep(0.985, 0.992, dot(n, normalize(vec3(0.42, -0.45, 0.78)))) * 0.8);
	ALBEDO = mix(water, vec3(1.8), glint);
	ALPHA = clamp(max(mix(0.62, 0.95, rim), glint), 0.0, 1.0);
}

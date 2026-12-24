shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// A crescent of ice that leaves the blade and flies on ahead (towards UV.y = 1).
uniform float progress = 1.0;
uniform float seed = 0.0;

float hash11(float p) { return fract(sin(p * 91.345 + seed) * 47453.5453); }

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float turn = atan(p.x, p.y); // 0 straight ahead.
	float span = 1.0 - smoothstep(0.55, 1.45, abs(turn));
	float outer = 0.95;
	float thick = 0.34 * span * mix(1.0, 0.45, progress);
	float in_from_edge = (outer - r) / max(thick, 0.001);
	float body = step(0.0, in_from_edge) * smoothstep(1.0, 0.1, in_from_edge) * span;
	float edge = smoothstep(0.16, 0.0, abs(in_from_edge - 0.05)) * span;
	// Torn into needles towards its back.
	float cell = floor((turn + 2.0) * 13.0);
	float lane = abs(fract((turn + 2.0) * 13.0) - 0.5) * 2.0;
	float needle = smoothstep(0.7, 0.0, lane) * smoothstep(outer - thick * mix(1.3, 2.6, hash11(cell)), outer - thick * 0.6, r) * step(r, outer) * span * 0.6;
	float fade = smoothstep(0.0, 0.06, progress) * (1.0 - smoothstep(0.45, 1.0, progress));
	float glow = max(body, needle);
	ALBEDO = (mix(vec3(0.10, 0.52, 1.0), vec3(0.55, 0.90, 1.0), body) * glow + vec3(0.92, 1.0, 1.0) * edge) * fade;
	ALPHA = clamp(glow * 0.45 + edge * 0.5, 0.0, 1.0) * fade;
}

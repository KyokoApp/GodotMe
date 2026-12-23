shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Thin ground ring with frost needles racing outward. One quad, one draw call.
uniform float progress = 1.0;
uniform float seed = 0.0;

float hash11(float p) { return fract(sin(p * 91.345 + seed) * 47453.5453); }

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float turn = atan(p.y, p.x) / TAU + 0.5;
	float grow = 1.0 - pow(1.0 - progress, 3.0);
	float radius = mix(0.12, 0.90, grow);
	float width = mix(0.075, 0.012, grow);
	float gap = r - radius;
	float ring = exp(-abs(gap) / width);
	float wake = smoothstep(-0.30, 0.0, gap) * step(gap, 0.0) * 0.28;
	float cell = floor(turn * 40.0);
	float lane = abs(fract(turn * 40.0) - 0.5) * 2.0;
	float reach = mix(0.35, 1.0, hash11(cell));
	float needle = smoothstep(0.55, 0.0, lane) * step(0.35, hash11(cell + 9.0))
		* smoothstep(radius * 0.25, radius * 0.7, r) * smoothstep(radius * reach + 0.02, radius * reach - 0.06, r);
	float glow = ring + wake + needle * 0.75;
	float fade = pow(1.0 - progress, 1.2) * smoothstep(1.0, 0.94, r);
	ALBEDO = mix(vec3(0.06, 0.55, 1.0), vec3(0.92, 1.0, 1.0), clamp(ring + needle * 0.5, 0.0, 1.0));
	ALPHA = clamp(glow, 0.0, 1.0) * fade;
}

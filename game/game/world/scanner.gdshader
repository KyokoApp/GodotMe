shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
uniform float progress : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float radius = length(p);
	float fade = smoothstep(0.0, 0.16, progress) * (1.0 - smoothstep(0.76, 1.0, progress));
	float sweep = smoothstep(0.0, 0.8, progress) * 0.88;
	float ring = 1.0 - smoothstep(0.012, 0.040, abs(radius - sweep));
	float inner = 1.0 - smoothstep(0.008, 0.025, abs(radius - sweep * 0.58));
	float lines = pow(max(0.0, sin((p.x + p.y) * 36.0 - progress * 10.0)), 12.0) * 0.12;
	float mask = (1.0 - smoothstep(sweep - 0.08, sweep + 0.05, radius));
	vec3 color = mix(vec3(0.13, 0.88, 0.94), vec3(0.51, 0.29, 1.0), smoothstep(0.0, 0.9, radius));
	ALBEDO = color;
	EMISSION = color * 1.4;
	ALPHA = fade * (ring * 0.8 + inner * 0.35 + lines * mask);
}

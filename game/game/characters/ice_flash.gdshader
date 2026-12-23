shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
// Contact flash: one long streak along the cut, a short cross streak and a core.
uniform float progress = 1.0;
uniform float size = 1.0;
uniform vec3 cut = vec3(1.0, 0.0, 0.0);
varying vec2 axis;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= size * mix(0.55, 1.0, sqrt(progress));
	vec2 on_screen = (VIEW_MATRIX * vec4(cut, 0.0)).xy;
	axis = length(on_screen) > 0.05 ? normalize(on_screen) : vec2(0.8, 0.6);
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	vec2 q = vec2(dot(p, axis), dot(p, vec2(-axis.y, axis.x)));
	float border = smoothstep(1.0, 0.72, length(p));
	float thin = 0.020 + 0.05 * (1.0 - progress);
	float slash = exp(-abs(q.y) / (thin * max(1.0 - abs(q.x), 0.02) * 1.9)) * smoothstep(1.0, 0.1, abs(q.x));
	float bar = exp(-abs(q.x) / (thin * 0.8 * max(1.0 - abs(q.y) * 1.9, 0.02))) * smoothstep(0.52, 0.05, abs(q.y));
	vec2 d = vec2(q.x + q.y, q.x - q.y) * 0.7071;
	float spark = (exp(-abs(d.x) * 45.0) * smoothstep(0.34, 0.0, abs(d.y)) + exp(-abs(d.y) * 45.0) * smoothstep(0.34, 0.0, abs(d.x))) * 0.8;
	float core = exp(-dot(p, p) * 26.0);
	float glow = (slash + bar + spark + core * 1.2) * border;
	float fade = 1.0 - smoothstep(0.35, 1.0, progress);
	ALBEDO = mix(vec3(0.08, 0.62, 1.0), vec3(1.0), clamp(glow * 0.85, 0.0, 1.0));
	ALPHA = clamp(glow, 0.0, 1.0) * fade;
}

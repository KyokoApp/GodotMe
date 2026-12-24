shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
// A blow is coming: a golden star that snaps open on the attacker and closes again.
uniform float progress = 1.0;
uniform float size = 1.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= size;
}

float needle(vec2 p, float width, float reach) {
	float taper = max(1.0 - abs(p.x) / reach, 0.0);
	return exp(-abs(p.y) / (width * taper + 0.0005)) * smoothstep(0.0, 0.25, taper);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float open = 1.0 - pow(1.0 - clamp(progress / 0.22, 0.0, 1.0), 3.0);
	float fade = 1.0 - smoothstep(0.35, 1.0, progress);
	float turn = 0.32 * (1.0 - progress);
	vec2 q = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * p;
	float width = 0.035 * fade + 0.004;
	vec2 slant = vec2(q.x + q.y, q.y - q.x) * 0.7071;
	float star = max(needle(q, width, open), needle(q.yx, width, open));
	star = max(star, max(needle(slant, width * 0.6, open * 0.45), needle(slant.yx, width * 0.6, open * 0.45)));
	float core = exp(-r * r * 60.0);
	float ring = smoothstep(0.05, 0.0, abs(r - open * 0.62)) * (1.0 - smoothstep(0.1, 0.6, progress)) * 0.45;
	float hot = clamp(star + core, 0.0, 1.0);
	ALBEDO = mix(vec3(1.0, 0.58, 0.08), vec3(1.0, 0.97, 0.82), hot * hot);
	ALPHA = clamp(hot + ring + exp(-r * 6.0) * 0.35, 0.0, 1.0) * fade * smoothstep(1.0, 0.85, r);
}

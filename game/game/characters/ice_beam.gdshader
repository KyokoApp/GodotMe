shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The falling slash of ULT: a needle of light that thins out and climbs away.
uniform float progress = 1.0;

void vertex() {
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	VERTEX = MODEL_MATRIX[3].xyz + right * VERTEX.x + vec3(0.0, VERTEX.y, 0.0);
	MODELVIEW_MATRIX = VIEW_MATRIX;
}

void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	float y = 1.0 - UV.y;
	float taper = smoothstep(1.0, 0.30, y);
	float width = mix(0.16, 0.02, sqrt(progress)) * mix(0.25, 1.0, taper);
	float core = exp(-x * x / (width * width));
	float glow = exp(-x * 5.0) * smoothstep(1.0, 0.7, x) * 0.40 * taper;
	float foot = smoothstep(progress * 0.8 - 0.25, progress * 0.8, y + 0.12);
	float light = (core + glow) * taper * foot * (1.0 - smoothstep(0.35, 1.0, progress));
	ALBEDO = mix(vec3(0.10, 0.58, 1.0), vec3(0.94, 1.0, 1.0), clamp(core, 0.0, 1.0));
	ALPHA = clamp(light, 0.0, 1.0);
}

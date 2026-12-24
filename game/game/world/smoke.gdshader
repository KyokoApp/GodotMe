shader_type spatial;
// One puff of steam: a soft ragged ball that always faces the camera.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform sampler2D noise_tex : filter_linear, repeat_enable;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0]), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1]), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	vec2 q = UV - 0.5;
	float torn = textureLod(noise_tex, UV * 0.22 + COLOR.r, 0.0).r;
	float body = 1.0 - smoothstep(0.20, 0.48, length(q) + (torn - 0.5) * 0.22);
	ALBEDO = mix(vec3(0.62, 0.60, 0.64), vec3(0.93, 0.89, 0.83), smoothstep(0.35, -0.35, q.y + q.x * 0.4));
	ALPHA = body * COLOR.a * 0.5;
}

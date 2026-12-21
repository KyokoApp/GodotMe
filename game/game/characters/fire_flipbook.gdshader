shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D fire_texture : source_color, filter_linear, repeat_disable;
uniform float opacity : hint_range(0.0, 1.0) = 0.8;
uniform float phase_offset = 0.0;

void vertex() {
	// Camera-facing while retaining the mesh scale used by the trail fade.
	vec3 s = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * s.x, INV_VIEW_MATRIX[1] * s.y, INV_VIEW_MATRIX[2] * s.z, MODEL_MATRIX[3]);
}
void fragment() {
	float frame = mod(floor(TIME * 24.0 + phase_offset), 64.0);
	vec2 tile = vec2(mod(frame, 8.0), floor(frame / 8.0));
	vec2 uv = (tile + mix(vec2(0.02), vec2(0.98), UV)) / 8.0;
	vec3 flame = texture(fire_texture, uv).rgb;
	float luminance = max(flame.r, max(flame.g, flame.b));
	ALBEDO = flame;
	ALPHA = opacity * smoothstep(0.015, 0.18, luminance);
}

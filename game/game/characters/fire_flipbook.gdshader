shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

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
	// Discrete warm bands give a cleaner anime silhouette instead of a
	// blown-out white photographic blob on mobile's compatibility renderer.
	float heat = clamp(luminance, 0.0, 1.0);
	vec3 color = mix(vec3(0.8, 0.035, 0.005), vec3(1.0, 0.26, 0.015), smoothstep(0.12, 0.4, heat));
	color = mix(color, vec3(1.0, 0.65, 0.12), smoothstep(0.5, 0.9, heat));
	ALBEDO = color;
	ALPHA = opacity * smoothstep(0.07, 0.28, luminance);
}

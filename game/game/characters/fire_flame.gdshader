shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;

uniform float phase_offset = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 0.8;

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash2(i), hash2(i + vec2(1.0, 0.0)), f.x),
		mix(hash2(i + vec2(0.0, 1.0)), hash2(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() {
	// Face the camera without requiring a texture, imported resource or plugin.
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	float y = 1.0 - UV.y;
	float time = TIME * 2.5 + phase_offset;
	float n = noise2(vec2(UV.x * 5.0 + phase_offset, y * 5.5 - time));
	float detail = noise2(vec2(UV.x * 11.0 - time * 0.3, y * 10.0 - time * 1.6));
	float sway = (n - 0.5) * (0.12 + y * 0.23);
	float width = max(0.015, 0.46 * pow(1.0 - y, 0.75) * (0.78 + 0.35 * n));
	float edge = abs(UV.x - 0.5 + sway);
	float mask = (1.0 - smoothstep(width * 0.55, width, edge)) * smoothstep(0.0, 0.10, y);
	mask *= 1.0 - smoothstep(0.65, 1.0, y + (detail - 0.5) * 0.18);
	float heat = clamp((1.0 - y) * 0.65 + (1.0 - edge / max(width, 0.001)) * 0.55, 0.0, 1.0);
	vec3 color = mix(vec3(0.85, 0.07, 0.005), vec3(1.0, 0.42, 0.015), smoothstep(0.15, 0.7, heat));
	color = mix(color, vec3(1.0, 0.96, 0.58), smoothstep(0.76, 1.0, heat));
	ALBEDO = color;
	ALPHA = mask * opacity;
}

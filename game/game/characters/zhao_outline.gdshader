shader_type spatial;
// Inverted hull. TANGENT holds the averaged normal (see ZhaoVisual), so hard
// edges on the sword stay closed. The width is measured in screen pixels.
render_mode cull_front, unshaded, shadows_disabled, fog_disabled;

uniform vec4 line_color : source_color = vec4(0.045, 0.055, 0.11, 1.0);
uniform float line_pixels = 1.7;

void vertex() {
	vec3 view = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Same place on screen but slightly deeper: folds and hair never leak specks.
	view *= 1.0 + 0.035 / max(length(view), 0.1);
	vec4 clip = PROJECTION_MATRIX * vec4(view, 1.0);
	vec3 smooth_normal = normalize((MODELVIEW_MATRIX * vec4(TANGENT, 0.0)).xyz);
	// Scale with the screen height, and thin out when she is far away.
	float width = line_pixels * (2.0 / 720.0) * min(clip.w, 6.0);
	vec2 aspect = vec2(VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, 1.0);
	clip.xy += smooth_normal.xy * vec2(aspect.x, sign(PROJECTION_MATRIX[1][1])) * width;
	POSITION = clip;
}

void fragment() {
	ALBEDO = line_color.rgb;
}

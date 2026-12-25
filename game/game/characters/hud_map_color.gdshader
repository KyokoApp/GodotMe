shader_type canvas_item;
// The island's painted relief is grey; this maps its light and shade onto the
// soft palette of the final HUD picture: deep teal water, olive land, cream
// roads and peaks. The ramp is a one-dimensional gradient built at run time.
uniform sampler2D ramp : filter_linear, repeat_disable;
uniform float contrast = 0.9;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	// Lift the mid tones so the land keeps its shape instead of going flat.
	float t = clamp(pow(lum, contrast), 0.0, 1.0);
	vec3 shade = texture(ramp, vec2(t, 0.5)).rgb;
	COLOR = vec4(shade, tex.a * COLOR.a) * vec4(COLOR.rgb, 1.0);
}

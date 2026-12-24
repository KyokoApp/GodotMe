shader_type spatial;
// The wagon's inside. Its light is part of the paint (tools/build_railway.py).
render_mode cull_disabled, unshaded;

void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(1.75)) * vec3(1.05, 1.0, 0.94);
}

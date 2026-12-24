shader_type spatial;
// Window panes: hardly there from inside, a soft slanted shine from outside.
render_mode cull_disabled, unshaded, depth_draw_never;
varying vec3 own;

void vertex() { own = VERTEX; }

void fragment() {
	float flat_view = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	float band = smoothstep(0.72, 0.80, fract((own.z + own.y * 0.6) * 0.42)) * (1.0 - smoothstep(0.93, 0.98, fract((own.z + own.y * 0.6) * 0.42)));
	ALBEDO = vec3(0.88, 0.84, 0.78);
	ALPHA = 0.045 + 0.05 * band + 0.38 * pow(flat_view, 4.0);
}

shader_type spatial;
// A bank of thin mist over the sea, where the line leaves the view.
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#include "res://game/world/ground_color.gdshaderinc"
uniform vec3 horizon : source_color = vec3(0.8, 0.9, 0.95);

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float puff = noise2(UV * vec2(7.0, 2.0) + TIME * 0.02) * 0.6 + noise2(UV * vec2(15.0, 5.0) - TIME * 0.015) * 0.4;
	float wide = 1.0 - smoothstep(0.35, 1.0, abs(q.x));
	float high = smoothstep(0.0, 0.75, UV.y + (puff - 0.5) * 0.35);
	ALBEDO = horizon;
	ALPHA = wide * high * 0.92;
}

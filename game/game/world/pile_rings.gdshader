shader_type spatial;
// Two piles in moving water: a thin ragged edge of foam and rings that run out.
render_mode cull_disabled, diffuse_lambert, specular_disabled, depth_draw_never, shadows_disabled;
#include "res://game/world/ground_color.gdshaderinc"
const float PILE = 0.70; // Metres from the middle of the track, at the water.
varying vec3 place;
varying vec2 own;

void vertex() {
	own = VERTEX.xz;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float away = length(VERTEX);
	float torn = noise2(place.xz * 3.3 + TIME * 0.2);
	float d = length(vec2(abs(own.x) - PILE, own.y));
	float beat = TIME * 0.45 + hash21(floor(MODEL_MATRIX[3].xz));
	float grown = fract(beat);
	float collar = 1.0 - smoothstep(0.05, 0.13, abs(d - 0.19 - (torn - 0.5) * 0.12));
	float ring = (1.0 - smoothstep(0.02, 0.10, abs(d - 0.25 - grown * 0.95 + (torn - 0.5) * 0.10))) * (1.0 - grown) * smoothstep(0.0, 0.15, grown);
	ALBEDO = vec3(0.80, 0.80, 0.78);
	ALPHA = max(collar * 0.55 * smoothstep(0.25, 0.6, torn), ring * 0.40) * (1.0 - smoothstep(40.0, 75.0, away));
	ROUGHNESS = 1.0;
}

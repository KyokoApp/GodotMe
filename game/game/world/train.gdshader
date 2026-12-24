shader_type spatial;
// Painted metal and wood of the train, coloured per vertex, with the same uneven
// tones and blue foot shade as everything else on the islands.
render_mode cull_disabled, diffuse_lambert, specular_disabled;
#include "res://game/world/ground_color.gdshaderinc"
uniform vec3 to_sun = vec3(0.367, 0.755, 0.544);
varying vec3 own;
varying float sky_side;

void vertex() {
	own = VERTEX;
	sky_side = NORMAL.y;
}

void fragment() {
	vec3 color = pow(COLOR.rgb, vec3(1.6));
	float blotch = noise2(vec2(own.z + own.x * 0.8, own.y * 0.9 + own.x * 0.3) * 1.1) * 0.65 + noise2(vec2(own.z - own.x, own.y) * 4.7) * 0.35;
	color *= mix(vec3(0.80, 0.84, 0.92), vec3(1.16, 1.12, 1.05), blotch);
	color *= 1.0 + 0.14 * smoothstep(0.3, 0.9, sky_side);
	color *= mix(vec3(0.50, 0.55, 0.70), vec3(1.0), smoothstep(0.1, 1.0, own.y));
	// The side away from the low sun has the sky alone; keep its colour readable.
	ALBEDO = calm(color) * mix(1.4, 1.0, smoothstep(-0.2, 0.5, dot(NORMAL, (VIEW_MATRIX * vec4(to_sun, 0.0)).xyz)));
	ROUGHNESS = 1.0;
}

shader_type spatial;
// Timber of the stations and the track, coloured per vertex. A piece of track is
// straight by itself and bent here: INSTANCE_CUSTOM.x is its turn per metre.
render_mode cull_disabled, diffuse_lambert, specular_disabled;
#include "res://game/world/ground_color.gdshaderinc"
uniform vec3 horizon : source_color = vec3(0.8, 0.9, 0.95);
varying vec3 place;
varying float sky_side;

void vertex() {
	float turn = INSTANCE_CUSTOM.x;
	if (turn != 0.0) {
		float ahead = -VERTEX.z;
		float a = turn * ahead;
		VERTEX = vec3(turn * ahead * ahead * 0.5 + VERTEX.x * cos(a), VERTEX.y, VERTEX.z + VERTEX.x * sin(a));
		NORMAL = vec3(NORMAL.x * cos(a) - NORMAL.z * sin(a), NORMAL.y, NORMAL.z * cos(a) + NORMAL.x * sin(a));
	}
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	sky_side = NORMAL.y;
}

void fragment() {
	vec3 color = pow(COLOR.rgb, vec3(2.2));
	color = mix(vec3(dot(color, vec3(0.30, 0.59, 0.11))) * vec3(1.12, 1.0, 0.88), color, 0.55); // Weathered.
	color *= mix(0.78, 1.20, noise2(vec2(place.x + place.z * 0.7, place.y * 1.6 + place.z) * 2.3));
	color *= 1.0 + 0.18 * smoothstep(0.3, 0.9, sky_side);
	// Wet and dark deep in the water; warm weathered wood right at and above the waterline.
	color *= mix(vec3(0.46, 0.50, 0.54), vec3(1.0), smoothstep(-0.82, -0.44, place.y));
	float haze = sea_haze(length(VERTEX));
	ALBEDO = color * (1.0 - haze);
	EMISSION = horizon * haze;
	ROUGHNESS = 1.0;
}

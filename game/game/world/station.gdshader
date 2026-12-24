shader_type spatial;
// Timber and rails of the station, coloured per vertex. The far end of the line
// dissolves into the haze above the sea, like the water around it.
render_mode cull_disabled, diffuse_lambert, specular_disabled;
#include "res://game/world/ground_color.gdshaderinc"
uniform vec3 horizon : source_color = vec3(0.8, 0.9, 0.95);
varying vec3 place;
varying float sky_side;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	sky_side = NORMAL.y;
}

void fragment() {
	float gone = 1.0 - COLOR.a;
	if (gone > 0.55 && hash21(floor(FRAGCOORD.xy)) < (gone - 0.55) * 2.3) {
		discard;
	}
	vec3 color = pow(COLOR.rgb, vec3(2.2));
	color = mix(vec3(dot(color, vec3(0.30, 0.59, 0.11))) * vec3(1.12, 1.0, 0.88), color, 0.55); // Weathered.
	color *= mix(0.78, 1.20, noise2(vec2(place.x + place.z * 0.7, place.y * 1.6 + place.z) * 2.3));
	color *= 1.0 + 0.18 * smoothstep(0.3, 0.9, sky_side);
	// Wet and dark near the water, sandy shade near the ground.
	color *= mix(vec3(0.34, 0.38, 0.46), vec3(1.0), smoothstep(-0.45, 0.20, place.y));
	float haze = max(smoothstep(55.0, 168.0, length(VERTEX)), smoothstep(0.0, 0.9, gone));
	ALBEDO = color * (1.0 - haze);
	EMISSION = horizon * haze;
	ROUGHNESS = 1.0;
}

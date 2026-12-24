shader_type spatial;
// painted.gdshader for the moment in which the station's little house stands
// between her and the camera: the house dissolves, its platform and shadow stay.
render_mode cull_disabled, diffuse_lambert, specular_disabled;
#include "res://game/world/ground_color.gdshaderinc"
uniform sampler2D picture : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform vec3 tint = vec3(1.0);
uniform float saturation = 1.0;
uniform float uneven = 0.35; // How strongly the tone varies over the surface.
uniform float foot = 0.65; // Shade at the ground.
uniform float foot_height = 0.7; // Metres over which it fades.
uniform float top_light = 0.0; // Lighter where the surface faces the sky.
uniform float gone : hint_range(0.0, 1.0) = 0.0;
varying vec3 place;
varying vec3 own; // The same in the model, wherever the station stands.
varying float sky_side;

void vertex() {
	own = VERTEX;
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	sky_side = normalize(mat3(MODEL_MATRIX) * NORMAL).y;
}

void fragment() {
	bool walls = own.x > 37.72 && own.x < 43.0 && own.z < -34.05 && own.z > (own.y > 2.75 ? -37.35 : -36.98) && own.y > 0.66;
	if (walls && !IN_SHADOW_PASS && hash21(floor(FRAGCOORD.xy)) < gone) {
		discard;
	}
	vec3 color = texture(picture, UV).rgb * tint;
	color = mix(vec3(dot(color, vec3(0.30, 0.59, 0.11))), color, saturation);
	float blotch = noise2(vec2(place.x + place.z * 0.8, place.y * 0.7 + place.z * 0.3) * 0.8) * 0.6 + noise2(vec2(place.x - place.z, place.y) * 2.9) * 0.4;
	color *= mix(vec3(1.0), mix(vec3(0.62, 0.68, 0.82), vec3(1.28, 1.20, 1.08), blotch), uneven);
	color *= 1.0 + top_light * smoothstep(0.2, 0.9, sky_side);
	color *= mix(vec3(1.0), vec3(0.30, 0.36, 0.52), foot * exp(-max(place.y, 0.0) / foot_height * 1.6));
	ALBEDO = color;
	ROUGHNESS = 1.0;
}

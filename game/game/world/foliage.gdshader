shader_type spatial;
// Leaves and flowers: two-sided, soft light, a little wind. Canopies are painted
// in two tones: cool and dark below, warm and light on top.
render_mode cull_disabled, specular_disabled;
#include "res://game/world/ground_color.gdshaderinc"
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform vec3 tint = vec3(1.0);
uniform float cut = 0.4;
uniform float sway = 0.05;
uniform float up_light = 0.5; // 1 lights the plant like the ground below it.
uniform float near_fade = 0.0; // Leaves this close to the camera dissolve.
uniform float canopy = 0.0; // 1 replaces the picture's colour by the two tones.
uniform float autumn = 0.0; // Dry season: leaves turn warm.
uniform vec2 canopy_span = vec2(0.0, 1.0); // Lowest and highest leaf of the model.
uniform vec3 canopy_low = vec3(0.03, 0.09, 0.06);
uniform vec3 canopy_high = vec3(0.20, 0.30, 0.08);
varying vec3 tone;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (canopy > 0.5) {
		float climb = smoothstep(canopy_span.x, canopy_span.y, VERTEX.y);
		float clump = sin(place.x * 1.7 + place.y * 1.1) * sin(place.z * 1.6 - place.y * 0.8);
		tone = mix(canopy_low, canopy_high, smoothstep(0.18, 0.88, climb * 0.62 + NORMAL.y * 0.19 + 0.19 + clump * 0.13));
		// No two trees quite the same green.
		tone *= mix(vec3(0.80, 0.92, 1.06), vec3(1.18, 1.05, 0.88), hash21(floor(root.xz * 7.0)));
	}
	// Plants are only turned and scaled evenly, so this undoes both cheaply.
	mat3 turn = mat3(MODEL_MATRIX);
	float grown = dot(turn[1], turn[1]);
	float bend = max(place.y - root.y, 0.0);
	vec2 gust = vec2(sin(TIME * 1.7 + place.x * 0.6 + place.z * 0.3), cos(TIME * 1.3 + place.z * 0.7)) * sway * bend;
	VERTEX += vec3(gust.x, 0.0, gust.y) * turn / grown;
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), up_light));
}

void fragment() {
	vec4 leaf = texture(leaf_tex, UV);
	float near = length(VERTEX);
	if (near < near_fade && hash21(floor(FRAGCOORD.xy)) > (near / near_fade - 0.35) * 1.55) {
		discard;
	}
	if (leaf.a < cut) {
		discard; // Before the work below.
	}
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = cut;
	// Each leaf cluster is a little uneven too, or a bush turns into a flat blob.
	vec3 leaf_color = calm(canopy > 0.5 ? tone * mix(0.66, 1.34, noise2(UV * 14.0)) : leaf.rgb * tint);
	ALBEDO = mix(leaf_color, leaf_color * vec3(1.55, 0.95, 0.42) + vec3(0.05, 0.015, 0.0), autumn * 0.80);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	float wrap = clamp(abs(facing) * 0.7 + 0.3, 0.0, 1.0);
	// The canopy's own shade falls in one soft step.
	float step_ = mix(0.34, 1.0, smoothstep(0.02, 0.34, facing));
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * mix(wrap, step_, canopy) * ATTENUATION;
}

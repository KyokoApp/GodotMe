shader_type spatial;
// Leaves, flowers and grass: two-sided, soft light, a little wind.
render_mode cull_disabled, specular_disabled;
#include "res://game/world/ground_color.gdshaderinc"
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap, hint_default_white;
uniform vec3 tint = vec3(1.0);
uniform float cut = 0.4;
uniform float sway = 0.05;
uniform float up_light = 0.5; // 1 lights the plant like the ground below it.
uniform float on_ground = 0.0; // 1 takes its colour from the ground (grass).
uniform float far_fade = 0.0; // Metres at which grass has shrunk away; 0 is never.
uniform float near_fade = 0.0; // Leaves this close to the camera dissolve.
varying vec3 base_color;
varying float rise;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float size = 1.0;
	if (far_fade > 0.0) {
		size = 1.0 - smoothstep(far_fade * 0.68, far_fade, distance(root, CAMERA_POSITION_WORLD));
	}
	float bend = max(place.y - root.y, 0.0);
	vec2 gust = vec2(sin(TIME * 1.7 + place.x * 0.6 + place.z * 0.3), cos(TIME * 1.3 + place.z * 0.7)) * sway * bend;
	VERTEX = VERTEX * size + (inverse(MODEL_MATRIX) * vec4(gust.x, 0.0, gust.y, 0.0)).xyz * size;
	vec3 up = normalize((inverse(MODEL_MATRIX) * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	NORMAL = normalize(mix(NORMAL, up, up_light));
	rise = clamp(bend * 4.0, 0.0, 1.0);
	base_color = vec3(1.0);
	if (on_ground > 0.0) {
		float variation = noise2(root.xz * 0.06) * 0.5 + noise2(root.xz * 0.35) * 0.3 + 0.10;
		float shade = textureLod(ground_mask, root.xz / world_size + 0.5, 0.0).b;
		base_color = grass_color(variation) * mix(0.42, 1.0, shade);
	}
}

void fragment() {
	vec4 leaf = texture(leaf_tex, UV);
	float near = length(VERTEX);
	if (near < near_fade && hash21(floor(FRAGCOORD.xy)) > (near / near_fade - 0.35) * 1.55) {
		discard;
	}
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = cut;
	vec3 blade = base_color * mix(vec3(0.95), vec3(1.55, 1.45, 1.25), rise);
	ALBEDO = mix(leaf.rgb * tint, blade, on_ground);
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}

void light() {
	float wrap = clamp(abs(dot(NORMAL, LIGHT)) * 0.7 + 0.3, 0.0, 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * wrap * ATTENUATION;
}

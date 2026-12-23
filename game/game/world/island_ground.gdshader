shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
#include "res://game/world/ground_color.gdshaderinc"
// Fight arena: centre x, centre z, radius.
uniform vec3 arena = vec3(0.0, 0.0, 1.0);
varying vec3 world_pos;

void vertex() { world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = world_pos.xz;
	float broad = noise2(p * 0.06);
	float medium = noise2(p * 0.35);
	float fine = noise2(p * 2.6);
	// A little wobble keeps the painted borders from looking ruled.
	vec2 wobble = (vec2(medium, noise2(p * 0.35 + 19.0)) - 0.5) * 0.9 + (fine - 0.5) * 0.25;
	vec4 zones = texture(ground_mask, (p + wobble) / world_size + 0.5);
	float shade = texture(ground_mask, p / world_size + 0.5).b;
	float variation = broad * 0.5 + medium * 0.3 + fine * 0.2;
	vec3 color = grass_color(variation);
	color = mix(color, mix(vec3(0.60, 0.44, 0.24), vec3(0.76, 0.60, 0.36), variation), zones.r);
	color = mix(color, mix(vec3(0.36, 0.17, 0.09), vec3(0.50, 0.25, 0.13), variation), 1.0 - zones.a);
	color = mix(color, mix(vec3(0.27, 0.16, 0.08), vec3(0.42, 0.27, 0.14), variation), zones.g);
	vec2 from_arena = p - arena.xy;
	float reach = length(from_arena);
	color = mix(color, mix(vec3(0.45, 0.31, 0.18), vec3(0.58, 0.42, 0.25), variation), 1.0 - smoothstep(arena.z - 0.3, arena.z, reach + (medium - 0.5) * 0.3));
	float dash = step(fract(atan(from_arena.y, from_arena.x) / TAU * 26.0), 0.62);
	color = mix(color, vec3(0.56, 0.055, 0.04), dash * (1.0 - smoothstep(0.17, 0.24, abs(reach - arena.z + 0.35))));
	// Wet sand near the waterline, darker below it.
	float wet = 1.0 - smoothstep(-0.52, -0.30, world_pos.y);
	ALBEDO = color * mix(0.42, 1.0, shade) * (1.0 - wet * 0.32);
	ROUGHNESS = 1.0;
}

shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
// The same outlines as Diorama.shore_distance() and lake_distance().
uniform vec2 beach_half = vec2(79.6, 40.8);
uniform float beach_corner = 21.0;
uniform vec4 lake = vec4(3.4, -21.6, 16.4, 9.2);
varying vec2 world_pos;

void vertex() { world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }

void fragment() {
	vec2 q = abs(world_pos) - beach_half + beach_corner;
	float sea = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - beach_corner;
	vec2 l = (world_pos - lake.xy) / lake.zw;
	float k = length(l);
	float pond = -(k - 1.0) * k / max(length(l / lake.zw), 0.0001);
	float off_shore = max(sea, pond); // Metres from the nearest waterline.
	float swell = sin(dot(world_pos, vec2(0.17, 0.065)) - TIME * 0.58) * 0.48 + sin(dot(world_pos, vec2(-0.08, 0.21)) - TIME * 0.42) * 0.32 + sin(dot(world_pos, vec2(0.31, -0.16)) - TIME * 0.72) * 0.20;
	float small = sin(dot(world_pos, vec2(1.3, 0.7)) + TIME * 0.9 + swell * 2.0) * sin(dot(world_pos, vec2(-0.6, 1.5)) - TIME * 0.7);
	vec3 color = mix(vec3(0.16, 0.50, 0.52), vec3(0.035, 0.22, 0.42), smoothstep(0.0, 16.0, off_shore));
	color *= 0.94 + 0.08 * swell;
	color += vec3(0.25, 0.35, 0.36) * smoothstep(0.72, 0.95, small) * 0.16 * (1.0 + swell);
	float edge = 0.55 + 0.30 * sin(TIME * 0.8 + swell * 3.0 + world_pos.x * 0.2);
	float foam = 1.0 - smoothstep(edge, edge + 0.35, abs(off_shore - 0.2));
	foam = max(foam, 0.5 * (1.0 - smoothstep(0.08, 0.25, abs(off_shore - 2.0 - swell * 0.7))));
	ALBEDO = mix(color, vec3(0.85, 0.92, 0.92), foam * 0.7);
	ROUGHNESS = 1.0;
}

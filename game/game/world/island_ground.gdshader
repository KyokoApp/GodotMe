shader_type spatial;
render_mode cull_back, diffuse_burley;

float hash21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), u.x), mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), u.x), u.y);
}
varying vec2 world_pos;
void vertex() { world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz; }
void fragment() {
	// Several gentle scales prevent the flat building area from looking like a
	// single green plane, without placing grass objects or changing collision.
	float broad = noise2(world_pos * 0.045);
	float medium = noise2(world_pos * 0.24);
	float fine = noise2(world_pos * 1.8);
	float variation = broad * 0.55 + medium * 0.30 + fine * 0.15;
	vec3 grass = mix(vec3(0.20, 0.31, 0.17), vec3(0.36, 0.46, 0.24), variation);
	vec3 sand = mix(vec3(0.48, 0.40, 0.29), vec3(0.79, 0.70, 0.53), variation);
	float shoreline = smoothstep(0.86, 0.93, UV.x + (broad - 0.5) * 0.025);
	float wet = smoothstep(0.975, 1.0, UV.x);
	ALBEDO = mix(grass, sand, shoreline) * (1.0 - wet * 0.16);
	ROUGHNESS = mix(0.95, 0.58, wet);
}

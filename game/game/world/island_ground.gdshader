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
	vec2 world = world_pos;
	float variation = noise2(world * 0.045) * 0.6 + noise2(world * 0.19) * 0.3 + noise2(world * 0.7) * 0.1;
	vec3 grass = mix(vec3(0.16, 0.27, 0.18), vec3(0.29, 0.39, 0.23), variation);
	vec3 sand = mix(vec3(0.45, 0.39, 0.27), vec3(0.72, 0.65, 0.46), variation);
	float shoreline = smoothstep(0.87, 0.93, UV.x + (variation - 0.5) * 0.025);
	ALBEDO = mix(grass, sand, shoreline);
	ROUGHNESS = 1.0;
}

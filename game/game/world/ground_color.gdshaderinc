// Shared by the ground and by the grass standing on it, so both match.
uniform sampler2D ground_mask : filter_linear, repeat_disable;
uniform vec2 world_size = vec2(172.8, 105.6);

float hash21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), u.x), mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), u.x), u.y);
}
vec3 grass_color(float variation) {
	return mix(vec3(0.105, 0.235, 0.045), vec3(0.225, 0.375, 0.075), variation);
}

// Shared by the ground and by the grass standing on it, so both match.
uniform sampler2D ground_mask : filter_linear, repeat_disable;
uniform vec2 world_size = vec2(172.8, 105.6);

float hash21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
// One small tileable picture replaces the arithmetic: 16 cells per repeat.
uniform sampler2D noise_tex : filter_linear, repeat_enable;
float noise2(vec2 p) { return textureLod(noise_tex, p / 16.0, 0.0).r; }
vec3 grass_color(float variation) {
	return mix(vec3(0.105, 0.235, 0.045), vec3(0.225, 0.375, 0.075), variation);
}

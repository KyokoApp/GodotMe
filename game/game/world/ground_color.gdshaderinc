// Shared by the ground and by the plants standing on it, so all match.
// The mask's mipmaps give its borders a soft edge without a second picture.
uniform sampler2D ground_mask : filter_linear_mipmap, repeat_disable;
uniform vec2 world_size = vec2(172.8, 105.6);
uniform vec3 house = vec3(0.0, 0.0, 0.0); // Centre x, centre z, half its width.

float hash21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
// One small tileable picture replaces the arithmetic: 16 cells per repeat.
uniform sampler2D noise_tex : filter_linear, repeat_enable;
float noise2(vec2 p) { return textureLod(noise_tex, p / 16.0, 0.0).r; }

// Three greens: cool hollows, plain meadow, sun-dried rises.
vec3 grass_color(float broad, float medium) {
	vec3 c = mix(vec3(0.070, 0.176, 0.106), vec3(0.136, 0.248, 0.100), smoothstep(0.22, 0.52, broad));
	c = mix(c, vec3(0.268, 0.308, 0.118), smoothstep(0.52, 0.84, broad) * 0.8);
	return c * mix(0.78, 1.24, medium);
}

// Painted shade, which stands in for SSAO: the baked one of trees, bushes and
// rocks, and a contact shade around the house. It is blue, never grey.
vec3 painted_shade(vec2 p, float baked) {
	float k = clamp((1.0 - baked) * 1.35, 0.0, 0.76);
	vec2 q = max(abs(p - house.xy) - house.z, vec2(0.0));
	k = max(k, 0.82 * exp(-length(q) * 1.15));
	return mix(vec3(1.0), vec3(0.27, 0.36, 0.52), k);
}

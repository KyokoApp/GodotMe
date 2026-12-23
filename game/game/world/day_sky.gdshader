shader_type sky;

// A clear day with slow painted clouds.
float hash21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), u.x), mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), u.x), u.y);
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float height = clamp(dir.y, 0.0, 1.0);
	vec3 color = mix(vec3(0.46, 0.68, 0.82), vec3(0.09, 0.30, 0.62), smoothstep(0.0, 0.55, height));
	if (!AT_CUBEMAP_PASS && height > 0.02) {
		vec2 p = dir.xz / (height + 0.12) * 1.5 + vec2(3.0, 7.0);
		float cloud = noise2(p) * 0.55 + noise2(p * 2.3 + 4.0) * 0.30 + noise2(p * 5.1 + 9.0) * 0.15;
		float body = smoothstep(0.52, 0.66, cloud) * smoothstep(0.02, 0.16, height);
		vec3 lit = mix(vec3(0.62, 0.74, 0.86), vec3(0.90, 0.94, 0.97), smoothstep(0.56, 0.78, cloud));
		color = mix(color, lit, body * 0.85);
	}
	COLOR = color;
}

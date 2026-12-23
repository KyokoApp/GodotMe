shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// UV.x: 0 fresh, 1 old. UV.y: 0 at the outer edge, 1 toward the hilt.
// UV2.x: layer (0 wide sheet, 1 camera-facing edge, 2 soft halo). UV2.y: length.

float hash21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x), mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), f.x), f.y);
}

void fragment() {
	float age = UV.x;
	float across = UV.y;
	float power = COLOR.a;
	if (UV2.x > 1.5) {
		float halo = sin(across * PI);
		ALBEDO = vec3(0.05, 0.42, 1.0);
		ALPHA = halo * halo * 0.50 * pow(1.0 - age, 1.4) * power;
	} else if (UV2.x > 0.5) {
		float line = pow(1.0 - abs(across * 2.0 - 1.0), 1.2);
		ALBEDO = mix(vec3(0.25, 0.85, 1.0), vec3(1.0), line);
		ALPHA = clamp(line * 1.3 * pow(1.0 - age, 1.1) * power, 0.0, 1.0);
	} else {
		// Long streaks at a constant radius, torn open from the tail as it ages.
		float streak = noise2(vec2(across * 17.0, UV2.y * 0.9));
		float fine = noise2(vec2(across * 46.0 + 7.0, UV2.y * 1.7));
		float edge = exp(-across * 7.5);
		float body = pow(1.0 - across, 1.15) * mix(0.32, 1.0, smoothstep(0.30, 0.72, streak * 0.65 + fine * 0.35));
		float torn = smoothstep(age * 1.15 - 0.22, age * 1.15 + 0.08, streak * 0.55 + (1.0 - across) * 0.62);
		vec3 ice = mix(vec3(0.04, 0.48, 1.0), vec3(0.35, 0.95, 1.0), smoothstep(0.1, 0.65, body));
		ALBEDO = mix(ice, vec3(1.0), clamp(edge * 1.1 + smoothstep(0.80, 1.0, body) * 0.5, 0.0, 1.0));
		ALPHA = clamp((edge + body * 0.85) * torn * pow(1.0 - age, 0.7) * power, 0.0, 1.0);
	}
}

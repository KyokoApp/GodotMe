shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Crescent of the slash: a white rim on the outside, deep translucent blue inside.
// ALPHA only says how much of the background is covered; ALBEDO is added light.
// UV.x: 0 fresh, 1 old. UV.y: 0 at the outer edge, 1 toward the hilt.
// UV2.x: layer (0 wide sheet, 1 camera-facing edge, 2 soft halo). UV2.y: length.
uniform float steel = 0.0;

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
	vec3 deep = mix(vec3(0.03, 0.24, 0.88), vec3(0.30, 0.42, 0.66), steel);
	vec3 bright = mix(vec3(0.22, 0.80, 1.0), vec3(0.74, 0.86, 1.0), steel);
	if (UV2.x > 1.5) {
		float halo = sin(across * PI);
		ALBEDO = mix(vec3(0.05, 0.42, 1.0), vec3(0.32, 0.42, 0.60), steel) * halo * halo * 0.34 * pow(1.0 - age, 1.4) * power;
		ALPHA = 0.0;
	} else if (UV2.x > 0.5) {
		float line = pow(1.0 - abs(across * 2.0 - 1.0), 1.2);
		float light = clamp(line * 1.4 * pow(1.0 - age, 0.8) * power, 0.0, 1.0);
		ALBEDO = mix(bright, vec3(1.0), line) * light;
		ALPHA = light * 0.8;
	} else {
		// Long streaks at a constant radius, torn open from the tail as it ages.
		float streak = noise2(vec2(across * 15.0, UV2.y * 0.8));
		float fine = noise2(vec2(across * 44.0 + 7.0, UV2.y * 1.6));
		float grain = streak * 0.6 + fine * 0.4;
		float torn = smoothstep(age * 1.1 - 0.25, age * 1.1 + 0.10, streak * 0.45 + (1.0 - across) * 0.70);
		float fade = torn * pow(1.0 - age, 0.55) * power;
		float rim = exp(-across * 16.0);
		float glow = exp(-across * 5.0);
		// The sheet stays clear near the hilt, like glass lit from its edge.
		float body = pow(1.0 - across, 0.85) * smoothstep(1.0, 0.82, across) * mix(0.55, 1.0, smoothstep(0.25, 0.75, grain));
		float cover = clamp(body * 0.62 + glow * 0.25, 0.0, 0.85);
		vec3 sheet = mix(deep, bright, clamp(glow * 0.9 + smoothstep(0.62, 0.90, grain) * 0.30, 0.0, 1.0));
		ALBEDO = (sheet * cover * 1.05 + bright * glow * 0.40 + vec3(1.0) * rim * 0.85) * fade;
		ALPHA = clamp(cover + rim * 0.3, 0.0, 1.0) * fade;
	}
}

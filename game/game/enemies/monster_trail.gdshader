shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Swing of a monster's weapon, on the ribbon of SwordTrail.gd: a lime rim with
// smoke-dark, jagged streaks behind it instead of Zhao's clear ice.
// UV.x: 0 fresh, 1 old. UV.y: 0 at the tip, 1 toward the hand.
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
	vec3 lime = vec3(0.52, 1.0, 0.10);
	if (UV2.x > 1.5) {
		float halo = sin(across * PI);
		ALBEDO = vec3(0.22, 0.62, 0.03) * halo * halo * 0.38 * pow(1.0 - age, 1.4) * power;
		ALPHA = 0.0;
	} else if (UV2.x > 0.5) {
		float line = pow(1.0 - abs(across * 2.0 - 1.0), 1.2);
		float light = clamp(line * 1.4 * pow(1.0 - age, 0.8) * power, 0.0, 1.0);
		ALBEDO = mix(lime, vec3(0.95, 1.0, 0.75), line) * light;
		ALPHA = light * 0.8;
	} else {
		float streak = noise2(vec2(across * 11.0, UV2.y * 1.3));
		float fine = noise2(vec2(across * 34.0 + 7.0, UV2.y * 3.0));
		float torn = smoothstep(age * 1.15 - 0.20, age * 1.15 + 0.05, streak * 0.55 + (1.0 - across) * 0.55);
		float fade = torn * pow(1.0 - age, 0.6) * power;
		float glow = exp(-across * 4.5);
		float vein = smoothstep(0.60, 0.80, streak * 0.55 + fine * 0.45);
		float cover = clamp((1.0 - across) * 0.60 + glow * 0.25, 0.0, 0.80) * smoothstep(1.0, 0.80, across);
		vec3 sheet = mix(vec3(0.05, 0.10, 0.04), lime, clamp(glow * 0.85 + vein * 0.55, 0.0, 1.0));
		ALBEDO = (sheet * cover + lime * glow * 0.45 + vec3(0.95, 1.0, 0.75) * exp(-across * 18.0) * 0.8) * fade;
		ALPHA = cover * fade;
	}
}

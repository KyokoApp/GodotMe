shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// The ground freezes over: plates of ice race outward from the planted sword, blue
// light runs through their cracks, then they fade.
uniform float progress = 1.0;
uniform float metres = 3.0; // Radius, so the plates keep their size.
uniform float seed = 0.0;

vec2 hash22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3))) + seed;
	return fract(sin(p) * 43758.5453);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) discard;
	vec2 at = p * metres * 1.7;
	vec2 cell = floor(at);
	float near = 9.0;
	float second = 9.0;
	float dice = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 other = cell + vec2(float(x), float(y));
			vec2 random = hash22(other);
			float d = length(other + random - at);
			if (d < near) { second = near; near = d; dice = random.x; }
			else if (d < second) { second = d; }
		}
	}
	float grow = 1.0 - pow(1.0 - clamp(progress / 0.22, 0.0, 1.0), 3.0);
	float front = grow * mix(0.72, 1.0, dice);
	float body = smoothstep(front, front - 0.10, r);
	float crack = smoothstep(0.09, 0.0, second - near);
	float rim = smoothstep(0.14, 0.0, abs(r - front)) * (1.0 - smoothstep(0.15, 0.40, progress));
	float light = 1.0 - smoothstep(0.10, 0.75, progress);
	float fade = 1.0 - smoothstep(0.55, 1.0, progress);
	vec3 plate = mix(vec3(0.16, 0.48, 0.86), vec3(0.72, 0.93, 1.0), dice * 0.7 + 0.15);
	float cover = body * (0.38 + 0.25 * dice) * fade;
	vec3 glow = vec3(0.12, 0.62, 1.0) * (crack * 1.1 + exp(-r * 3.5) * 0.8) * body * light + vec3(0.75, 0.97, 1.0) * (rim * 0.8 * body + crack * 0.35 * body * fade);
	ALBEDO = plate * cover + glow;
	ALPHA = clamp(cover + crack * body * 0.2 * fade, 0.0, 1.0);
}

shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Water on the ground. mode 0: a splash runs out in rings and leaves a thin puddle.
// mode 1: the circle that shows where the big ball comes down. mode 2: the pool the
// monster rises from, bubbling.
uniform float progress = 1.0;
uniform float seed = 0.0;
uniform float mode = 0.0;

float hash21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7)) + seed) * 43758.5453); }

float shore(float turn, float amount) {
	return amount * (sin(turn * 3.0 + seed) + 0.6 * sin(turn * 5.0 - seed * 2.0) + 0.4 * sin(turn * 9.0 + seed * 3.0));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) discard;
	float turn = atan(p.y, p.x);
	vec3 blue = vec3(0.04, 0.38, 1.00);
	vec3 pale = vec3(0.70, 1.15, 1.35);
	vec3 light = vec3(0.0);
	float cover = 0.0;
	if (mode < 0.5) {
		float grow = 1.0 - pow(1.0 - clamp(progress * 1.7, 0.0, 1.0), 3.0);
		float edge = 0.76 * grow + shore(turn, 0.065) * grow;
		float pool = 1.0 - smoothstep(edge - 0.02, edge, r);
		float fade = 1.0 - smoothstep(0.45, 1.0, progress);
		float rings = 0.0;
		for (int i = 0; i < 3; i++) {
			float at = grow * (0.97 - 0.24 * float(i));
			rings += exp(-abs(r - at) / 0.016) * (1.0 - 0.25 * float(i));
		}
		float foam = smoothstep(0.05, 0.0, abs(r - edge + 0.015)) * grow;
		cover = pool * 0.34 * fade;
		light = vec3(0.16, 0.62, 1.05) * cover + pale * (rings * 0.65 * (1.0 - progress) + foam * 0.38 * fade);
		cover = clamp(cover + (rings * 0.4 * (1.0 - progress) + foam * 0.25 * fade), 0.0, 1.0);
	} else if (mode < 1.5) {
		float edge = exp(-abs(r - 0.94) / 0.016);
		float fill = 1.0 - smoothstep(progress * 0.94 - 0.03, progress * 0.94, r);
		float inner = exp(-abs(r - progress * 0.94) / 0.02);
		float waves = 0.5 + 0.5 * sin(r * 34.0 - TIME * 14.0);
		float body = step(r, 0.94) * (0.16 + 0.20 * fill + 0.10 * waves);
		light = blue * body + pale * (edge + inner * 0.7);
		cover = clamp(body + edge * 0.6 + inner * 0.35, 0.0, 1.0);
	} else {
		float open = smoothstep(0.0, 0.22, progress) * (1.0 - smoothstep(0.70, 1.0, progress));
		float edge = 0.78 * open + shore(turn + progress * 2.0, 0.03) * open;
		float pool = 1.0 - smoothstep(edge - 0.03, edge, r);
		float swirl = 0.5 + 0.5 * sin(turn * 3.0 + log(r + 0.08) * 7.0 + TIME * 9.0);
		vec2 grid = p * 7.0;
		vec2 cell = floor(grid);
		float pop = fract(TIME * 1.6 + hash21(cell));
		vec2 mid = vec2(hash21(cell + 3.1), hash21(cell + 7.7)) * 0.5 + 0.25;
		float bubble = smoothstep(0.07, 0.02, abs(length(fract(grid) - mid) - 0.26 * pop)) * (1.0 - pop);
		float foam = smoothstep(0.06, 0.0, abs(r - edge + 0.02)) * open;
		cover = pool * 0.55 * open;
		light = mix(vec3(0.10, 0.55, 1.05), vec3(0.26, 0.10, 1.00), swirl * smoothstep(0.6, 0.1, r)) * cover + pale * (bubble * pool * 0.8 + foam * 0.7);
		cover = clamp(cover + bubble * pool * 0.5 + foam * 0.4, 0.0, 1.0);
	}
	ALBEDO = light;
	ALPHA = cover;
}

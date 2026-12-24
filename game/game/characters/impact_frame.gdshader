shader_type canvas_item;
render_mode unshaded;
// The held breath before ULT lands: the picture turns into ink on paper, flips to
// white on black and back, with speed lines running in on the blade. Written for
// this game; it reads the screen once and only while it is shown.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float progress = 1.0; // 0..1 over the frozen moment, 1 or more: nothing.
uniform vec2 focus = vec2(0.5);
uniform float aspect = 1.7778;

float hash(float n) { return fract(sin(n * 78.233) * 43758.5453); }
float grey(vec2 uv) { return dot(textureLod(screen, uv, 0.0).rgb, vec3(0.30, 0.59, 0.11)); }

float rays(float turn, float r, float count, float seed, float inner) {
	float cell = floor(turn * count);
	float across = abs(fract(turn * count) - mix(0.35, 0.65, hash(cell + seed + 5.0)));
	float from = inner * mix(0.75, 1.7, hash(cell + seed));
	float wide = smoothstep(from, from + 0.9, r) * 0.42;
	return step(across, wide) * step(0.42, hash(cell + seed + 11.0));
}

void fragment() {
	if (progress >= 1.0) {
		COLOR = vec4(0.0);
	} else {
		vec2 px = SCREEN_PIXEL_SIZE * 1.6;
		float mid = grey(SCREEN_UV);
		float right = grey(SCREEN_UV + vec2(px.x, 0.0));
		float down = grey(SCREEN_UV + vec2(0.0, px.y));
		float left = grey(SCREEN_UV - vec2(px.x, 0.0));
		float up = grey(SCREEN_UV - vec2(0.0, px.y));
		// Ink is what is darker than its surroundings, so a figure keeps its shape on
		// dark grass as well as against the sky.
		float around = 0.0;
		for (int i = 0; i < 8; i++) {
			float a = float(i) * 0.7853982;
			float reach = (i % 2 == 0) ? 0.025 : 0.05;
			around += grey(clamp(SCREEN_UV + vec2(cos(a) / aspect, sin(a)) * reach, vec2(0.002), vec2(0.998)));
		}
		around *= 0.125;
		float edge = smoothstep(0.12, 0.24, abs(right - left) + abs(down - up));
		vec2 p = (UV - focus) * vec2(aspect, 1.0);
		float r = length(p);
		float paper = smoothstep(-0.02, 0.02, mid - around * 0.84);
		float tone = max(paper - edge, 0.0);
		// A new set of lines every twelfth of the moment: drawn, not animated.
		float drawn = floor(progress * 12.0);
		float turn = atan(p.y, p.x) / TAU + 0.5;
		float inner = mix(0.42, 0.24, progress);
		float lines = max(rays(turn, r, 90.0, drawn * 3.0, inner), rays(turn, r, 37.0, drawn * 7.0, inner * 1.25));
		tone = mix(tone, 0.0, lines);
		bool flip = progress > 0.34 && progress < 0.70;
		tone = flip ? 1.0 - tone : tone;
		// Opens with one white frame and closes with one.
		tone = max(tone, max(step(progress, 0.06), smoothstep(0.90, 1.0, progress)));
		COLOR = vec4(vec3(tone), 1.0);
	}
}

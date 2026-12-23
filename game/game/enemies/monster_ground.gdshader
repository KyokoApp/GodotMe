shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// One plate on the ground. gate 0: a blow, with a shock ring, glowing cracks and
// scorched earth. gate 1: the circle a monster rises from or sinks into.
uniform float progress = 1.0;
uniform float seed = 0.0;
uniform float gate = 0.0;

float hash11(float p) { return fract(sin(p * 91.345 + seed * 3.7) * 47453.5453); }
float noise1(float p) {
	float f = fract(p);
	return mix(hash11(floor(p)), hash11(floor(p) + 1.0), f * f * (3.0 - 2.0 * f));
}

// Jagged rays from the middle; every slice of the circle bends its own way.
float cracks(float turn, float r, float slices, float salt, float reach) {
	float lane = turn * slices;
	float cell = mod(floor(lane), slices) + salt;
	float bend = (noise1(cell * 13.0 + r * 9.0) - 0.5) * 0.75 + (noise1(cell * 7.0 + r * 31.0) - 0.5) * 0.25;
	float gap = abs(fract(lane) - 0.5 + bend * smoothstep(0.03, 0.25, r)) * TAU * r / slices;
	float far = reach * mix(0.45, 1.0, hash11(cell + 3.0));
	float width = 0.030 * (1.0 - r / far);
	return smoothstep(width, width * 0.35, gap) * step(r, far);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) discard;
	float turn = atan(p.y, p.x) / TAU + 0.5;
	vec3 lime = vec3(0.50, 1.0, 0.08);
	vec3 pale = vec3(0.92, 1.0, 0.62);
	if (gate < 0.5) {
		// The ring is gone after a third of the time, the cracks cool down after it.
		float quick = clamp(progress * 3.2, 0.0, 1.0);
		float grow = 1.0 - pow(1.0 - quick, 3.0);
		float ring = exp(-abs(r - mix(0.10, 0.93, grow)) / mix(0.07, 0.014, grow)) * pow(1.0 - quick, 1.1);
		float fade = 1.0 - smoothstep(0.55, 1.0, progress);
		float heat = 1.0 - smoothstep(0.05, 0.70, progress);
		float line = max(cracks(turn, r, 9.0, 0.0, 0.88 * grow), cracks(turn + 0.031, r, 14.0, 30.0, 0.52 * grow));
		float scorch = smoothstep(0.62, 0.05, r + (noise1(abs(turn * 2.0 - 1.0) * 11.0) - 0.5) * 0.22) * 0.55 * grow;
		float core = exp(-r * 7.0) * heat;
		ALBEDO = (mix(vec3(0.02, 0.03, 0.02), mix(lime, pale, heat * heat), heat) * line + lime * core * 0.55) * fade + mix(lime, pale, ring) * ring;
		ALPHA = clamp(max(line, scorch) * fade + ring * 0.35, 0.0, 1.0);
	} else {
		float open = smoothstep(0.0, 0.18, progress) * (1.0 - smoothstep(0.72, 1.0, progress));
		float rim = exp(-abs(r - 0.86 * smoothstep(0.0, 0.22, progress)) / 0.018);
		float turning = fract(turn + progress * 0.35);
		float inner = exp(-abs(r - 0.66) / 0.012) * step(0.25, fract(turning * 9.0));
		float teeth = smoothstep(0.10, 0.04, abs(fract(turning * 24.0) - 0.5)) * step(0.70, r) * step(r, 0.80);
		float arms = noise1(abs(fract(turn * 3.0) * 2.0 - 1.0) * 4.0 + r * 5.0 - progress * 9.0 + 20.0);
		float pull = smoothstep(0.52, 0.85, arms) * smoothstep(0.66, 0.15, r) * 0.7;
		float light = clamp(rim + inner * 0.8 + teeth * 0.7 + pull, 0.0, 1.0);
		float dark = smoothstep(0.88, 0.70, r) * 0.62;
		ALBEDO = mix(lime, pale, rim * 0.7) * light * open;
		ALPHA = max(dark, light * 0.5) * open;
	}
}

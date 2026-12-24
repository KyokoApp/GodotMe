shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Water in motion on an open tube. wall 0: the stream of the cannon, along V.
// wall 1: the wave that runs outwards, foaming at its crest (V 0).
uniform float progress = 0.0;
uniform float wall = 0.0;
uniform float power = 1.0;

float hash21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise2(vec2 p, float turns) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float left = mod(i.x, turns);
	float right = mod(i.x + 1.0, turns);
	return mix(mix(hash21(vec2(left, i.y)), hash21(vec2(right, i.y)), f.x), mix(hash21(vec2(left, i.y + 1.0)), hash21(vec2(right, i.y + 1.0)), f.x), f.y);
}

void vertex() {
	if (wall < 0.5) {
		// Narrow at the nozzle, then full, alive along its way.
		float along = VERTEX.z;
		float girth = mix(0.35, 1.0, smoothstep(0.0, 0.12, along)) * mix(1.0, 1.5, smoothstep(0.85, 1.0, along)) * (1.0 + 0.10 * sin(along * 46.0 - TIME * 40.0) + 0.07 * sin(along * 23.0 - TIME * 27.0 + VERTEX.x * 4.0));
		VERTEX.xy *= girth * power;
	} else {
		VERTEX.y *= 1.0 + 0.16 * sin(UV.x * TAU * 9.0 + TIME * 11.0) + 0.10 * sin(UV.x * TAU * 5.0 - TIME * 7.0);
	}
}

void fragment() {
	vec3 blue = vec3(0.04, 0.36, 1.05);
	vec3 clear = vec3(0.16, 0.80, 1.20);
	if (wall < 0.5) {
		float side = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
		float run = UV.y * 5.0 - TIME * 8.0;
		float n = noise2(vec2(UV.x * 8.0, run), 8.0);
		float strands = noise2(vec2(UV.x * 13.0, run * 0.8 + 40.0), 13.0) * 0.6 + noise2(vec2(UV.x * 23.0, run * 1.7 + 80.0), 23.0) * 0.4;
		vec3 water = mix(blue, clear, n);
		float foam = smoothstep(0.56, 0.86, strands * 0.75 + n * 0.35) + smoothstep(0.80, 1.0, UV.y) * strands;
		foam = min(foam, 1.0);
		water = mix(water, vec3(0.8, 1.2, 1.35), smoothstep(0.45, 0.95, side));
		ALBEDO = mix(water, vec3(1.7), foam);
		ALPHA = clamp(0.58 + 0.35 * side + foam * 0.4, 0.0, 1.0) * smoothstep(0.0, 0.3, power) * (1.0 - smoothstep(0.88, 1.0, UV.y + (n - 0.5) * 0.12));
	} else {
		float up = 1.0 - UV.y;
		float n = noise2(vec2(UV.x * 26.0, up * 3.0 - TIME * 5.0), 26.0);
		float crest = smoothstep(0.52, 0.86, up + (n - 0.5) * 0.45);
		float torn = 1.0 - smoothstep(0.78, 0.98, up + (n - 0.5) * 0.5);
		vec3 water = mix(blue, clear, up * 0.7 + n * 0.3);
		ALBEDO = mix(water, vec3(1.6), crest * 0.85);
		ALPHA = clamp(mix(0.62, 0.95, crest), 0.0, 1.0) * torn * (1.0 - smoothstep(0.55, 1.0, progress));
	}
}

shader_type canvas_item;
render_mode unshaded;
// Perfect dodge: shards of ice grow in from the edges and the colours cool down.
// One rectangle without reading the screen back, which is slow on phones.
uniform float strength = 0.0; // 0 nothing .. 1 fully grown
uniform float flash = 0.0; // The first moment only.
uniform float aspect = 1.7778;

float hash(float n) { return fract(sin(n * 78.233) * 43758.5453); }

// A ring of pointed shards: x is how far inside one this pixel is, y its tone.
vec2 shards(float turn, float r, float count, float seed, float shortest, float longest) {
	float cell = floor(turn * count);
	float across = fract(turn * count) - mix(0.35, 0.65, hash(cell + seed + 3.0));
	float reach = mix(shortest, longest, hash(cell + seed)) * strength;
	float inner = 1.18 - reach * (1.0 - abs(across) * 1.7);
	return vec2(r - inner, across > 0.0 ? 0.35 + 0.4 * hash(cell + seed + 7.0) : 0.85);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// Squarer than an ellipse, so the corners fill and the middle stays free.
	float r = pow(pow(abs(p.x), 3.0) + pow(abs(p.y), 3.0), 1.0 / 3.0);
	float turn = atan(p.y, p.x * aspect) / TAU + 0.5;
	vec2 back = shards(turn, r, 34.0, 1.0, 0.22, 0.50);
	vec2 front = shards(turn, r, 58.0, 20.0, 0.16, 0.36);
	float a = smoothstep(0.0, 0.10, back.x) * 0.34;
	vec3 tint = mix(vec3(0.20, 0.55, 0.92), vec3(0.72, 0.93, 1.0), back.y);
	float b = smoothstep(0.0, 0.05, front.x) * 0.55;
	tint = mix(tint, mix(vec3(0.30, 0.70, 1.0), vec3(0.95, 1.0, 1.0), front.y), b);
	a = max(a, b);
	// The bright rim of each shard.
	float rim = smoothstep(0.045, 0.0, abs(front.x)) + 0.6 * smoothstep(0.035, 0.0, abs(back.x));
	tint = mix(tint, vec3(0.93, 1.0, 1.0), clamp(rim, 0.0, 1.0));
	a = max(a, clamp(rim, 0.0, 1.0) * 0.6);
	a *= smoothstep(0.0, 0.15, strength);
	// A thin grey-blue veil takes the warmth out of the whole picture.
	float veil = 0.20 * strength + 0.35 * flash;
	vec3 cold = mix(vec3(0.42, 0.55, 0.70), vec3(0.88, 0.97, 1.0), flash);
	float alpha = a + veil * (1.0 - a);
	COLOR = vec4((tint * a + cold * veil * (1.0 - a)) / max(alpha, 0.001), alpha);
}

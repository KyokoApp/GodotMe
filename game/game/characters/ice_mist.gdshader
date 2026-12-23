shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Low rolling cold mist around the crystals: one upright card, one draw call.
uniform float progress = 1.0;
uniform float size = 1.0;

float hash21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	vec3 toward = normalize(vec3(CAMERA_POSITION_WORLD.x - base.x, 0.0, CAMERA_POSITION_WORLD.z - base.z));
	float open = mix(0.55, 1.0, 1.0 - pow(1.0 - progress, 3.0));
	VERTEX = base + right * VERTEX.x * size * open + vec3(0.0, VERTEX.y * size * mix(0.8, 1.0, progress), 0.0) + toward * 0.55 * size;
	MODELVIEW_MATRIX = VIEW_MATRIX;
}

void fragment() {
	// Metres on the card, before its scale.
	vec2 at = vec2((UV.x * 2.0 - 1.0) * 2.2, (1.0 - UV.y) * 1.5);
	float torn = noise2(at * 3.1 + vec2(0.0, -progress * 2.0)) * 0.6 + noise2(at * 7.3 + 9.0) * 0.4;
	float body = 0.0;
	float lit = 0.0;
	// Seven round puffs side by side, each a little higher or wider.
	for (int i = 0; i < 7; i++) {
		float n = float(i);
		float dice = hash21(vec2(n, 4.0));
		vec2 centre = vec2((n - 3.0) * 0.52, 0.16 + dice * 0.16 + progress * 0.14);
		float radius = mix(0.34, 0.56, hash21(vec2(n, 9.0))) * (1.0 - abs(n - 3.0) * 0.07);
		vec2 d = (at - centre) / vec2(radius * 1.15, radius * 0.85);
		float puff = smoothstep(1.0, 0.25, length(d) + (torn - 0.5) * 0.7);
		lit = mix(lit, clamp(0.5 + d.y * 0.55, 0.0, 1.0), puff);
		body = max(body, puff);
	}
	body *= smoothstep(0.0, 0.14, at.y);
	ALBEDO = mix(vec3(0.42, 0.76, 1.0), vec3(0.93, 1.0, 1.0), clamp(lit * 0.8 + torn * 0.25, 0.0, 1.0));
	ALPHA = body * 0.58 * smoothstep(0.0, 0.06, progress) * (1.0 - smoothstep(0.30, 0.95, progress));
}

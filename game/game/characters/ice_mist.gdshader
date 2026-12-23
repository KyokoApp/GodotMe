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
	float x = UV.x * 2.0 - 1.0;
	float y = 1.0 - UV.y;
	vec2 drift = vec2(x * 3.2 - x * progress * 1.6, y * 2.2 - progress * 1.1);
	float cloud = noise2(drift + 3.0) * 0.62 + noise2(drift * 2.3 + 11.0) * 0.38;
	// Rounded banks: high in the middle, thin at both ends, soft on the ground.
	float ceiling = (1.0 - x * x) * mix(0.30, 0.95, cloud);
	float body = smoothstep(ceiling, ceiling * 0.35, y) * smoothstep(0.0, 0.16, y) * smoothstep(1.0, 0.65, abs(x));
	float lit = smoothstep(ceiling * 0.35, ceiling, y);
	ALBEDO = mix(vec3(0.50, 0.80, 1.0), vec3(0.95, 1.0, 1.0), clamp(lit * 0.7 + cloud * 0.4, 0.0, 1.0));
	ALPHA = clamp(body * mix(0.35, 0.95, cloud), 0.0, 1.0) * 0.72 * smoothstep(0.0, 0.06, progress) * (1.0 - smoothstep(0.35, 1.0, progress));
}

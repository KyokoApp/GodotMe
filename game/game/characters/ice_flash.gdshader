shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
// One billboard per hit. First a needle-thin streak along the cut with a hot
// core, then a hollow burst of feathered frost thrown outward from it.
uniform float progress = 1.0;
uniform float size = 1.0;
uniform float burst = 1.0;
uniform float seed = 0.0;
uniform vec3 cut = vec3(1.0, 0.0, 0.0);
varying flat vec2 axis;

float hash11(float p) { return fract(sin(p * 91.345 + seed * 7.13) * 47453.5453); }
float noise1(float p) {
	float f = fract(p);
	return mix(hash11(floor(p)), hash11(floor(p) + 1.0), f * f * (3.0 - 2.0 * f));
}

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= size;
	vec2 on_screen = (VIEW_MATRIX * vec4(cut, 0.0)).xy;
	axis = length(on_screen) > 0.05 ? normalize(on_screen) : vec2(0.8, 0.6);
}

// Pointed feathers, one per slice of the circle.
float feathers(vec2 q, float r, float slices, float salt, float inner, float outer) {
	float turn = (atan(q.y, q.x) / TAU + 0.5) * slices;
	float cell = mod(floor(turn), slices) + salt;
	// Bend and fray every feather so none of them reads as a petal.
	float lane = abs(fract(turn) - 0.5 + (hash11(cell + 5.0) - 0.5) * 0.30 + (noise1(cell * 9.0 + r * 16.0) - 0.5) * 0.22) * 2.0;
	float reach = outer * mix(0.45, 1.0, hash11(cell));
	float along = clamp((r - inner) / max(reach - inner, 0.02), 0.0, 1.0);
	float body = smoothstep((1.0 - along) * 0.62, 0.0, lane) * step(0.18, hash11(cell + 21.0));
	return body * smoothstep(inner - 0.05, inner + 0.06, r) * (1.0 - along) * mix(0.45, 1.25, noise1(cell * 5.0 + r * 34.0));
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float r = length(p);
	if (r > 1.0) discard;
	vec2 q = vec2(dot(p, axis), dot(p, vec2(-axis.y, axis.x)));
	float flash = 1.0 - smoothstep(0.12, 0.52, progress);
	float thin = 0.004 + 0.020 * flash;
	float taper = max(1.0 - abs(q.x), 0.02);
	float streak = exp(-abs(q.y) / (thin * taper)) * smoothstep(1.0, 0.25, abs(q.x));
	float bar = exp(-abs(q.x) / (thin * max(1.0 - abs(q.y) * 3.0, 0.02))) * smoothstep(0.33, 0.05, abs(q.y));
	float core = exp(-r * r * 70.0);
	float hot = (streak + bar * 0.8 + core * 1.2) * flash;
	float halo = exp(-r * 7.0) * 0.55 * flash * (0.35 + 0.65 * burst);
	float frost = 0.0;
	if (burst > 0.0) {
		float grow = 1.0 - pow(1.0 - progress, 2.6);
		// Wider along the cut than across it.
		vec2 oval = vec2(q.x * 0.82, q.y * 1.12);
		float spread = length(oval);
		float inner = mix(0.02, 0.36, grow);
		float outer = mix(0.25, 0.72, grow);
		frost = max(feathers(oval, spread, 13.0, 0.0, inner, outer), feathers(oval, spread, 29.0, 40.0, inner * 0.6, outer * 0.85) * 0.75);
		frost *= burst * smoothstep(0.0, 0.10, progress) * (1.0 - smoothstep(0.25, 0.85, progress));
		frost = min(frost * 1.5, 1.0);
	}
	vec3 light = vec3(0.10, 0.60, 1.0) * halo + mix(vec3(0.20, 0.75, 1.0), vec3(1.0), clamp(hot, 0.0, 1.0)) * clamp(hot, 0.0, 1.0);
	vec3 ice = mix(vec3(0.30, 0.72, 1.0), vec3(0.93, 1.0, 1.0), frost);
	ALBEDO = light + ice * frost * 0.90;
	ALPHA = clamp(frost * 0.50 + hot * 0.5, 0.0, 1.0);
}

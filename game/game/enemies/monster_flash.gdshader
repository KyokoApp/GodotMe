shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
// One billboard per blow: a white-hot slash along the cut, then hard lime spikes
// with dark smoke between them.
uniform float progress = 1.0;
uniform float size = 1.0;
uniform float seed = 0.0;
uniform vec3 cut = vec3(1.0, 0.0, 0.0);
varying flat vec2 axis;

float hash11(float p) { return fract(sin(p * 91.345 + seed * 7.13) * 47453.5453); }

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= size;
	vec2 on_screen = (VIEW_MATRIX * vec4(cut, 0.0)).xy;
	axis = length(on_screen) > 0.05 ? normalize(on_screen) : vec2(0.8, 0.6);
}

float spikes(vec2 q, float r, float slices, float salt, float inner, float outer) {
	float turn = (atan(q.y, q.x) / TAU + 0.5) * slices;
	float cell = mod(floor(turn), slices) + salt;
	float lane = abs(fract(turn) - 0.5 + (hash11(cell + 5.0) - 0.5) * 0.4) * 2.0;
	float reach = outer * mix(0.35, 1.0, hash11(cell));
	float along = clamp((r - inner) / max(reach - inner, 0.02), 0.0, 1.0);
	return smoothstep((1.0 - along) * 0.55, (1.0 - along) * 0.30, lane) * smoothstep(inner - 0.03, inner + 0.03, r) * step(r, reach);
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float r = length(p);
	if (r > 1.0) discard;
	vec2 q = vec2(dot(p, axis), dot(p, vec2(-axis.y, axis.x)));
	float flash = 1.0 - smoothstep(0.10, 0.50, progress);
	float thin = 0.006 + 0.028 * flash;
	float slash = exp(-abs(q.y) / (thin * max(1.0 - abs(q.x), 0.02))) * smoothstep(1.0, 0.25, abs(q.x));
	float hot = clamp((slash + exp(-r * r * 55.0) * 1.3) * flash, 0.0, 1.0);
	float halo = exp(-r * 5.5) * 0.7 * flash;
	float grow = 1.0 - pow(1.0 - progress, 2.6);
	vec2 oval = vec2(q.x * 0.80, q.y * 1.15);
	float wide = length(oval);
	float inner = mix(0.02, 0.42, grow);
	float outer = mix(0.30, 0.86, grow);
	float show = smoothstep(0.0, 0.08, progress) * (1.0 - smoothstep(0.35, 0.9, progress));
	float burst = spikes(oval, wide, 11.0, 0.0, inner, outer) * show;
	float smoke = spikes(oval, wide, 17.0, 40.0, inner * 0.5, outer * 0.8) * show * (1.0 - burst) * 0.55;
	vec3 lime = vec3(0.50, 1.0, 0.08);
	ALBEDO = lime * halo + mix(lime, vec3(1.0, 1.0, 0.86), hot) * hot + mix(lime, vec3(0.92, 1.0, 0.60), 1.0 - grow) * burst * 0.95 + vec3(0.03, 0.06, 0.03) * smoke;
	ALPHA = clamp(burst * 0.7 + hot * 0.5 + smoke, 0.0, 1.0);
}

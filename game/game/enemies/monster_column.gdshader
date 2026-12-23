shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Lime light streaming up around a monster that appears or falls apart. The card
// turns around its own height toward the camera.
uniform float progress = 1.0;

float hash21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x), mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	vec3 side = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	float scale = length(MODEL_MATRIX[0].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(side * scale, 0.0), vec4(0.0, scale, 0.0, 0.0), vec4(cross(side, vec3(0.0, 1.0, 0.0)) * scale, 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	float up = 1.0 - UV.y;
	float open = smoothstep(0.0, 0.15, progress) * (1.0 - smoothstep(0.45, 1.0, progress));
	float strand = noise2(vec2(UV.x * 26.0, up * 2.2 - progress * 5.0));
	float wisp = smoothstep(0.55, 0.92, strand);
	float shape = smoothstep(1.0, 0.45, x) * pow(1.0 - up, 1.3) * smoothstep(0.0, 0.03, up);
	ALBEDO = mix(vec3(0.30, 0.85, 0.04), vec3(0.90, 1.0, 0.55), wisp);
	ALPHA = clamp((wisp * 0.75 + 0.16) * shape * open, 0.0, 1.0);
}

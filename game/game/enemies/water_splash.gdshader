shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// One billboard per splash: one body of water that is torn into drops,
// which cling to each other as long as they are close (metaballs) and fall back.
uniform float progress = 1.0;
uniform float size = 1.0;
uniform float seed = 0.0;

float hash11(float p) { return fract(sin(p * 91.345 + seed * 7.13) * 47453.5453); }

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= size;
	VERTEX.z += 0.25; // In front of the body it bursts on.
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float r = length(p);
	if (r > 1.0) discard;
	float grow = 1.0 - pow(1.0 - progress, 2.6);
	float fall = progress * progress * 0.42;
	// The sum of all drops, and which way it slopes: that is the surface.
	float middle = 0.30 * (1.0 - smoothstep(0.0, 0.50, progress));
	float field = middle * middle / (r * r + 0.0004);
	vec2 slope = p * field / (r * r + 0.0004);
	for (int i = 0; i < 13; i++) {
		float k = float(i);
		float turn = (k + hash11(k) * 0.9) * TAU / 13.0;
		float far = mix(0.30, 0.88, hash11(k + 20.0));
		vec2 at = vec2(cos(turn), sin(turn) * 0.85 + 0.12) * far * grow;
		at.y -= fall * mix(0.5, 1.2, hash11(k + 40.0));
		float big = mix(0.055, 0.125, hash11(k + 60.0) * (1.25 - far)) * (1.0 - progress * progress);
		vec2 d = p - at;
		// Longer along its way while it is fast.
		vec2 way = vec2(cos(turn), sin(turn));
		float along = dot(d, way) * mix(0.62, 1.0, smoothstep(0.0, 0.7, progress));
		float across = dot(d, vec2(-way.y, way.x));
		float q = along * along + across * across + 0.0002;
		float part = big * big / q;
		field += part;
		slope += d * part / q;
	}
	float shape = smoothstep(0.92, 1.08, field);
	float edge = 1.0 - smoothstep(1.0, 2.1, field);
	vec2 side = normalize(slope + vec2(0.0001));
	float glint = smoothstep(0.60, 0.95, dot(side, vec2(-0.50, 0.86))) * smoothstep(1.15, 1.6, field) * (1.0 - smoothstep(2.4, 4.0, field));
	float flash = exp(-r * r * 26.0) * (1.0 - smoothstep(0.0, 0.22, progress));
	float fade = 1.0 - smoothstep(0.72, 1.0, progress);
	vec3 water = mix(vec3(0.05, 0.42, 1.05), vec3(0.14, 0.78, 1.20), smoothstep(-0.7, 0.7, side.y));
	water = mix(water, vec3(0.72, 1.15, 1.35), edge * 0.85);
	water = mix(water, vec3(1.7), glint);
	float alpha = shape * mix(0.70, 0.96, max(edge, glint)) * fade;
	ALBEDO = water * alpha + vec3(0.7, 1.1, 1.3) * flash * 0.6;
	ALPHA = clamp(alpha + flash * 0.3, 0.0, 1.0);
}

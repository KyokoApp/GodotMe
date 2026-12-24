shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// One billboard per splash: a crown of water that bursts open into round drops.
uniform float progress = 1.0;
uniform float size = 1.0;
uniform float seed = 0.0;

float hash11(float p) { return fract(sin(p * 91.345 + seed * 7.13) * 47453.5453); }

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= size;
	VERTEX.z += 0.25; // In front of the body it bursts on.
}

// Tongues of water: x how much, y how close to the edge.
vec2 tongues(vec2 p, float slices, float salt, float grow, float thick) {
	float r = length(p);
	float turn = (atan(p.y, p.x) / TAU + 0.5) * slices;
	float cell = mod(floor(turn), slices) + salt;
	float lane = (fract(turn) - 0.5 + (hash11(cell + 4.0) - 0.5) * 0.35) * TAU * r / slices;
	float reach = grow * mix(0.50, 0.92, hash11(cell));
	float tail = mix(0.0, reach, smoothstep(0.25, 0.95, progress));
	float along = clamp((r - tail) / max(reach - tail, 0.01), 0.0, 1.0);
	float width = thick * mix(0.35, 1.0, along) * (1.0 - progress * 0.75);
	// A round head at the end of every tongue.
	float head = width * 1.25 - length(vec2(lane, r - reach));
	float neck = min(width * 0.55 - abs(lane), min(r - tail, reach - r));
	float d = max(head, neck);
	return vec2(smoothstep(0.0, 0.012, d), 1.0 - smoothstep(0.0, 0.030, d));
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float r = length(p);
	if (r > 1.0) discard;
	float grow = 1.0 - pow(1.0 - progress, 3.0);
	p.y += progress * progress * 0.22; // The water falls back.
	vec2 big = tongues(p, 11.0, 0.0, grow * 0.95, 0.075);
	vec2 small = tongues(p, 17.0, 40.0, grow * 0.72, 0.045);
	float pool = 1.0 - smoothstep(0.0, 0.03, length(p) - 0.42 * grow * (1.0 - smoothstep(0.1, 0.55, progress)));
	float shape = max(max(big.x, small.x), pool);
	float edge = max(max(big.x * big.y, small.x * small.y), pool * 0.35);
	float ring = exp(-abs(r - 0.92 * grow) / 0.018) * (1.0 - smoothstep(0.1, 0.55, progress));
	float flash = exp(-r * r * 14.0) * (1.0 - smoothstep(0.0, 0.28, progress));
	float fade = 1.0 - smoothstep(0.62, 1.0, progress);
	vec3 water = mix(vec3(0.05, 0.42, 1.05), vec3(0.70, 1.15, 1.35), edge);
	water = mix(water, vec3(1.7), smoothstep(0.35, 0.0, abs(fract(p.y * 6.0 + p.x * 2.0) - 0.5) * 4.0) * 0.35 * shape);
	float alpha = clamp(shape * mix(0.72, 0.96, edge), 0.0, 1.0) * fade;
	ALBEDO = water * alpha + vec3(0.65, 1.1, 1.3) * ring * 0.8 + vec3(1.0, 1.35, 1.5) * flash;
	ALPHA = clamp(alpha + ring * 0.35 + flash * 0.4, 0.0, 1.0);
}

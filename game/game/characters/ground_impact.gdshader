shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Frost, cracks, slash and shards of one sword landing; see GroundMarks._crack_mesh().
// INSTANCE_CUSTOM: age in seconds, life in seconds, seed.
varying flat vec3 mark;
varying float layer;

float hash21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

void vertex() {
	mark = INSTANCE_CUSTOM.xyz;
	layer = UV2.x;
	float t = mark.x / mark.y;
	if (layer > 3.5) {
		// Splinters thrown outwards on a short arc.
		float air = min(mark.x, 0.55);
		float speed = mix(1.0, 2.6, UV2.y);
		vec2 way = COLOR.gb * 2.0 - 1.0;
		VERTEX *= 1.0 - smoothstep(0.35, 0.55, mark.x);
		VERTEX.xz += way * speed * air;
		VERTEX.y += max(0.0, mix(3.0, 1.9, UV2.y) * air - 6.5 * air * air);
	} else if (layer > 2.5) {
		// Standing splinters pop up at once and sink back while the mark fades.
		VERTEX.y *= min(1.0, 0.6 + mark.x * 8.0) * (1.0 - smoothstep(0.45, 0.95, t));
	}
}

void fragment() {
	float t = mark.x / mark.y;
	float fade = 1.0 - smoothstep(0.30, 1.0, t);
	float heat = exp(-mark.x * 5.0);
	float across = abs(UV.y * 2.0 - 1.0);
	vec3 deep = vec3(0.10, 0.52, 1.0);
	vec3 pale = vec3(0.62, 0.93, 1.0);
	// The ice runs outwards within a tenth of a second, half of it on frame one.
	float reach = 0.55 + mark.x * 9.0;
	if (layer < 0.5) {
		vec2 p = UV * 2.0 - 1.0;
		float rim = length(p) + (noise(p * 5.0 + mark.z) - 0.5) * 0.45;
		float body = smoothstep(0.95, 0.15, rim);
		float grain = noise(p * 22.0 + mark.z * 3.0);
		vec2 cell = floor(p * 26.0);
		float spark = step(0.93, hash21(cell + mark.z)) * smoothstep(0.45, 0.1, length(fract(p * 26.0) - 0.5));
		spark *= 0.5 + 0.5 * sin(mark.x * 13.0 + hash21(cell) * 40.0);
		ALBEDO = mix(deep, pale, clamp(grain * 0.7 + spark + heat * 0.4, 0.0, 1.0));
		ALPHA = clamp(body * (0.10 + 0.24 * grain + 0.22 * heat) + body * spark * 0.9, 0.0, 1.0) * fade;
	} else if (layer < 1.5) {
		float line = smoothstep(0.42, 0.18, across);
		float glow = pow(1.0 - across, 2.0) * 0.55;
		ALBEDO = mix(deep, mix(pale, vec3(1.0), 0.55 + heat * 0.45), line);
		ALPHA = max(line, glow) * smoothstep(reach, reach - 0.15, UV2.y) * fade;
	} else if (layer < 2.5) {
		float torn = noise(vec2(UV.x * 26.0, mark.z)) * 0.30;
		float line = smoothstep(0.62 - torn, 0.30 - torn, across);
		float glow = pow(1.0 - across, 1.5) * 0.7;
		ALBEDO = mix(vec3(0.20, 0.66, 1.0), vec3(0.96, 1.0, 1.0), line);
		ALPHA = max(line, glow) * smoothstep(reach + 0.1, reach - 0.1, UV2.y) * fade;
	} else {
		ALBEDO = mix(mix(vec3(0.16, 0.60, 1.0), vec3(0.72, 0.96, 1.0), COLOR.r), vec3(1.0), UV.x * 0.6);
		ALPHA = 0.95 * (1.0 - smoothstep(0.75, 1.0, t));
	}
}

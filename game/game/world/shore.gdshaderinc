// The sea's edge, shared by the sand and the water so both show one wave.
// Include ground_color.gdshaderinc first. Everything here is arithmetic on the
// existing noise picture: nothing is added to the scene.
// The same outline as Diorama.shore_distance().
uniform vec2 beach_half = vec2(79.6, 40.8);
uniform float beach_corner = 21.0;

// Metres outside the resting waterline, and the point of that line nearest to p.
float outline(vec2 p, vec2 reach, float corner, out vec2 bank) {
	vec2 q = abs(p) - reach + corner;
	vec2 r = max(q, vec2(0.0));
	float sea = length(r) + min(max(q.x, q.y), 0.0) - corner;
	vec2 out_ward = max(q.x, q.y) > 0.0 ? r / max(length(r), 0.0001) : (q.x > q.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0));
	bank = p - out_ward * sign(p) * sea;
	return sea;
}

// The same for the island this ground belongs to.
float sea_distance(vec2 p, out vec2 bank) { return outline(p - island_at, beach_half, beach_corner, bank); }

// One train of waves. Noise along the shore shifts its clock, so neighbouring
// stretches are never in step, and every single wave has its own size there.
// x: how far it now runs up, y: how far the sand is still wet from it, z: how
// far out the next one is, w: how tall that one already stands.
vec4 wave_train(vec2 bank, float pace, float grain, float seed) {
	float clock = TIME * pace + noise2(bank * grain + seed) * 1.9 + noise2(bank * grain * 2.9 - TIME * 0.035 + seed) * 0.55;
	float count = floor(clock);
	float t = clock - count;
	float size = mix(0.12, 1.0, noise2(bank * 0.13 + mod(count, 16.0) * vec2(3.7, 5.9) + seed));
	float rise = size * smoothstep(0.0, 0.36, t);
	return vec4(rise * (1.0 - smoothstep(0.34, 0.98, t)), rise * (1.0 - smoothstep(0.70, 1.0, t)), (1.0 - t) * 4.5, smoothstep(0.35, 0.80, t));
}

// x: metres the water now reaches up the sand, y: metres it is wet, z: the
// coming crest, metres out, w: how tall that one is.
vec4 surf(vec2 bank) {
	vec4 one = wave_train(bank, 0.125, 0.055, 3.0);
	vec4 two = wave_train(bank, 0.083, 0.090, 11.0);
	float rest = 0.15 + 0.75 * noise2(bank * 0.21 + 7.0);
	return vec4(rest + max(one.x * 2.2, two.x * 1.8), rest + max(one.y * 2.2, two.y * 1.8), one.zw);
}

// The white edge: a full line where the water ends, then lace that thins out.
// front: metres from the water's edge, inside the water. torn: noise at p.
float surf_foam(float front, float torn, float away) {
	float soft = 0.16 + away * 0.006; // Feathered edge: no ruled line on the sand.
	float ragged = front + (torn - 0.5) * 0.30;
	float line = smoothstep(-soft, soft, ragged) * (1.0 - smoothstep(0.10, 0.42 + soft, ragged));
	float lace = smoothstep(0.55, 0.75, torn) * smoothstep(0.0, 0.2, front) * (1.0 - smoothstep(0.4, 1.5, front));
	return max(line, lace * 0.6);
}

float water_swell(vec2 p) {
	return sin(dot(p, vec2(0.17, 0.065)) - TIME * 0.58) * 0.48 + sin(dot(p, vec2(-0.08, 0.21)) - TIME * 0.42) * 0.32 + sin(dot(p, vec2(0.31, -0.16)) - TIME * 0.72) * 0.20;
}

vec2 water_chop(vec2 p) {
	return vec2(noise2(p * 0.95 + vec2(TIME * 0.50, TIME * 0.22)),
		noise2(p * 1.35 - vec2(TIME * 0.31, TIME * 0.47) + 5.0));
}

// off_shore: metres outside the waterline, up: how steeply it is looked at.
vec3 water_color(float off_shore, float swell, vec2 chop, float up) {
	// Sand showing through, turquoise, then deep blue.
	float depth = off_shore + swell * 0.5;
	vec3 color = mix(vec3(0.34, 0.44, 0.38), vec3(0.130, 0.335, 0.360), smoothstep(0.0, 14.0, depth));
	color = mix(color, vec3(0.050, 0.155, 0.245), smoothstep(10.0, 55.0, depth));
	color *= 0.90 + 0.10 * swell + 0.22 * (chop.x + chop.y - 1.0);
	// Flatter views see more sky in it.
	return mix(color, vec3(0.56, 0.52, 0.50), pow(1.0 - clamp(up, 0.0, 1.0), 6.0) * 0.45);
}

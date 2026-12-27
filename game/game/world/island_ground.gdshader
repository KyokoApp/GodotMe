shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_disabled;
#include "res://game/world/ground_color.gdshaderinc"
#include "res://game/world/shore.gdshaderinc"
// Fight arena: centre x, centre z, radius.
uniform vec3 arena = vec3(0.0, 0.0, 1.0);
uniform vec2 home = vec2(0.0); // The teleport diamond.
uniform float wet = 0.0; // Puddles: 0 dry, 1 after a shower.
uniform float night = 0.0; // 0 day, 1 night; the weather sets it.
varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 w = world_pos.xz;
	vec2 p = w - island_at;
	float away = length(VERTEX);
	float near = 1.0 - smoothstep(9.0, 34.0, away); // Fine detail only where it can be seen.
	float broad = noise2(w * 0.06);
	float medium = noise2(w * 0.35);
	float medium2 = noise2(p * 0.35 + 19.0);
	float fine = noise2(p * 2.6);
	float grain = near > 0.0 ? mix(0.5, noise2(p * 8.3 + 3.0), near) : 0.5;
	// A little wobble keeps the painted borders from looking ruled.
	vec2 wobble = (vec2(medium, medium2) - 0.5) * 0.9 + (fine - 0.5) * 0.25;
	vec2 uv = (p + wobble) / world_size + 0.5;
	vec4 zones = textureLod(ground_mask, uv, 2.0);
	float worn = zones.g; // 0 off the path, 1 along its middle.
	float baked = textureLod(ground_mask, p / world_size + 0.5, 0.0).b;
	float variation = broad * 0.4 + medium * 0.35 + fine * 0.25;
	float tooth = (fine - 0.5) * 0.55 + (grain - 0.5) * 0.40; // Ragged blending of the borders.

	// Meadow. Far off, where no blade stands, it takes the colour of their tips.
	vec3 color = grass_color(broad, medium) * mix(0.92, 1.32, fine * 0.6 + grain * 0.4);
	color *= mix(1.0, 1.45, smoothstep(8.0, 30.0, away));

	// Sand: pale and dry above, darker and firm toward the water.
	vec3 sand = mix(vec3(0.430, 0.350, 0.255), vec3(0.560, 0.470, 0.355), variation) * mix(0.90, 1.10, grain);
	float ripple = sin(dot(p, vec2(1.6, 3.1)) + medium * 9.0 + medium2 * 5.0);
	sand *= 1.0 + 0.055 * ripple * near;
	color = mix(color, sand, smoothstep(0.30, 0.70, zones.r + tooth * 0.5));

	// Trampled earth of the enemy area.
	float patches = smoothstep(0.40, 0.62, medium2 * 0.7 + fine * 0.3);
	vec3 earth = mix(vec3(0.270, 0.185, 0.135), vec3(0.410, 0.295, 0.215), variation) * mix(0.86, 1.14, grain) * mix(0.93, 1.04, patches);
	color = mix(color, earth, smoothstep(0.28, 0.72, 1.0 - zones.a + tooth * 0.6));

	// The path: dry grass, then dark loose soil at its sides, pale and trodden in the middle.
	vec3 soil = mix(vec3(0.215, 0.155, 0.110), vec3(0.455, 0.355, 0.255), smoothstep(0.35, 0.95, worn + (medium - 0.5) * 0.35));
	soil *= mix(0.78, 1.20, fine * 0.55 + grain * 0.45);
	float stone = 0.0;
	if (worn > 0.3 && near > 0.0) {
		stone = smoothstep(0.80, 0.84, noise2(p * 5.1 + 31.0)) * near;
	}
	soil = mix(soil, vec3(0.50, 0.44, 0.37) * mix(0.75, 1.1, grain), stone * 0.55);
	color = mix(color, color * vec3(1.20, 0.92, 0.75), smoothstep(0.04, 0.35, worn) * (1.0 - zones.r));
	color = mix(color, soil, smoothstep(0.30, 0.66, worn + tooth * 0.75));

	// Arena floor with its markers, painted on and partly worn off.
	vec2 from_arena = p - arena.xy;
	float reach = length(from_arena);
	vec3 light = vec3(0.0);
	if (reach < arena.z + 1.0) {
		vec3 clay = mix(vec3(0.390, 0.305, 0.220), vec3(0.520, 0.420, 0.310), variation) * mix(0.88, 1.12, grain) * mix(0.94, 1.04, patches);
		clay *= mix(0.72, 1.0, smoothstep(arena.z, arena.z - 3.0, reach));
		color = mix(color, clay, 1.0 - smoothstep(arena.z - 0.45, arena.z, reach + tooth * 0.6));
		float line = max(0.0015 * away, 0.015); // Keeps the edges smooth far away.
		float dash = smoothstep(0.0, 0.02, 0.31 - abs(fract(atan(from_arena.y, from_arena.x) / TAU * 26.0) - 0.5));
		float mark = dash * (1.0 - smoothstep(0.17, 0.19 + line, abs(reach - arena.z + 0.55)));
		mark = max(mark, 1.0 - smoothstep(0.035, 0.050 + line, abs(reach - arena.z + 0.98)));
		vec2 fold = vec2(max(abs(from_arena.x), abs(from_arena.y)), min(abs(from_arena.x), abs(from_arena.y)));
		float along = fold.x - (arena.z - 2.9);
		mark = max(mark, (1.0 - smoothstep(0.0, 0.03 + line, fold.y - along * 0.42)) * smoothstep(0.0, 0.03, along) * (1.0 - smoothstep(1.25, 1.28 + line, along)));
		mark *= mix(0.50, 0.95, smoothstep(0.32, 0.55, fine * 0.6 + grain * 0.4));
		color = mix(color, vec3(0.42, 0.055, 0.050), mark);
		light = vec3(0.10, 0.008, 0.006) * mark;
	}

	// Teleport point: a pale stone disc with a lit ring.
	float r = distance(p, home);
	if (r < 5.0) {
		float disc = 1.0 - smoothstep(1.62, 1.72, r + (fine - 0.5) * 0.12);
		color = mix(color, vec3(0.27, 0.30, 0.35) * mix(0.8, 1.15, fine * 0.5 + grain * 0.5), disc);
		float ring = 1.0 - smoothstep(0.045, 0.085, abs(r - 1.42));
		ring = max(ring, 0.55 * (1.0 - smoothstep(0.02, 0.05, abs(r - 0.92))));
		light = vec3(0.10, 0.62, 1.0) * (ring * 1.5 + 0.30 * exp(-r * r * 0.30)) * (0.88 + 0.12 * sin(TIME * 1.6));
	}

	// Bare rock on steep ground: the cliff island's sides and ridge are
	// painted stone wherever the slope itself falls away.
	float rocky = smoothstep(0.88, 0.66, world_normal.y) * (0.55 + 0.45 * noise2(p * 0.8));
	vec3 rock = mix(vec3(0.30, 0.275, 0.25), vec3(0.46, 0.43, 0.39), variation) * mix(0.85, 1.12, grain);
	color = mix(color, rock, rocky * 0.85);

	// Wet sand near the waterline, darker below it, with a thin sheen of sky.
	float damp = 1.0 - smoothstep(-0.62 + (medium - 0.5) * 0.14, -0.08, world_pos.y);
	color *= mix(vec3(1.0), vec3(0.50, 0.53, 0.60), damp);
	color = mix(color, vec3(0.36, 0.40, 0.44), (1.0 - smoothstep(-0.70, -0.30, world_pos.y)) * 0.22);

	// Waves running up the beach: wet sand left behind, a film of water, foam.
	vec2 bank;
	float sea = sea_distance(w, bank);
	if (sea > -3.6 && sea < 0.6) {
		vec4 run = surf(bank);
		color *= mix(vec3(1.0), vec3(0.56, 0.59, 0.65), smoothstep(-0.30, 0.25, sea + run.y + (fine - 0.5) * 0.3) * (1.0 - damp));
		float front = sea + run.x;
		if (front > -0.3 || sea > -2.2) {
			float torn = noise2(w * 3.1 + TIME * 0.12);
			float up = normalize(CAMERA_POSITION_WORLD - world_pos).y;
			vec3 film = water_color(sea + 2.0, water_swell(w), water_chop(w), up);
			// At night the sea plane goes navy; the film must take the same
			// tone, or a pale ruled strip is left along the waterline.
			film *= mix(vec3(1.0), vec3(0.19, 0.63, 1.07), night);
			float covered = smoothstep(-0.22, 0.26, front + (torn - 0.5) * 0.3) * mix(0.45, 1.0, smoothstep(0.0, max(run.x, 0.2), front));
			// The resting waterline is always covered at night; without it a
			// dark wet-sand band sits between the film and the sea plane.
			covered = max(covered, smoothstep(-1.8, 0.05, sea + (torn - 0.5) * 0.3) * night);
			NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, covered));
			color = mix(color, film, covered);
			color = mix(color, vec3(0.86, 0.85, 0.82), surf_foam(front, torn, away) * 0.85);
		}
	}

	// Rain: puddles sit in the hollows and spread with the shower, then dry out slowly.
	float pool_field = noise2(w * 0.09 + 13.0) * 0.6 + noise2(p * 0.7 + 5.0) * 0.4;
	float pools = smoothstep(mix(0.93, 0.60, wet), mix(0.95, 0.66, wet), pool_field) * (1.0 - smoothstep(0.30, 0.55, zones.r)) * (1.0 - damp);
	// Still water over the grass: a muted teal that takes the colour of the ground under it,
	// lighter where the sky is seen in it, see-through at the edges and glossy in the middle.
	vec3 pool = mix(vec3(0.255, 0.330, 0.330), vec3(0.440, 0.545, 0.560), fine) * (1.0 + 0.06 * sin(TIME * 2.2 + dot(p, vec2(2.3, 1.7))));
	pool = mix(pool, color * vec3(0.92, 1.00, 1.02), 0.35);
	float wet_depth = pools * (0.55 + 0.25 * smoothstep(0.6, 0.9, pool_field));
	color = mix(color, pool, wet_depth);

	ALBEDO = color * painted_shade(p, baked);
	EMISSION = light;
	ROUGHNESS = mix(1.0, 0.22, pools);
}

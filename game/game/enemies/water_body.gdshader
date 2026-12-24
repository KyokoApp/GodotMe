shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_back;
// The water monster: thin water that is paler at its edge, veins and waves drifting
// over it, hard white glints, and a violet vortex that seems to turn in the middle
// of the body from every side (a flat spiral laid through the body's centre).
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap; // Only the eye; the rest is clear.
uniform sampler2D water_map : filter_linear_mipmap, repeat_enable; // Veins, blobs, waves.
uniform vec3 core_at = vec3(0.0, 0.95, 0.0);
uniform vec3 to_sun = vec3(0.3, 0.8, 0.5);
uniform vec4 albedo_tint = vec4(1.0); // Above 1 for a moment when it is hit.
uniform float spin = 0.0;
uniform float rage = 0.0;
uniform float ripple = 0.0;
uniform float beat = 0.0;
varying vec3 spot;
varying vec3 core_view;

void vertex() {
	spot = VERTEX;
	float wave = sin(VERTEX.y * 8.0 - beat * 3.1) + sin(VERTEX.x * 7.0 + VERTEX.z * 5.0 + beat * 2.3);
	float shiver = sin(VERTEX.y * 26.0 - beat * 24.0) + sin(VERTEX.x * 21.0 + beat * 19.0);
	VERTEX += NORMAL * (wave * 0.007 * (1.0 + rage) + shiver * 0.016 * ripple);
	core_view = (MODELVIEW_MATRIX * vec4(core_at, 1.0)).xyz;
}

void fragment() {
	const vec3 deep = vec3(0.010, 0.120, 0.520);
	const vec3 mid = vec3(0.060, 0.400, 1.000);
	const vec3 teal = vec3(0.150, 0.900, 1.050);
	const vec3 pale = vec3(0.620, 1.000, 1.180);
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float facing = clamp(dot(n, v), 0.0, 1.0);
	vec3 a = texture(water_map, vec2(spot.x + spot.z * 0.6, spot.y) * 0.62 + vec2(0.013, -0.045) * beat).rgb;
	vec3 b = texture(water_map, vec2(spot.z - spot.x * 0.5, spot.y) * 0.38 + vec2(-0.02, -0.026) * beat).rgb;
	vec3 bent = normalize(n + vec3(a.b - 0.5, b.b - 0.5, 0.0) * (0.30 + 0.5 * ripple));
	vec3 sun = normalize((VIEW_MATRIX * vec4(to_sun, 0.0)).xyz);

	vec3 water = mix(teal, mid, smoothstep(0.05, 0.75, spot.y));
	water = mix(water, deep, smoothstep(0.25, 1.0, facing) * 0.55);
	water = mix(water, mid * 1.25, b.g * 0.35);
	water += pale * a.r * 0.13;
	water *= mix(0.74, 1.14, smoothstep(0.38, 0.56, 0.5 + 0.5 * dot(bent, sun)));

	float solid = 0.0;
	if (UV2.x > 0.5) {
		// Where the line of sight passes the body's centre.
		vec2 d = (VERTEX * (core_view.z / VERTEX.z)).xy - core_view.xy;
		float r = length(d) / (0.34 + 0.05 * rage);
		float turn = atan(d.y, d.x);
		float arms = 0.5 + 0.5 * sin(turn * 2.0 + log(r + 0.06) * 5.5 + spin);
		float fine = 0.5 + 0.5 * sin(turn * 3.0 + log(r + 0.06) * 8.0 + spin * 1.4);
		float inside = (1.0 - smoothstep(0.55, 1.0, r)) * smoothstep(0.15, 0.55, facing);
		vec3 violet = mix(vec3(0.075, 0.030, 0.480), vec3(0.420, 0.160, 1.250), smoothstep(0.35, 0.75, arms));
		violet = mix(violet, vec3(0.35, 1.05, 1.30), smoothstep(0.72, 0.95, fine) * 0.55);
		violet += vec3(0.55, 0.85, 1.20) * exp(-r * r * 26.0) * (0.8 + 1.8 * rage);
		water = mix(water, violet * (1.0 + 0.9 * rage), inside * (0.55 + 0.45 * smoothstep(0.2, 0.6, arms)));
		solid = inside;
	}
	float rim = pow(1.0 - facing, 2.0);
	water = mix(water, mix(pale, vec3(0.9, 1.25, 1.4), rage), rim * 0.72);
	water += vec3(0.05, 0.30, 0.45) * rage * (0.6 + 0.4 * sin(beat * 9.0));

	vec4 eye = texture(albedo_tex, UV);
	water = mix(water, eye.rgb * (1.0 + 0.8 * rage), eye.a);
	float glint = smoothstep(0.955, 0.985, dot(bent, normalize(sun + v)));
	glint = max(glint, smoothstep(0.945, 0.965, dot(bent, normalize(vec3(-0.42, 0.72, 0.55)))) * 0.9);
	water = mix(water, vec3(1.7), glint * (1.0 - 0.6 * eye.a));
	ALBEDO = water * albedo_tint.rgb;
	ALPHA = clamp(max(mix(0.80, 0.97, rim), max(max(solid * 0.94, eye.a), glint)), 0.0, 1.0);
}

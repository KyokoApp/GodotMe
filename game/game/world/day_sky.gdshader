shader_type sky;

// A clear day: a pale warm haze low down, a bank of tall clouds behind it and
// slow painted clouds above, lit from the sun's side.
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform vec3 horizon : source_color = vec3(0.8, 0.9, 0.95);
uniform vec3 to_sun = vec3(0.367, 0.755, 0.544);
float noise2(vec2 p) { return textureLod(noise_tex, p / 16.0, 0.0).r; }

void sky() {
	vec3 dir = normalize(EYEDIR);
	float height = clamp(dir.y, 0.0, 1.0);
	vec3 color = mix(vec3(0.25, 0.52, 0.80), vec3(0.045, 0.20, 0.54), smoothstep(0.10, 0.62, height));
	color = mix(horizon, color, smoothstep(0.0, 0.24, height));
	float sunward = max(dot(dir, to_sun), 0.0);
	if (!AT_CUBEMAP_PASS && dir.y > -0.02) {
		// Cumulus bank along the horizon. Whole repeats of the noise go around.
		float turn = atan(dir.x, dir.z) / TAU * 16.0;
		float puff = noise2(vec2(turn * 5.0, 3.0)) * 0.6 + noise2(vec2(turn * 13.0, 9.0 + height * 30.0)) * 0.4;
		float top = 0.015 + 0.21 * smoothstep(0.32, 0.95, noise2(vec2(turn * 1.0, 6.5))) * (0.45 + puff);
		float bank = smoothstep(top, top - 0.012, height);
		vec3 tower = mix(vec3(0.42, 0.60, 0.80), vec3(0.93, 0.95, 0.96), smoothstep(0.25, 0.95, height / top + (puff - 0.5) * 0.7));
		color = mix(color, mix(horizon, tower, smoothstep(0.0, 0.09, height)), bank * 0.85);

		if (height > 0.10) {
			vec2 p = dir.xz / (height + 0.12) * 1.25 + vec2(3.0 + TIME * 0.004, 7.0);
			float cloud = noise2(p) * 0.55 + noise2(p * 2.3 + 4.0) * 0.30 + noise2(p * 5.1 + 9.0) * 0.15;
			float toward = noise2(p + to_sun.xz * 0.45) * 0.62 + noise2(p * 2.3 + 4.0 + to_sun.xz) * 0.38;
			float body = smoothstep(0.55, 0.62, cloud) * smoothstep(0.10, 0.26, height);
			vec3 lit = mix(vec3(0.50, 0.66, 0.84), vec3(0.94, 0.96, 0.97), smoothstep(-0.06, 0.10, cloud - toward + 0.03));
			color = mix(color, lit, body * 0.88);
		}
	}
	color += vec3(1.0, 0.86, 0.60) * (pow(sunward, 6.0) * 0.10 + pow(sunward, 60.0) * 0.30 + smoothstep(0.9990, 0.9994, sunward));
	COLOR = color;
}

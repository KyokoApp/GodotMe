shader_type sky;

// Late afternoon: a warm haze low down, a bank of tall clouds behind it and
// slow painted clouds above, lit from the sun's side.
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform vec3 horizon : source_color = vec3(0.8, 0.9, 0.95);
uniform vec3 to_sun = vec3(0.367, 0.755, 0.544);
uniform vec3 to_moon = vec3(0.0, 1.0, 0.0);
uniform float night = 0.0; // 0 day, 1 night; the weather sets it.
uniform float dusk = 0.0; // 1 while the sun touches the horizon; the weather sets it.
float noise2(vec2 p) { return textureLod(noise_tex, p / 16.0, 0.0).r; }
float hash21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void sky() {
	vec3 dir = normalize(EYEDIR);
	float height = clamp(dir.y, 0.0, 1.0);
	vec3 color = mix(vec3(0.43, 0.52, 0.60), vec3(0.150, 0.270, 0.420), smoothstep(0.10, 0.70, height));
	color = mix(horizon, color, smoothstep(0.0, 0.30, height));
	float sunward = max(dot(dir, to_sun), 0.0);
	if (!AT_CUBEMAP_PASS && dir.y > -0.02) {
		// Cumulus bank along the horizon. Whole repeats of the noise go around.
		float turn = atan(dir.x, dir.z) / TAU * 16.0;
		float puff = noise2(vec2(turn * 5.0, 3.0)) * 0.6 + noise2(vec2(turn * 13.0, 9.0 + height * 30.0)) * 0.4;
		float top = 0.015 + 0.21 * smoothstep(0.32, 0.95, noise2(vec2(turn * 1.0, 6.5))) * (0.45 + puff);
		float bank = smoothstep(top, top - 0.012, height);
		vec3 tower = mix(vec3(0.50, 0.50, 0.58), vec3(0.90, 0.82, 0.73), smoothstep(0.25, 0.95, height / top + (puff - 0.5) * 0.7));
		color = mix(color, mix(horizon, tower, smoothstep(0.0, 0.09, height)), bank * 0.85);

		if (height > 0.10) {
			vec2 p = dir.xz / (height + 0.12) * 1.25 + vec2(3.0 + TIME * 0.004, 7.0);
			float cloud = noise2(p) * 0.55 + noise2(p * 2.3 + 4.0) * 0.30 + noise2(p * 5.1 + 9.0) * 0.15;
			float toward = noise2(p + to_sun.xz * 0.45) * 0.62 + noise2(p * 2.3 + 4.0 + to_sun.xz) * 0.38;
			float body = smoothstep(0.55, 0.62, cloud) * smoothstep(0.10, 0.26, height);
			vec3 lit = mix(vec3(0.52, 0.52, 0.60), vec3(0.90, 0.83, 0.75), smoothstep(-0.06, 0.10, cloud - toward + 0.03));
			color = mix(color, lit, body * 0.88);
		}
	}
	color += vec3(1.0, 0.74, 0.44) * (pow(sunward, 5.0) * 0.16 + pow(sunward, 50.0) * 0.28 + smoothstep(0.9990, 0.9994, sunward));
	// Night: a deep blue dome with stars, and no sunward glare.
	vec3 night_dome = mix(vec3(0.20, 0.25, 0.38), vec3(0.030, 0.055, 0.130), smoothstep(0.0, 0.55, height));
	color = mix(color, night_dome, night);
	// Sunset and sunrise: a soft orange band hugging the horizon on the sun's
	// side, wide where the sun kisses the edge of the world. Applied after the
	// night mix so the afterglow survives into early dark.
	float band = (1.0 - smoothstep(0.0, 0.30, height)) * pow(sunward, 2.0);
	color += vec3(1.0, 0.42, 0.16) * band * dusk * 0.55 * (1.0 - night * 0.65);
	color += vec3(1.0, 0.55, 0.24) * pow(sunward, 5.0) * dusk * 0.22 * (1.0 - night * 0.65);
	// The moon: a pale soft-edged disc with a wide faint halo, only while it
	// rides above the horizon. Opposite the sun, so the two never share sky.
	float moonward = max(dot(dir, to_moon), 0.0);
	float moon_vis = clamp(to_moon.y * 5.0, 0.0, 1.0) * night;
	float disc = smoothstep(0.9995, 0.9998, moonward);
	float halo = pow(moonward, 220.0) * 0.16 + pow(moonward, 24.0) * 0.045;
	color += (vec3(0.85, 0.90, 1.0) * disc * 1.35 + vec3(0.45, 0.55, 0.80) * halo) * moon_vis * smoothstep(-0.02, 0.15, dir.y);
	vec2 star_uv = vec2(atan(dir.z, dir.x) * 160.0, asin(clamp(dir.y, -1.0, 1.0)) * 160.0);
	float star = step(0.992, hash21(floor(star_uv))) * (1.0 - smoothstep(0.02, 0.22, length(fract(star_uv) - 0.5)));
	color += vec3(0.55, 0.62, 0.82) * star * smoothstep(0.08, 0.3, height) * night;
	COLOR = color;
}

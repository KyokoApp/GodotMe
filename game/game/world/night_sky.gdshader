shader_type sky;

// A soft twilight horizon, moon halo and faint stars above the island.
float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
void sky() {
	vec3 dir = normalize(EYEDIR);
	float height = clamp(dir.y, 0.0, 1.0);
	vec3 horizon = vec3(0.21, 0.27, 0.39);
	vec3 zenith = vec3(0.035, 0.065, 0.14);
	vec3 color = mix(horizon, zenith, smoothstep(0.0, 0.7, height));
	color += vec3(0.07, 0.045, 0.08) * exp(-height * 12.0);
	vec3 moon_dir = normalize(vec3(-0.38, 0.44, -0.81));
	float moon_angle = dot(dir, moon_dir);
	float halo = pow(max(moon_angle, 0.0), 42.0) * 0.18;
	float disc = smoothstep(0.9980, 0.9988, moon_angle);
	color += vec3(0.42, 0.52, 0.75) * halo;
	color = mix(color, vec3(0.85, 0.89, 0.97), disc * 0.9);
	vec2 star_uv = vec2(atan(dir.z, dir.x) * 160.0, asin(clamp(dir.y, -1.0, 1.0)) * 160.0);
	vec2 star_cell = floor(star_uv);
	float star = step(0.992, hash21(star_cell)) * (1.0 - smoothstep(0.02, 0.22, length(fract(star_uv) - 0.5)));
	color += vec3(0.45, 0.55, 0.75) * star * smoothstep(0.08, 0.3, height);
	COLOR = color;
}

shader_type spatial;
// The wagon's inside. Its light is part of the paint (tools/build_railway.py).
// Soft cream wood, warmer and lighter up high, with a gentle mottle instead of
// hard bands of colour, so the cabin reads as one cosy room.
render_mode cull_disabled, unshaded;
varying vec3 own;

void vertex() { own = VERTEX; }

void fragment() {
	vec3 base = pow(COLOR.rgb, vec3(1.75)) * vec3(1.05, 1.0, 0.94);
	vec3 cream = vec3(0.96, 0.87, 0.76);
	base = mix(base, base * 0.55 + cream * 0.45, 0.50);
	float mottle = 0.5 + 0.25 * sin(own.x * 3.1 + own.z * 1.3) + 0.25 * sin(own.y * 5.7 - own.z * 2.2);
	float up = smoothstep(0.6, 2.4, own.y);
	base *= mix(0.95, 1.05, mottle) * mix(0.96, 1.05, up);
	float lum = dot(base, vec3(0.30, 0.59, 0.11));
	ALBEDO = mix(vec3(lum), base, 0.74);
}

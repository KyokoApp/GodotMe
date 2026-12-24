shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// One piece of a torn ice line. INSTANCE_CUSTOM: age 0..1, bow of the arc in
// strip widths, distance already travelled, 1 = first piece + 2 = last piece.
varying flat vec4 mark;
varying float along;

float hash11(float p) { return fract(sin(p * 91.345) * 47453.5453); }

float noise(float p) {
	float f = fract(p);
	return mix(hash11(floor(p)), hash11(floor(p) + 1.0), f * f * (3.0 - 2.0 * f));
}

void vertex() {
	mark = INSTANCE_CUSTOM;
	along = mark.z + UV.x * length(MODEL_MATRIX[0].xyz);
	VERTEX.z += mark.y * 4.0 * UV.x * (1.0 - UV.x);
}

void fragment() {
	float y = UV.y * 2.0 - 1.0;
	float first = step(0.5, mod(mark.w + 0.01, 2.0));
	float last = step(1.5, mark.w);
	float taper = mix(1.0, smoothstep(0.0, 0.45, UV.x), first) * mix(1.0, smoothstep(1.0, 0.45, UV.x), last);
	// Jagged main cut with two broken hairlines beside it.
	float wander = (noise(along * 11.0) - 0.5) * 0.34;
	float thick = mix(0.10, 0.26, noise(along * 17.0 + 5.0)) * (0.35 + 0.65 * taper);
	float cut = smoothstep(thick, thick * 0.35, abs(y - wander));
	float left = smoothstep(0.09, 0.02, abs(y - 0.52 - (noise(along * 8.0 + 31.0) - 0.5) * 0.3)) * step(0.52, noise(along * 5.0 + 60.0));
	float right = smoothstep(0.09, 0.02, abs(y + 0.50 - (noise(along * 9.0 + 77.0) - 0.5) * 0.3)) * step(0.55, noise(along * 6.0 + 90.0));
	float hair = max(left, right) * 0.75;
	float frost = pow(max(0.0, 1.0 - abs(y)), 1.6) * (0.22 + 0.22 * noise(along * 30.0 + y * 6.0));
	float fresh = exp(-mark.x * 7.0);
	float shape = max(max(cut, hair), frost);
	ALBEDO = mix(vec3(0.14, 0.58, 1.0), vec3(0.86, 0.98, 1.0), clamp(cut + hair * 0.6 + fresh * 0.4, 0.0, 1.0));
	ALPHA = clamp(shape, 0.0, 1.0) * taper * (1.0 - smoothstep(0.25, 1.0, mark.x));
}

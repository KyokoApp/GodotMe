shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never;
uniform float visibility : hint_range(0.0, 1.0) = 1.0;
void fragment() {
	float grad = 0.5 + 0.5 * sin(UV.y * 4.3 + TIME * 0.72);
	vec3 aqua = vec3(0.10, 0.92, 0.92);
	vec3 violet = vec3(0.48, 0.28, 1.0);
	vec3 color = mix(aqua, violet, smoothstep(0.0, 1.0, grad));
	float line = 0.82 + 0.18 * sin(UV.y * 90.0 - TIME * 3.0);
	float fresnel = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.8);
	ALBEDO = color * line;
	EMISSION = color * (0.7 + fresnel * 1.0);
	ALPHA = visibility * (0.32 + 0.32 * fresnel);
}

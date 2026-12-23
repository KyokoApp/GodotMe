shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled, fog_disabled;
// Finisher crystals. COLOR.r delays each crystal, COLOR.g is its facet tone.
uniform float progress = 1.0;
varying float height;

float hash21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	float t = clamp((progress - COLOR.r * 0.16) / 0.12, 0.0, 1.0);
	float grow = t * (1.0 + 0.35 * sin(t * PI));
	float sink = smoothstep(0.62, 1.0, progress);
	height = UV.y;
	VERTEX *= vec3(mix(0.3, 1.0, t) * (1.0 - sink * 0.6), grow * (1.0 - sink), mix(0.3, 1.0, t) * (1.0 - sink * 0.6));
}

void fragment() {
	if (hash21(floor(FRAGCOORD.xy * 0.5)) < smoothstep(0.55, 0.95, progress)) discard;
	vec3 ice = mix(vec3(0.05, 0.42, 0.90), vec3(0.50, 0.94, 1.0), COLOR.g);
	ALBEDO = mix(ice, vec3(1.0), smoothstep(0.35, 1.0, height) * 0.85);
}

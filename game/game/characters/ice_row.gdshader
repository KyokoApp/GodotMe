shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// Clusters of crystals that break out of the ground one after another. Each
// instance knows its own delay and a random number (INSTANCE_CUSTOM.xy).
// UV: across a facet and up the crystal, UV2.x: tone of the facet.
uniform float age = 9.0;
const float STAND = 0.75;
const float FALL = 0.45;
varying float since;
varying float gone;

float hash21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	float dice = INSTANCE_CUSTOM.y;
	since = age - INSTANCE_CUSTOM.x;
	float t = clamp(since / 0.13, 0.0, 1.0);
	// Overshoots a little and swings back, as something driven up by force.
	float grow = t * (1.0 + 0.32 * sin(t * PI)) + 0.05 * exp(-since * 9.0) * sin(since * 42.0) * step(0.13, since);
	gone = clamp((since - STAND - dice * 0.2) / FALL, 0.0, 1.0);
	float ease = gone * gone;
	VERTEX *= vec3(mix(0.35, 1.0, t) * (1.0 - ease * 0.35), max(grow * (1.0 - ease * 0.85), 0.0), mix(0.35, 1.0, t) * (1.0 - ease * 0.35));
	if (since <= 0.0 || gone >= 1.0) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	if (hash21(floor(FRAGCOORD.xy * 0.5)) < smoothstep(0.45, 1.0, gone)) discard;
	float height = UV.y;
	float ridge = smoothstep(0.72, 1.0, abs(UV.x * 2.0 - 1.0));
	vec3 ice = mix(vec3(0.05, 0.34, 0.84), vec3(0.56, 0.92, 1.0), clamp(UV2.x * 0.75 + height * 0.30, 0.0, 1.0));
	ice = mix(ice, vec3(0.90, 1.0, 1.0), max(ridge * 0.65, smoothstep(0.75, 1.0, height) * 0.8));
	float vein = smoothstep(0.10, 0.0, abs(UV.x - 0.30 - height * 0.25)) * smoothstep(0.95, 0.4, height);
	ice = mix(ice, vec3(0.70, 0.96, 1.0), vein * 0.45);
	ice *= mix(0.72, 1.0, smoothstep(0.0, 0.30, height));
	ALBEDO = mix(ice, vec3(1.0), 0.85 * (1.0 - smoothstep(0.05, 0.26, since)));
}

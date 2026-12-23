shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// Crystals that shoot up, stand, and then break into tumbling pieces.
// See SwordVfx._spike_mesh() for what COLOR, UV and UV2 hold.
uniform float progress = 1.0;
const float SHATTER_AT = 0.56;
varying float broken;

float hash21(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void vertex() {
	float t = clamp((progress - COLOR.r * 0.07) / 0.07, 0.0, 1.0);
	float grow = t * (1.0 + 0.30 * sin(t * PI));
	float wide = mix(0.3, 1.0, t);
	float b = clamp((progress - SHATTER_AT) / (1.0 - SHATTER_AT), 0.0, 1.0);
	broken = b;
	float dice = COLOR.a;
	vec3 centre = vec3(UV2.x, COLOR.b, UV2.y);
	vec3 local = (VERTEX - centre) * (1.0 - smoothstep(0.0, 0.95, b));
	float turn = b * mix(-7.0, 7.0, fract(dice * 7.3));
	float c = cos(turn);
	float s = sin(turn);
	local.xy = mat2(vec2(c, s), vec2(-s, c)) * local.xy;
	local.yz = mat2(vec2(c, s), vec2(-s, c)) * local.yz;
	vec2 way = normalize(centre.xz + vec2(0.001));
	centre.xz += way * b * mix(0.25, 1.1, dice);
	centre.y = max(0.03, centre.y + b * mix(0.4, 1.7, fract(dice * 3.7)) - b * b * 2.0);
	VERTEX = (centre + local) * vec3(wide, grow, wide);
}

void fragment() {
	if (hash21(floor(FRAGCOORD.xy * 0.5)) < smoothstep(0.70, 1.0, broken)) discard;
	float height = UV.y;
	// Dark blue glass inside, bright ridges between the facets, a white tip.
	float ridge = smoothstep(0.70, 1.0, abs(UV.x * 2.0 - 1.0));
	vec3 deep = vec3(0.05, 0.36, 0.86);
	vec3 pale = vec3(0.56, 0.92, 1.0);
	vec3 ice = mix(deep, pale, clamp(COLOR.g * 0.75 + height * 0.30, 0.0, 1.0));
	ice = mix(ice, vec3(0.90, 1.0, 1.0), max(ridge * 0.70, smoothstep(0.72, 1.0, height) * 0.8));
	// A pale vein inside each facet, as light runs through clear ice.
	float vein = smoothstep(0.10, 0.0, abs(UV.x - 0.30 - height * 0.25)) * smoothstep(0.95, 0.4, height);
	ice = mix(ice, vec3(0.70, 0.96, 1.0), vein * 0.45);
	ice *= mix(0.72, 1.0, smoothstep(0.0, 0.35, height));
	float birth = 1.0 - smoothstep(0.06, 0.24, progress);
	float crack = smoothstep(0.0, 0.03, broken) * (1.0 - smoothstep(0.05, 0.25, broken));
	ALBEDO = mix(ice, vec3(1.0), clamp(birth * 0.75 + crack * 0.30, 0.0, 1.0));
}

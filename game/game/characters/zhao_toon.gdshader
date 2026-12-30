shader_type spatial;
// Three hard light steps for Zhao and her sword. The shadow step is painted in
// the base pass, so it keeps its colour whatever the island's ambient light is.
render_mode cull_disabled, ambient_light_disabled, specular_disabled;

uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap;
uniform vec4 albedo_tint : source_color = vec4(1.0);
// Neutral warm shadow keeps the Dust Bunny cream/pink/white palette faithful
// (a blue shadow tone cast a greenish/grey tint over the warm cloth accents).
uniform vec3 shadow_tone = vec3(0.52, 0.49, 0.53);
uniform float mid_gain = 1.00;
uniform float lit_gain = 1.40;
uniform float mid_edge = -0.12;
uniform float lit_edge = 0.42;
uniform float saturation = 1.0;
uniform float rim_gain = 0.30;
uniform float rim_light = 0.0; // Thin warm edge, whatever the cloth's own colour.

uniform vec3 glow = vec3(0.0); // The heated blade of the charge attack.
uniform float emission_lift = 0.0; // Raises near-black areas so dark hair/cloth stays readable at night.

void fragment() {
	vec3 color = texture(albedo_tex, UV).rgb * albedo_tint.rgb;
	float grey = dot(color, vec3(0.30, 0.59, 0.11));
	color = max(mix(vec3(grey), color, saturation), vec3(0.0));
	float heat = max(glow.r, max(glow.g, glow.b));
	ALBEDO = color * (1.0 - heat * 0.7);
	EMISSION = color * shadow_tone + glow * (0.75 + 0.5 * grey) + heat * heat * vec3(0.0, 0.16, 0.02);
	EMISSION += vec3(0.85, 0.88, 1.0) * emission_lift * 0.16 * (1.0 - grey);
	// The black outfit in the Dust Bunny diffuse is near zero; a small warm
	// floor keeps its silhouette readable at night without turning it grey.
	EMISSION += vec3(0.040, 0.036, 0.040) * (1.0 - grey);
	ROUGHNESS = 1.0;
}

void light() {
	// LIGHT_COLOR already carries energy * PI.
	vec3 power = LIGHT_COLOR / PI;
	// Keep only part of the moon's blue, so whites stay white and never clip.
	power = mix(vec3(dot(power, vec3(0.30, 0.59, 0.11))), power, 0.75);
	float facing = dot(NORMAL, LIGHT);
	if (LIGHT_IS_DIRECTIONAL) {
		float open = smoothstep(0.40, 0.60, ATTENUATION);
		float mid = smoothstep(mid_edge - 0.02, mid_edge + 0.02, facing);
		float lit = smoothstep(lit_edge - 0.02, lit_edge + 0.02, facing) * open;
		float edge = 1.0 - max(dot(NORMAL, VIEW), 0.0);
		float rim = smoothstep(0.66, 0.70, edge) * step(0.0, facing) * open * (1.0 - lit);
		DIFFUSE_LIGHT += power * (mid * mix(0.35, 1.0, open) * mid_gain + lit * lit_gain + rim * rim_gain);
		float thin = smoothstep(0.74, 0.80, edge) * smoothstep(-0.35, 0.05, facing) * mix(0.35, 1.0, open);
		DIFFUSE_LIGHT += LIGHT_COLOR / PI * thin * rim_light / max(ALBEDO, vec3(0.12));
	} else {
		DIFFUSE_LIGHT += power * smoothstep(0.10, 0.14, facing * ATTENUATION) * ATTENUATION * 0.5;
	}
}

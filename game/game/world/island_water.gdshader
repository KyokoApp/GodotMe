shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
#include "res://game/world/ground_color.gdshaderinc"
#include "res://game/world/shore.gdshaderinc"
// The same outline as Diorama.lake_distance().
uniform vec4 lake = vec4(3.4, -21.6, 16.4, 9.2);
uniform vec3 horizon : source_color = vec3(0.8, 0.9, 0.95);
uniform vec3 to_sun = vec3(0.367, 0.755, 0.544);
varying vec3 at;

void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = at.xz;
	vec2 bank;
	float sea = sea_distance(p, bank);
	vec2 l = (p - lake.xy) / lake.zw;
	float k = length(l);
	float pond = -(k - 1.0) * k / max(length(l / lake.zw), 0.0001);
	float off_shore = max(sea, pond); // Metres from the nearest waterline.
	float away = distance(at, CAMERA_POSITION_WORLD);
	float swell = sin(dot(p, vec2(0.17, 0.065)) - TIME * 0.58) * 0.48 + sin(dot(p, vec2(-0.08, 0.21)) - TIME * 0.42) * 0.32 + sin(dot(p, vec2(0.31, -0.16)) - TIME * 0.72) * 0.20;
	float a = noise2(p * 0.95 + vec2(TIME * 0.50, TIME * 0.22));
	float b = noise2(p * 1.35 - vec2(TIME * 0.31, TIME * 0.47) + 5.0);

	// Sand showing through, turquoise, then deep blue.
	float depth = off_shore + swell * 0.5;
	vec3 color = mix(vec3(0.33, 0.50, 0.42), vec3(0.085, 0.40, 0.43), smoothstep(0.0, 3.2, depth));
	color = mix(color, vec3(0.022, 0.155, 0.31), smoothstep(2.5, 17.0, depth));
	color *= 0.90 + 0.10 * swell + 0.22 * (a + b - 1.0);

	// Flatter views see more sky in it, and the sun breaks up on the ripples.
	vec3 view = (CAMERA_POSITION_WORLD - at) / away;
	color = mix(color, vec3(0.27, 0.50, 0.68), pow(1.0 - clamp(view.y, 0.0, 1.0), 6.0) * 0.45);
	vec3 ripple = normalize(vec3((a - 0.5) * 0.75, 1.0, (b - 0.5) * 0.75));
	float shine = max(dot(reflect(-view, ripple), normalize(vec3(to_sun.x, 0.24, to_sun.z))), 0.0);
	float glint = smoothstep(0.965, 0.990, shine) * (1.0 - 0.5 * smoothstep(60.0, 150.0, away));

	float foam = 0.0;
	if (sea < pond) {
		// The lake only laps at its bank.
		float edge = 0.50 + 0.28 * sin(TIME * 0.8 + swell * 3.0 + p.x * 0.2) + (a - 0.5) * 0.7;
		foam = 1.0 - smoothstep(edge, edge + 0.22, abs(off_shore - 0.2));
		foam = max(foam, 0.55 * (1.0 - smoothstep(0.06, 0.24, abs(off_shore - 2.0 - swell * 0.7 - (b - 0.5) * 1.2))));
	} else if (sea < 6.0) {
		// The sea's waves; the sand shows the part that runs up on it.
		vec4 run = surf(bank);
		float torn = noise2(p * 3.1 + TIME * 0.12);
		foam = surf_foam(sea + run.x, torn, away);
		float crest = sea - run.z + (b - 0.5) * 0.7;
		float wide = 0.10 + 0.22 * run.w;
		foam = max(foam, run.w * smoothstep(0.30, 0.60, a * 0.5 + torn * 0.5) * (1.0 - smoothstep(wide * 0.4, wide + away * 0.003, abs(crest))));
	}
	color = mix(color, vec3(0.80, 0.88, 0.90), foam * 0.8);

	// It dissolves into the sky's haze before the view ends, so no hard edge is left.
	float haze = smoothstep(55.0, 168.0, away);
	ALBEDO = color * (1.0 - haze);
	EMISSION = vec3(1.0, 0.93, 0.78) * glint * 0.75 * (1.0 - haze) + horizon * haze;
	ROUGHNESS = 1.0;
}

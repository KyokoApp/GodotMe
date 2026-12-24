shader_type spatial;
// Foam and ripples cut by the train, on a ribbon that follows the line behind its
// nose. UV is metres across and metres behind; COLOR.r is speed times open water.
// The foam's grain stays where it is in the sea while the train moves on.
render_mode cull_disabled, diffuse_lambert, specular_disabled, depth_draw_never, shadows_disabled;
#include "res://game/world/ground_color.gdshaderinc"
varying vec3 place;

void vertex() { place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

float crest(float x, float at, float wide) { return 1.0 - smoothstep(wide * 0.25, wide, abs(x - at)); }

void fragment() {
	float x = abs(UV.x);
	float b = max(UV.y, 0.0);
	float torn = noise2(place.xz * 2.7 + TIME * 0.25);
	float fine = noise2(place.xz * 6.1 - TIME * 0.4);
	float shake = (noise2(place.xz * 0.9 + TIME * 0.3) - 0.5) * 0.9;
	float old = smoothstep(46.0, 8.0, UV.y); // Fades towards the end of the ribbon,
	float fresh = smoothstep(-1.0, 2.5, UV.y); // and starts under the nose.
	// Arms that open behind the nose, each followed by lower ones.
	float reach = 1.5 + b * 0.21;
	float arm = crest(x + shake, reach, 0.34 + b * 0.010) * smoothstep(0.24, 0.62, torn * 0.6 + fine * 0.4);
	float second = crest(x + shake, reach - 1.35, 0.30) * smoothstep(0.42, 0.72, torn) * smoothstep(5.0, 11.0, b);
	float third = crest(x + shake, reach - 2.6, 0.30) * smoothstep(0.50, 0.78, fine) * smoothstep(11.0, 18.0, b);
	// White water churned up between the piles.
	float churn = (1.0 - smoothstep(0.9, 2.3 + b * 0.02, x + shake * 0.5)) * smoothstep(0.40, 0.68, torn * 0.55 + fine * 0.45) * smoothstep(40.0, 12.0, b);
	float foam = clamp(arm * 0.95 + second * 0.6 + third * 0.4 + churn * 0.75, 0.0, 1.0);
	// Between the crests the water is ruffled: slopes lighter and darker in turn.
	float swell = sin((x - reach) * 4.6 + shake * 2.0) * (1.0 - smoothstep(reach, reach + 0.8, x)) * smoothstep(0.0, 1.5, x);
	float ruffle = swell * 0.22 * (1.0 - foam);
	vec3 color = mix(ruffle > 0.0 ? vec3(0.36, 0.47, 0.50) : vec3(0.025, 0.085, 0.140), vec3(0.88, 0.87, 0.84), foam);
	ALBEDO = color;
	float edge = 1.0 - smoothstep(8.6, 10.0, x);
	ALPHA = clamp(foam * 0.86 + abs(ruffle), 0.0, 1.0) * COLOR.r * old * fresh * edge * (1.0 - sea_haze(length(VERTEX)));
	ROUGHNESS = 1.0;
}

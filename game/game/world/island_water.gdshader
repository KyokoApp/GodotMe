shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
#include "res://game/world/ground_color.gdshaderinc"
#include "res://game/world/shore.gdshaderinc"
// The same outline as Diorama.lake_distance().
uniform vec4 lake = vec4(3.4, -21.6, 16.4, 9.2);
// The far island, everything north of the middle of the sea.
uniform vec2 far_at = vec2(62.65, -300.0);
uniform vec2 far_half = vec2(90.0, 54.0);
uniform float far_corner = 42.0;
uniform vec3 horizon : source_color = vec3(0.8, 0.9, 0.95);
uniform vec3 to_sun = vec3(0.367, 0.755, 0.544);
uniform float night = 0.0; // 0 day, 1 night; the weather sets it.
varying vec3 at;

void vertex() { at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = at.xz;
	vec2 bank;
	bool north = p.y < -88.0;
	float sea = outline(north ? p - far_at : p, north ? far_half : beach_half, north ? far_corner : beach_corner, bank);
	vec2 l = (p - lake.xy) / lake.zw;
	float k = length(l);
	float pond = -(k - 1.0) * k / max(length(l / lake.zw), 0.0001);
	// The west waterway cut, far sea to far sea.
	vec2 ca = vec2(-166.9, -76.9);
	vec2 cb = vec2(-30.1, 76.9);
	vec2 pa = p - ca;
	vec2 ba = cb - ca;
	float ch = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	float canal_d = length(pa - ba * ch) - 3.4;
	float canal = -canal_d;
	float off_shore = max(max(sea, pond), canal); // Metres from the nearest waterline.
	float away = distance(at, CAMERA_POSITION_WORLD);
	float swell = water_swell(p);
	vec2 chop = water_chop(p);
	float a = chop.x;
	float b = chop.y;

	vec3 view = (CAMERA_POSITION_WORLD - at) / away;
	vec3 color = water_color(off_shore, swell, chop, view.y);
	// The sun breaks up on the ripples.
	vec3 ripple = normalize(vec3((a - 0.5) * 0.75, 1.0, (b - 0.5) * 0.75));
	float shine = max(dot(reflect(-view, ripple), normalize(vec3(to_sun.x, 0.24, to_sun.z))), 0.0);
	float glint = smoothstep(0.965, 0.990, shine) * (1.0 - 0.5 * smoothstep(60.0, 150.0, away));

	float foam = 0.0;
	if (sea < pond) {
		// The lake only laps at its bank.
		float edge = 0.50 + 0.28 * sin(TIME * 0.8 + swell * 3.0 + p.x * 0.2) + (a - 0.5) * 0.7;
		foam = 1.0 - smoothstep(edge, edge + 0.22, abs(off_shore - 0.2));
		foam = max(foam, 0.55 * (1.0 - smoothstep(0.06, 0.24, abs(off_shore - 2.0 - swell * 0.7 - (b - 0.5) * 1.2))));
	} else if (sea < 9.0) {
		// The sea's waves; the sand shows the part that runs up on it.
		vec4 run = surf(bank);
		float torn = noise2(p * 3.1 + TIME * 0.12);
		foam = surf_foam(sea + run.x, torn, away);
		float crest = sea - run.z + (b - 0.5) * 0.7;
		float wide = 0.10 + 0.22 * run.w;
		foam = max(foam, run.w * smoothstep(0.0, 0.7, sea) * smoothstep(0.30, 0.60, a * 0.5 + torn * 0.5) * (1.0 - smoothstep(wide * 0.4, wide + away * 0.003, abs(crest))));
	}
	color = mix(color, vec3(0.86, 0.85, 0.82), foam * 0.8);

	// It dissolves into the sky's haze before the view ends, so no hard edge is left.
	float haze = sea_haze(away);
	vec3 tone = color * (1.0 - haze);
	// Moonlit at night: bluer and a little lifted, never black.
	tone = mix(tone, tone * vec3(0.62, 0.84, 1.30) + vec3(0.012, 0.030, 0.060), night * 0.85 * (1.0 - haze));
	// The wet sand at the waterline renders darker than the sea at night;
	// darken the first metres to meet it, so no ruled edge shows.
	tone *= mix(vec3(1.0), mix(vec3(1.0, 0.70, 0.77), vec3(1.0), smoothstep(0.5, 3.0, off_shore)), night);
	ALBEDO = tone;
	EMISSION = vec3(1.0, 0.84, 0.60) * glint * 0.62 * (1.0 - haze) + horizon * haze;
	ROUGHNESS = 1.0;
}

// Shade on open water stays a soft tone; as on land it would lie there as a black slab.
void light() {
	float lit = LIGHT_IS_DIRECTIONAL ? mix(0.62, 1.0, ATTENUATION) : ATTENUATION;
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * lit * LIGHT_COLOR / PI;
}

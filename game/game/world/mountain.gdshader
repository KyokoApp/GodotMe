shader_type spatial;
// The twin peaks: their own pictures, toned to the islands. Their grass becomes
// the meadow's green and the lowest slopes melt into the ground around them.
render_mode cull_back, diffuse_lambert, specular_disabled;
#include "res://game/world/ground_color.gdshaderinc"
uniform sampler2D picture : source_color, filter_linear_mipmap, repeat_enable;
uniform vec3 tint = vec3(1.0);
uniform vec3 to_sun = vec3(0.367, 0.755, 0.544);
uniform bool painted = false; // The far version: colour (its root) and green share per corner.
uniform float meadow = 0.0; // 1 replaces the picture's green by the meadow's.
varying vec3 place;
varying float sky_side;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	sky_side = NORMAL.y;
}

void fragment() {
	vec3 raw = painted ? COLOR.rgb * COLOR.rgb : texture(picture, UV).rgb;
	float grey = dot(raw, vec3(0.30, 0.59, 0.11));
	float broad = noise2(place.xz * 0.06);
	float medium = noise2(place.xz * 0.35 + place.y * 0.2);
	vec3 color = calm(raw * tint);
	vec3 green = grass_color(broad, medium);
	// COLOR marks the corners rock shares with grass; the green frays out from there.
	float fringe = smoothstep(0.42, 0.72, (painted ? COLOR.a : COLOR.r) + (medium - 0.5) * 0.7);
	color = mix(color, green * mix(0.75, 1.30, smoothstep(0.05, 0.45, grey)), max(meadow, fringe));
	// The foot takes the colour of the grass it stands in.
	float foot = 1.0 - smoothstep(0.7, 3.6, place.y + (medium - 0.5) * 3.0);
	color = mix(color, green, foot * smoothstep(0.25, 0.65, sky_side) * 0.92);
	color *= mix(vec3(0.90, 0.92, 0.98), vec3(1.0), smoothstep(0.2, 2.2, place.y));
	// The low sun leaves one side to the sky alone; keep it readable.
	ALBEDO = color * mix(1.35, 1.0, smoothstep(-0.2, 0.5, dot(NORMAL, (VIEW_MATRIX * vec4(to_sun, 0.0)).xyz)));
	ROUGHNESS = 1.0;
}

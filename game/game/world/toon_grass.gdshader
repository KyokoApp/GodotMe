shader_type spatial;
// Stylized grass blades. The blade shape, gusts, colour climb and stepped light
// follow "Toon Grass (Free)" by Francisco Cidade (fcidade.itch.io, CC0). Fitted
// to this island for phones: blades sit in ready-made patches (Grass.gd) instead
// of one instance each, the noise comes from the small shared texture, and the
// painted ground mask keeps them off the path, the sand and the fight areas.
render_mode cull_disabled, ambient_light_disabled, specular_disabled, world_vertex_coords;
#include "res://game/world/ground_color.gdshaderinc"
uniform vec3 arena = vec3(0.0, 0.0, 1.0); // Centre x, centre z, radius.
uniform vec2 home = vec2(0.0); // The teleport disc stays clear.
uniform vec4 house_clear = vec4(0.0, 0.0, -1.0, -1.0); // House centre x,z + half-size; a negative half disables.
uniform vec4 shop_clear = vec4(0.0, 0.0, -1.0, -1.0); // Shop centre x,z + half-size; a negative half disables.
uniform vec4 dock_clear = vec4(0.0, 0.0, -1.0, -1.0); // Harbour deck centre x,z + half-size; a negative half disables.
uniform vec4 station_clear = vec4(0.0, 0.0, -1.0, -1.0); // Station yard centre x,z + half-size; a negative half disables.
uniform float reach = 26.0; // No blade beyond this many metres.
uniform float thinning = 1.6; // How fast they get sparser on the way there.
uniform float blade_height = 0.40;
uniform float blade_width = 0.062;
uniform float blade_curve = 0.38;
uniform vec4 shadow_color : source_color = vec4(0.62, 0.66, 0.80, 1.0);
uniform vec3 gust_color = vec3(0.36, 0.39, 0.22);
uniform vec2 wind = vec2(0.866, 0.5);
uniform vec3 player = vec3(0.0, -1000.0, 0.0); // Where she stands; the blades give way.
uniform float player_speed = 0.0; // 0 standing still, 1 running.
uniform sampler2D height_tex; // Ground heights over the meadow, 16-bit in RG.
uniform vec4 height_rect = vec4(0.0, 0.0, 1.0, 1.0); // Origin x,z and 1/size.
uniform vec2 height_range = vec2(0.0, 1.0); // Height the packed codes span.
uniform float height_on = 0.0; // 1: plant each root on the sampled ground.
varying vec3 v_color;
varying float v_t;

// VERTEX is the blade's root; UV.x its side (-1, 1), narrowed to 0 at the tip,
// UV.y the height share. COLOR: rank (which blades go first), height, tone, turn.
void vertex() {
	vec2 root = VERTEX.xz;
	vec4 tint4 = clamp(COLOR, 0.0, 1.0);
	float t = UV.y;
	vec3 to_eye = CAMERA_POSITION_WORLD - VERTEX;
	float away = length(to_eye);
	vec4 zones = textureLod(ground_mask, (root - island_at) / world_size + 0.5, 2.0);
	float grow = clamp((reach * (1.0 - pow(tint4.r, 1.0 / thinning)) - away) * 0.22, 0.0, 1.0);
	// Shorter and shorter toward the path, a few blades into its edge.
	grow *= (1.0 - smoothstep(0.10, 0.40, zones.r)) * (1.0 - smoothstep(0.12, 0.34 + tint4.b * 0.34, zones.g));
	grow *= smoothstep(1.7, 2.3, distance(root - island_at, home));
	grow *= smoothstep(0.55, 0.85, zones.a) * smoothstep(0.0, 0.7, distance(root - island_at, arena.xy) - arena.z - 0.1);
	// Blades rooted under the house floor and walls never grow; every blade
	// outside the walls is untouched, patch by patch and blade by blade.
	float in_house = (1.0 - step(house_clear.z, abs(root.x - house_clear.x))) * (1.0 - step(house_clear.w, abs(root.y - house_clear.y)));
	grow *= 1.0 - in_house;
	float in_shop = (1.0 - step(shop_clear.z, abs(root.x - shop_clear.x))) * (1.0 - step(shop_clear.w, abs(root.y - shop_clear.y)));
	grow *= 1.0 - in_shop;
	float in_dock = (1.0 - step(dock_clear.z, abs(root.x - dock_clear.x))) * (1.0 - step(dock_clear.w, abs(root.y - dock_clear.y)));
	grow *= 1.0 - in_dock;
	// No blade roots in the station yard: the wooden deck stands over the
	// meadow mask there, and the height texture would plant them on the planks.
	float in_station = (1.0 - step(station_clear.z, abs(root.x - station_clear.x))) * (1.0 - step(station_clear.w, abs(root.y - station_clear.y)));
	grow *= 1.0 - in_station;
	float broad = noise2(root * 0.06);
	float medium = noise2(root * 0.35);
	float gust = smoothstep(0.42, 0.80, noise2((root - wind * TIME * 3.6) * 0.11));

	// Clumps stand taller, and blades far away get wider as they get fewer.
	float height = blade_height * mix(0.55, 1.30, tint4.g) * mix(0.70, 1.35, medium) * grow;
	float width = blade_width * mix(0.8, 1.25, tint4.b) * grow * (1.0 + away * 0.085);
	float turn = tint4.a * TAU;
	vec2 side = vec2(cos(turn), sin(turn));
	vec2 facing = vec2(side.y, -side.x);
	// Half a turn toward the camera, so no blade vanishes into a line.
	vec2 across = normalize(vec2(-to_eye.z, to_eye.x) + vec2(0.0001));
	across *= dot(across, side) < 0.0 ? -1.0 : 1.0;
	side = normalize(side + across);

	// Breeze: a slow swell across the meadow, a quick flutter on each blade, and gusts.
	float breeze = 0.5 + 0.5 * sin(TIME * 1.1 + dot(root, wind) * 0.22);
	float wave = sin(TIME * 4.6 + tint4.b * TAU + dot(root, wind) * 0.7);
	vec2 lean = facing * blade_curve * mix(0.5, 1.4, tint4.g) + wind * (0.10 + gust * 0.60 + breeze * 0.08) + (wind * 0.6 + side * 0.4) * 0.14 * wave;
	// Passing feet: the blades nearby bow away from her, more when she runs.
	vec2 from_player = root - player.xz;
	float close_by = smoothstep(0.9, 0.05, length(from_player)) * (0.30 + 0.70 * player_speed);
	lean += normalize(from_player + vec2(0.0001)) * close_by * mix(0.45, 0.75, tint4.g);
	float bend = length(lean) + 0.0001;
	// An arc of constant length: a blade leans over without stretching.
	float a = bend * t;
	float along = bend < 0.05 ? t * a * 0.5 : (1.0 - cos(a)) / bend;
	float up = bend < 0.05 ? t : sin(a) / bend;
	vec2 dir = lean / bend;
	VERTEX.xz = root + dir * along * height + side * UV.x * width * 0.5;
	if (height_on > 0.5) {
		// The root stands on the ground under it, whatever the slope, so no
		// blade of the patch hovers or sinks where the patch plane cuts it.
		vec2 huv = clamp((root - height_rect.xy) * height_rect.zw, 0.001, 0.999);
		vec2 pk = texture(height_tex, huv).rg;
		float gh = mix(height_range.x, height_range.y, (pk.r * 65280.0 + pk.g * 255.0) / 65535.0);
		VERTEX.y = gh + up * height - 0.05;
	} else {
		VERTEX.y += up * height - 0.01;
	}
	NORMAL = normalize(vec3(dir.x * 0.25, 1.0, dir.y * 0.25));

	vec3 foot = grass_color(broad, medium);
	vec3 tip = foot * vec3(2.05, 1.85, 1.65) + vec3(0.015, 0.030, 0.010);
	tip = mix(tip, vec3(0.40, 0.37, 0.19), smoothstep(0.55, 0.88, broad) * 0.40);
	vec3 c = mix(foot * 0.76, tip, pow(t, 1.3));
	c *= 0.86 + tint4.b * 0.28;
	c = mix(c, gust_color, gust * 0.34 * t);
	v_color = c * painted_shade(root - island_at, zones.b);
	v_t = t;
}

void fragment() {
	// Both faces share one fake up-normal (abs dot in light()): flipping the
	// back face made blades toggle bright/dark as they turn, which read as black flicker.
	ALBEDO = v_color;
	EMISSION = v_color * shadow_color.rgb * 0.62;
	ROUGHNESS = 1.0;
}

void light() {
	// Two flat steps over the tinted shade, plus a glow against the sun.
	// ATTENUATION is deliberately not in lit: shadow-map texels shimmer as
	// the camera moves, and blades toggled between full light and emission
	// only - the occasional black flicker (HP, 0.5.144). The painted shade
	// in the ground mask already grounds the blades statically. The soft
	// edge keeps the terminator from popping as normals sway in the wind.
	float lit = smoothstep(0.05, 0.38, abs(dot(NORMAL, LIGHT)));
	float behind = max(dot(-VIEW, LIGHT), 0.0);
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * lit * (0.72 + 0.20 * v_t + behind * behind * v_t * 0.5);
}

// # Part of NIMBLUX Lite (Free 3D rain), Copyright (c) 2026 gennai, MIT licence.
// # Copied from github.com/kai777123/godot-4-free-vfx (weather/addons/nimblux_fx).
// # Changed for this game: class_name removed (paths used instead), @icon removed.

// Rain streaks (Lite), anchored to the world. Each element is one drop in a fixed grid cell
// of the world (CELL metres, NX x NZ columns, NY layers). A drop's place comes from its cell,
// so it stays where it fell while the camera and the player move; the grid only follows the
// camera to cover it, and the drops fade out well before the grid's edge (no visible box).
// Changed for this game from the Lite version: world-anchored grid, see the note at the top.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, world_vertex_coords, shadows_disabled, diffuse_lambert_wrap, specular_disabled;

#include "res://addons/nimblux_fx/shaders/nimblux_common.gdshaderinc"

uniform int seed = 1;
uniform vec3 area_center;
uniform vec3 area_size = vec3(30.0, 16.0, 30.0);
const float CELL = 1.25;
const int NX = 23;
const int NZ = 23;
const int NY = 10;
const float WINDOW = 12.5; // Drops fall through this height band, measured from the ground's zero.
const float FADE_NEAR = 7.5; // Metres from the camera where the rain starts to thin.
const float FADE_FAR = 12.0; // Metres from the camera where it is gone (inside the grid's edge).
uniform vec3 offset;
uniform vec3 velocity = vec3(0.0, -12.0, 0.0);
uniform float amount : hint_range(0.0, 1.0) = 1.0;
uniform float size = 0.012;
uniform float size_variation = 0.4;
uniform float speed_variation = 0.25;
uniform float stretch = 0.035;
uniform float time = 0.0;
uniform vec4 color : source_color = vec4(0.8, 0.85, 0.95, 0.35);
uniform float emission = 0.3;
uniform float near_fade = 0.6;
uniform float edge_fade = 0.3;
uniform float pixel_angle = 0.002;

varying vec2 v_uv;
varying float v_alpha;
varying float v_tone;

void vertex() {
	uint idx = uint(VERTEX.x + 0.5);
	int i = int(idx);
	int per_layer = NX * NZ;
	int ix = i % NX;
	int iz = (i / NX) % NZ;
	int iy = i / per_layer;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	ivec2 base = ivec2(floor(area_center.xz / CELL)) - ivec2(NX / 2, NZ / 2);
	ivec2 c = base + ivec2(ix, iz);
	uint key = uint(c.x + 8192) * 16384u + uint(c.y + 8192);
	vec4 r = nimblux_rand4(key ^ (uint(iy) * 2654435761u), uint(seed), 0u);
	vec4 r2 = nimblux_rand4(key ^ (uint(iy) * 2654435761u), uint(seed), 1u);
	v_uv = UV;
	v_alpha = 0.0;
	v_tone = 0.85 + 0.3 * r2.w;
	VERTEX = area_center;
	if (r.w < amount) {
		float sp = 1.0 + (r2.x * 2.0 - 1.0) * speed_variation;
		float layer_y = (float(iy) + r.y) * CELL;
		float py = mod(layer_y + offset.y * sp, WINDOW);
		vec3 p = vec3((float(c.x) + r.x) * CELL, py, (float(c.y) + r.z) * CELL);
		vec3 vel = velocity * sp;

		float fade = 1.0 - smoothstep(FADE_NEAR, FADE_FAR, length(p.xz - cam.xz));
		fade *= smoothstep(0.0, 1.0, py) * (1.0 - smoothstep(WINDOW - 1.0, WINDOW, py));

		vec3 to_cam = cam - p;
		float dist = max(length(to_cam), 0.001);
		vec3 n = to_cam / dist;
		fade *= smoothstep(near_fade, near_fade * 2.5, dist);
		float sz = size * (1.0 + (r2.z * 2.0 - 1.0) * size_variation);
		float w = max(sz, dist * pixel_angle * 1.3);
		v_alpha = fade * clamp(sz / w, 0.0, 1.0);

		float speed = length(vel);
		vec3 dir = speed > 0.0001 ? vel / speed : vec3(0.0, -1.0, 0.0);
		float len = speed * stretch;
		vec3 side = normalize(cross(dir, n) + vec3(1e-5, 0.0, 0.0));
		vec3 tail = p - dir * len;
		VERTEX = mix(tail, p, UV.y) + side * (UV.x - 0.5) * w;
		NORMAL = n;
	}
}

void fragment() {
	float across = 1.0 - abs(v_uv.x * 2.0 - 1.0);
	float a = across * smoothstep(0.0, 0.85, v_uv.y) * (1.0 - smoothstep(0.94, 1.0, v_uv.y));
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	ALBEDO = color.rgb * v_tone;
	EMISSION = color.rgb * v_tone * emission;
	ALPHA = clamp(a * v_alpha * color.a, 0.0, 1.0);
}

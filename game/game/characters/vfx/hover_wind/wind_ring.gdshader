shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

// UV.x follows the circumference; UV.y runs from inner to outer edge.
uniform vec4 wind_color : source_color = vec4(0.57, 0.93, 0.96, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.0;
uniform float noise_scale : hint_range(1.0, 10.0) = 4.2;
uniform float dissolve : hint_range(0.0, 1.0) = 0.37;
uniform float softness : hint_range(0.01, 0.5) = 0.22;
uniform float flow_speed : hint_range(0.0, 1.0) = 0.12;
uniform float wave_height : hint_range(0.0, 0.1) = 0.012;
uniform float ring_phase = 0.0;

float cell_hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float smooth_noise(vec2 p) {
    vec2 cell = floor(p);
    vec2 f = fract(p);
    vec2 blend = f * f * (3.0 - 2.0 * f);
    float a = cell_hash(cell);
    float b = cell_hash(cell + vec2(1.0, 0.0));
    float c = cell_hash(cell + vec2(0.0, 1.0));
    float d = cell_hash(cell + vec2(1.0, 1.0));
    return mix(mix(a, b, blend.x), mix(c, d, blend.x), blend.y);
}
void vertex() {
    float angle = UV.x * 6.2831853;
    VERTEX.y += wave_height * sin(angle * 3.0 + TIME * 1.1 + ring_phase);
}
void fragment() {
    float angle = UV.x * 6.2831853;
    // Sampling on a circle makes the noise seamless at the UV wrap.
    vec2 p = vec2(cos(angle), sin(angle)) * noise_scale;
    p += vec2(UV.y * 1.25 + TIME * flow_speed, ring_phase);
    float noise = smooth_noise(p);
    float broken = smoothstep(dissolve - softness, dissolve + softness, noise);
    float inner_fade = smoothstep(0.0, 0.38, UV.y);
    float outer_fade = 1.0 - smoothstep(0.62, 1.0, UV.y);
    ALBEDO = wind_color.rgb;
    ALPHA = wind_color.a * opacity * inner_fade * outer_fade * broken;
}

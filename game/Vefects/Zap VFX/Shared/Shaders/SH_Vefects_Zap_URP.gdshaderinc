// Vefects - SH_Vefects_Zap_URP (Unity URP, Amplify Shader Editor), Forward pass.
// Lightning bolt colored by a LUT. The green channel of the zap texture is a gradient from the bolt edges to its
// core: an erosion threshold (per particle, animated over lifetime) cuts it with a soft edge to give the opacity,
// and the same gradient, eroded with its own offset / smoothness, picks the color in the LUT (gradient) texture.
// The LUT color tints the vertex color and can optionally be multiplied by the eroded mask.
// Vertex streams (renderer: UV, Custom1.x):
//   TEXCOORD0.xy = UV, TEXCOORD0.z = erosion.
// Vertex color: tint and alpha.
// Render state (blend / cull) is set by the variant .gdshader files that include this one.

group_uniforms Zap;
uniform sampler2D zap_texture : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform ivec3 zap_texture_sampling = ivec3(0, 0, 1);
uniform vec4 zap_texture_st = vec4(1.0, 1.0, 0.0, 0.0);
uniform float emissive_intensity = 1.0;
/** Width of the soft edge of the opacity erosion (green channel of the zap texture). */
uniform float erosion_smoothness = 0.01;
/** Blend between the LUT color (0) and the LUT color multiplied by the eroded mask (1). */
uniform float texture_multiply = 0.0;
group_uniforms;

group_uniforms LUT;
uniform sampler2D lut : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform ivec3 lut_sampling = ivec3(0, 0, 1);
/** LUT coordinate = eroded mask * amplitude + offset (same coordinate on U and V). */
uniform float lut_amplitude = 1.0;
uniform float lut_offset = 0.0;
/** Blend between the LUT erosion (0) and the opacity erosion (1) as the LUT coordinate. */
uniform float lut_erosion = 0.0;
uniform float lut_erosion_offset = 0.0;
uniform float lut_erosion_smoothness = 0.3;
group_uniforms;

#include "res://Vefects/Zap VFX/Shared/Shaders/VFX_Unity_Common.gdshaderinc"

void fragment() {
	float erosion = vfx_tc0.z;
	vec2 zap_uv = vfx_tc0.xy * zap_texture_st.xy + zap_texture_st.zw;
	float gradient = vfx_sample(zap_texture, zap_uv, zap_texture_sampling).g;

	// Opacity mask: the gradient eroded by the per particle threshold.
	float mask = clamp(smoothstep(erosion, erosion + erosion_smoothness, gradient), 0.0, 1.0);

	// LUT coordinate: the gradient eroded with the LUT offset / smoothness, or the opacity mask.
	float lut_threshold = erosion + lut_erosion_offset;
	float lut_mask = smoothstep(lut_threshold, lut_threshold + lut_erosion_smoothness, gradient);
	float lut_coord = mix(lut_mask, mask, lut_erosion) * lut_amplitude + lut_offset;
	vec3 tinted = vfx_sample(lut, vec2(lut_coord), lut_sampling).rgb * vfx_color.rgb;

	vec3 color = mix(tinted, tinted * mask, texture_multiply) * emissive_intensity;
	float alpha = clamp(mask * vfx_color.a, 0.0, 1.0);
	VFX_OUTPUT(color, alpha);
}

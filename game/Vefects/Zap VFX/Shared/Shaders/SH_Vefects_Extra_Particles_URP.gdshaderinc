// Vefects - SH_Vefects_Extra_Particles_URP (Unity URP, Amplify Shader Editor), Forward pass.
// Simple eroded particle: the RGB of the particle texture is cut per channel by an erosion threshold (per particle,
// animated over lifetime) with a soft edge. The eroded red channel is the opacity; the vertex color is optionally
// multiplied by the eroded RGB.
// Vertex streams (renderer: UV, UV2, Custom1.x):
//   TEXCOORD0.xy = UV, TEXCOORD1.z = erosion.
// Vertex color: tint and alpha.
// Render state (blend / cull) is set by the variant .gdshader files that include this one.

uniform sampler2D particle_texture : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform ivec3 particle_texture_sampling = ivec3(0, 0, 1);
uniform vec4 particle_texture_st = vec4(1.0, 1.0, 0.0, 0.0);
uniform float emissive_intensity = 1.0;
/** Width of the soft edge of the erosion. */
uniform float erosion_smoothness = 1.0;
/** Blend between the vertex color (0) and the vertex color multiplied by the eroded texture (1). */
uniform float texture_lerp = 0.0;

#include "res://Vefects/Zap VFX/Shared/Shaders/VFX_Unity_Common.gdshaderinc"

void fragment() {
	float erosion = vfx_tc1.z;
	vec2 uv = vfx_tc0.xy * particle_texture_st.xy + particle_texture_st.zw;
	vec3 texel = vfx_sample(particle_texture, uv, particle_texture_sampling).rgb;
	vec3 eroded = clamp(smoothstep(vec3(erosion), vec3(erosion + erosion_smoothness), texel), 0.0, 1.0);

	vec3 color = mix(vfx_color.rgb, eroded * vfx_color.rgb, texture_lerp) * emissive_intensity;
	// The graph saturates the RGB product and keeps its first component.
	float alpha = clamp(eroded.r * vfx_color.a, 0.0, 1.0);
	VFX_OUTPUT(color, alpha);
}

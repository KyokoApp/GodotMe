// Vefects - SH_Vefects_Extra_Particles_URP: additive, back faces culled.
shader_type spatial;
render_mode unshaded, skip_vertex_transform, depth_draw_never, blend_add, cull_back;

#define VFX_BLEND_ADD
#include "res://Vefects/Zap VFX/Shared/Shaders/SH_Vefects_Extra_Particles_URP.gdshaderinc"

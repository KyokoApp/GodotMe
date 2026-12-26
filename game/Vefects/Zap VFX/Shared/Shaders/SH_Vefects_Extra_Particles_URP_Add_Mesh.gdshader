// Vefects - SH_Vefects_Extra_Particles_URP: additive, back faces culled, regular meshes (MeshInstance3D).
shader_type spatial;
render_mode unshaded, skip_vertex_transform, depth_draw_never, blend_add, cull_back;

#define VFX_BLEND_ADD
#define VFX_STATIC_MESH
#include "res://Vefects/Zap VFX/Shared/Shaders/SH_Vefects_Extra_Particles_URP.gdshaderinc"

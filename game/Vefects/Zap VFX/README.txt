VEFECTS - ZAP VFX for GODOT
Version 1.0.4

7 lightning strike effects (red, blue, yellow, green, purple, white and black): a bolt that hits the ground with
a glow behind it, a flash, ground sparks, a scorch mark and a short light flash. Includes extra lightning materials
(seven color gradients, additive and vertical versions), the overview demo scene of the original pack and its zap sounds.


REQUIREMENTS
------------
- Godot 4.7 or newer.
- Renderer: Forward+ (recommended).


INSTALLATION
------------
1. Copy the "Vefects" folder into the root of your Godot project (res://).
   The pack must stay at res://Vefects/Zap VFX/.
2. Open the project and let Godot import the files (the first import takes a few minutes).
3. Recommended: Project > Project Settings > Rendering > Textures >
   Anisotropic Filtering Level = 8x
   so the effects stay sharp when seen at grazing angles, as in the original pack.

The Demo Project download already includes this setting and opens the demo scene.


DEMO
----
Open res://Vefects/Zap VFX/Demo/VFX_Demo.tscn and press F6 (Run Current Scene).
  Left / Right (or A / D)  change effect
  Space (or R)             replay
  Right mouse drag         orbit the camera
  Mouse wheel              zoom

The scene res://Vefects/Zap VFX/Demo/Scenes/Vefects Zap VFX.tscn is the overview scene of the original pack: every effect is placed in a
row and plays once when the scene starts.


USING THE EFFECTS
-----------------
Drag any effect scene into your scene, or instance it from code:

    var fx := preload("res://Vefects/Zap VFX/<path to the effect>.tscn").instantiate()
    add_child(fx)
    fx.global_position = hit_position

Every effect plays once (about 1 second; the scorch mark stays 3 seconds). The black strike draws a dark
bolt and has no light flash.
Effects are GPUParticles3D nodes and play automatically when they enter the scene tree.
To play an effect again, call restart() on its GPUParticles3D nodes, or instance the scene again.
The zap sounds of the original pack are in Audio/WAV/ (small, medium and big strikes); play them with an
AudioStreamPlayer3D next to the effect.

To play, pause, stop or restart many effects at once, attach Shared/Scripts/Vefects_VFX_Controller.gd to any parent node
(an effect's root, a group of effects) and use the Play, Pause / Resume, Stop and Restart buttons in the
Inspector, in the editor and in game; from code call play(), pause(), stop() and restart() on that node.
Auto Replay restarts every particle system under it every Replay Interval seconds, one-shot effects included.


FOLDERS
-------
  VFX/Zap/Particles/                the lightning effects (VFX_Zap_*.tscn)
  VFX/Zap/Materials/, Textures/     materials (ShaderMaterial; *_Mesh.tres = for regular meshes), bolt textures and color gradients (LUT)
  Shared/Shaders/                  shaders (one .gdshaderinc per shader + one .gdshader per variant)
  Shared/Scripts/                  helper scripts
  Audio/WAV/                       zap sound effects (WAV)
  Demo/Scenes/                     the overview scene of the pack
  Demo/Resources/, Demo/Scene/     demo environment (sky, floor, character, lighting)
  Demo/                            demo scene


CUSTOMIZING
-----------
The effects use the shaders of Shared/Shaders/ (SH_Vefects_Zap_URP for the bolts: an eroded bolt texture colored by a gradient (LUT);
SH_Vefects_Extra_Particles_URP for the flash, sparks and scorch mark). Each shader is written once in a .gdshaderinc
file; the .gdshader files next to it only choose its blend mode and culling, and the _Mesh versions draw regular
meshes (MeshInstance3D) instead of particles.
Change the color of a strike by giving its "Zap Add" / "Zap BG" nodes another material: the
M_VFX_Zap_Lightning_0X_LUT materials use seven different gradients (LUT texture, LUT amplitude / offset), the _Add
versions are additive and the _Vertical versions use the vertical bolt texture. "erosion_smoothness" softens the edge of
the bolt as it fades, "emissive_intensity" makes it brighter. The disabled "Zap" / "Zap LUT" nodes of each effect are
alternative alpha blended bolts: make them visible and emitting to use them.
The particle settings of each effect are in the process material of its GPUParticles3D node
(Inspector > Process Material).


SUPPORT
-------
Join our Discord server: https://discord.gg/VeRbY8kMaD
Questions: info@vefects.com
More info about our products: https://vefects.com/
Instagram: https://www.instagram.com/vefects/
X / Twitter: https://twitter.com/vefects/
LinkedIn: https://www.linkedin.com/company/vefects
YouTube: https://www.youtube.com/channel/UCC8Ookxa2TOdCoKRT4wLcbA/videos

Have fun! :)

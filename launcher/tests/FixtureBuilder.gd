extends Node
## Builds the game packs and a family of manifests.
##
## PACK_FILES lists the six asset packs. A seventh pack, "code", holds every
## script, scene and shader and loads after them, so gameplay changes never touch
## the big packs. With --base=<release/base_packs.json> --base-dir=<folder> the six
## asset packs are the already published files, byte for byte, and every asset that
## differs from them ships in a small "patch_<part>" pack instead.
## Dev tool only - excluded from the exported launcher APK.
##
## Run:
##   godot --headless --path launcher res://tests/FixtureBuilder.tscn -- \
##     --game-dir=/abs/path/to/game --out=/tmp/fixtures [--private-key=priv.pem]

const PACK_FILES := {
	"core": {
		"order": 10,
		"files": [
			"game/Main.tscn",
			"game/Main.gd",
			"game/GameSettings.gd",
			"game/SaveGame.gd",
			"game/assets/crest.png",
			"game/assets/PixelifySans-SemiBold.woff2",
			"game/assets/parchment.png",
		],
	},
	"characters": {
		"order": 20,
		"files": [
			"game/assets/parchment.png",
			"game/characters/Player.gd",
			"game/characters/traveller.glb",
			"game/characters/ZhaoBoneMap.gd",
			"game/characters/BowBoneMap.gd",
			"game/characters/ZhaoVisual.gd",
			"game/characters/SwordTrail.gd",
			"game/characters/DragonPet.gd",
			"game/characters/pets/dragon.glb",
			"game/characters/zhao/Zhao.fbx",
			"game/characters/zhao/DustBunnyZhao.glb",
			"game/characters/zhao/animations/Idle_Loop.res",
			"game/characters/zhao/animations/Walk_Loop.res",
			"game/characters/zhao/animations/Run_Start.res",
			"game/characters/zhao/animations/Run_Loop.res",
			"game/characters/zhao/animations/Run_End.res",
			"game/characters/zhao/animations/TurnBack.res",
			"game/characters/zhao/animations/Walk_Start.res",
			"game/characters/zhao/animations/Walk_End.res",
			"game/characters/zhao/animations/MainCity_Idle_Loop.res",
			"game/characters/zhao/animations/MainCity_Stand_Idle01_Loop.res",
			"game/characters/zhao/animations/MainCity_Run_Start.res",
			"game/characters/zhao/animations/MainCity_Run_Loop.res",
			"game/characters/zhao/animations/MainCity_Sprint_Loop.res",
			"game/characters/zhao/animations/MainCity_Run_End_L.res",
			"game/characters/zhao/animations/MainCity_Run_End_R.res",
			"game/characters/zhao/animations/MainCity_Run_TurnBack.res",
			"game/characters/zhao/animations/MainCity_RunToWalk.res",
			"game/characters/zhao/animations/MainCity_Walk_Start.res",
			"game/characters/zhao/animations/MainCity_Walk_Loop.res",
			"game/characters/zhao/animations/MainCity_Walk_End_L.res",
			"game/characters/zhao/animations/MainCity_Walk_End_R.res",
			"game/characters/zhao/animations/MainCity_TurnAround_L.res",
			"game/characters/zhao/animations/MainCity_TurnAround_R.res",
			"game/characters/zhao/animations/Attack_Rush.res",
			"game/characters/zhao/animations/Attack_Normal_01_End.res",
			"game/characters/zhao/animations/Attack_Normal_02_End.res",
			"game/characters/zhao/animations/Attack_Normal_03_End.res",
			"game/characters/zhao/animations/Attack_Normal_04_End.res",
			"game/characters/zhao/animations/Attack_Normal_05_End.res",
			"game/characters/zhao/animations/Attack_Special_01_End.res",
			"game/characters/zhao/animations/Attack_ExSpecial_01_End.res",
			"game/characters/zhao/animations/Attack_Rush_End.res",
			"game/characters/zhao/animations/Attack_Normal_01.res",
			"game/characters/zhao/animations/Attack_Normal_02.res",
			"game/characters/zhao/animations/Attack_Normal_03.res",
			"game/characters/zhao/animations/Attack_Normal_04.res",
			"game/characters/zhao/animations/Attack_Normal_05.res",
			"game/characters/zhao/animations/Attack_Special_01.res",
			"game/characters/zhao/animations/Attack_ExSpecial_01.res",
			"game/characters/zhao/animations/Evade_Front.res",
			"game/characters/zhao/animations/Evade_Back.res",
			"game/characters/zhao/animations/Hit_Shake.res",
			"game/characters/zhao/animations/Death.res",
			"game/characters/zhao/animations/Attack_Counter_01.res",
			"game/characters/zhao/animations/Attack_Counter_01_End.res",
			"game/characters/zhao/animations/Evade_Front_01.res",
			"game/characters/zhao/animations/ParryAid_H.res",
			"game/characters/zhao/animations/ParryAid_H_End.res",
			"game/characters/zhao/animations/ParryAid_Start.res",
			"game/characters/zhao/animations/SwitchIn_Attack_Ex_Start.res",
			"game/characters/zhao/animations/SwitchIn_Attack_Ex.res",
			"game/characters/zhao/animations/SwitchIn_Attack_Ex_End.res",
			"game/characters/zhao/animations/Attack_Branch_01_Start.res",
			"game/characters/zhao/animations/Attack_Branch_01_End.res",
			"game/characters/zhao/animations/Attack_Branch_02.res",
			"game/characters/zhao/CREDITS.txt",
			"game/characters/zhao/Textures/Eff_MatCap_006.png",
			"game/characters/zhao/Textures/Eff_MatCap_021.png",
			"game/characters/zhao/Textures/Eff_MatCap_022.png",
			"game/characters/zhao/Textures/Eye_E.png",
			"game/characters/zhao/Textures/Female_XiaoZhao_Face_Lightmap.png",
			"game/characters/zhao/Textures/XiaoZhao_Body_Map1_A.png",
			"game/characters/zhao/Textures/XiaoZhao_Body_Map1_D.png",
			"game/characters/zhao/Textures/XiaoZhao_Body_Map1_M.png",
			"game/characters/zhao/Textures/XiaoZhao_Body_Map1_N.png",
			"game/characters/zhao/Textures/XiaoZhao_Body_Map2_A.png",
			"game/characters/zhao/Textures/XiaoZhao_Body_Map2_D.png",
			"game/characters/zhao/Textures/XiaoZhao_Body_Map2_M.png",
			"game/characters/zhao/Textures/XiaoZhao_Body_Map2_N.png",
			"game/characters/zhao/Textures/XiaoZhao_Face_D.png",
			"game/characters/zhao/Textures/XiaoZhao_Weapon_A.png",
			"game/characters/zhao/Textures/XiaoZhao_Weapon_D.png",
			"game/characters/zhao/Textures/XiaoZhao_WeaponFX_A.png",
			"game/characters/zhao/Textures/XiaoZhao_Weapon_M.png",
			"game/characters/zhao/Textures/XiaoZhao_Weapon_N.png",
			"game/characters/Wardrobe.gd",
			"game/characters/GenericVisual.gd",
			"game/characters/MaidVisual.gd",
			"game/characters/MiyabiVisual.gd",
			"game/characters/maid/goth-maid.glb",
			"game/characters/miyabi/miyabi.glb",
			"game/characters/maid/animations/Attack_Branch_01_End.res",
			"game/characters/maid/animations/Attack_Branch_01_Start.res",
			"game/characters/maid/animations/Attack_Branch_02.res",
			"game/characters/maid/animations/Attack_Counter_01.res",
			"game/characters/maid/animations/Attack_Counter_01_End.res",
			"game/characters/maid/animations/Attack_ExSpecial_01.res",
			"game/characters/maid/animations/Attack_ExSpecial_01_End.res",
			"game/characters/maid/animations/Attack_Normal_01.res",
			"game/characters/maid/animations/Attack_Normal_01_End.res",
			"game/characters/maid/animations/Attack_Normal_02.res",
			"game/characters/maid/animations/Attack_Normal_02_End.res",
			"game/characters/maid/animations/Attack_Normal_03.res",
			"game/characters/maid/animations/Attack_Normal_03_End.res",
			"game/characters/maid/animations/Attack_Normal_04.res",
			"game/characters/maid/animations/Attack_Normal_04_End.res",
			"game/characters/maid/animations/Attack_Normal_05.res",
			"game/characters/maid/animations/Attack_Normal_05_End.res",
			"game/characters/maid/animations/Attack_Rush.res",
			"game/characters/maid/animations/Attack_Rush_End.res",
			"game/characters/maid/animations/Attack_Special_01.res",
			"game/characters/maid/animations/Attack_Special_01_End.res",
			"game/characters/maid/animations/Death.res",
			"game/characters/maid/animations/Evade_Back.res",
			"game/characters/maid/animations/Evade_Front.res",
			"game/characters/maid/animations/Evade_Front_01.res",
			"game/characters/maid/animations/Hit_Shake.res",
			"game/characters/maid/animations/Idle_Loop.res",
			"game/characters/maid/animations/MainCity_Idle_Loop.res",
			"game/characters/maid/animations/MainCity_RunToWalk.res",
			"game/characters/maid/animations/MainCity_Run_End_L.res",
			"game/characters/maid/animations/MainCity_Run_End_R.res",
			"game/characters/maid/animations/MainCity_Run_Loop.res",
			"game/characters/maid/animations/MainCity_Run_Start.res",
			"game/characters/maid/animations/MainCity_Run_TurnBack.res",
			"game/characters/maid/animations/MainCity_Sprint_Loop.res",
			"game/characters/maid/animations/MainCity_Stand_Idle01_Loop.res",
			"game/characters/maid/animations/MainCity_TurnAround_L.res",
			"game/characters/maid/animations/MainCity_TurnAround_R.res",
			"game/characters/maid/animations/MainCity_Walk_End_L.res",
			"game/characters/maid/animations/MainCity_Walk_End_R.res",
			"game/characters/maid/animations/MainCity_Walk_Loop.res",
			"game/characters/maid/animations/MainCity_Walk_Start.res",
			"game/characters/maid/animations/ParryAid_H.res",
			"game/characters/maid/animations/ParryAid_H_End.res",
			"game/characters/maid/animations/ParryAid_Start.res",
			"game/characters/maid/animations/Run_End.res",
			"game/characters/maid/animations/Run_Loop.res",
			"game/characters/maid/animations/Run_Start.res",
			"game/characters/maid/animations/SwitchIn_Attack_Ex.res",
			"game/characters/maid/animations/SwitchIn_Attack_Ex_End.res",
			"game/characters/maid/animations/SwitchIn_Attack_Ex_Start.res",
			"game/characters/maid/animations/TurnBack.res",
			"game/characters/maid/animations/Walk_End.res",
			"game/characters/maid/animations/Walk_Loop.res",
			"game/characters/maid/animations/Walk_Start.res",
			"game/characters/SettingsPanel.gd",
			"game/characters/BackpackUI.gd",
			"game/characters/FarmingUI.gd",
			"game/characters/ShopUI.gd",
			"game/characters/ItemArt.gd",
			"game/characters/vfx/hover_wind/wind_ring.gdshader",
			"game/characters/Fireball.gd",
			"game/characters/EffekseerSkill.gd",
			"game/characters/vfx/effekseer/MagicThunder.efkefc",
			"game/characters/vfx/effekseer/Texture/Burst01.png",
			"game/characters/vfx/effekseer/Texture/Thunder10.png",
			"game/characters/vfx/effekseer/Texture/t0002.png",
			"game/characters/vfx/effekseer/LICENSE.txt",
			"game/characters/FireEffects.gd",
			"game/characters/FirePlume.gd",
			"game/characters/vfx/pyrolux/puff.gdshader",
			"game/characters/vfx/pyrolux/common.gdshaderinc",
			"game/characters/vfx/pyrolux/LICENSE.txt",
			"game/characters/FireTrail.gd",
			"game/characters/fire_flipbook.gdshader",
			"game/characters/vfx/fire_flipbook.png",
			"game/characters/fire_flame.gdshader",
			"game/characters/TouchOverlay.gd",
			"game/characters/HudLayer.gd",
			"game/hud/portrait.webp",
			"game/hud/hud_label.ttf",
			"game/hud/LICENSE-Barlow.txt",
			"game/hud/island.webp",
			"game/characters/SwordVfx.gd",
			"Vefects/Zap VFX/VFX/Zap/Particles/VFX_Zap_01_Red.tscn",
			"Vefects/Zap VFX/VFX/Zap/Particles/VFX_Zap_02_Blue.tscn",
			"Vefects/Zap VFX/VFX/Zap/Materials/M_VFX_Flare_01_Add.tres",
			"Vefects/Zap VFX/VFX/Zap/Materials/M_VFX_Scorch_01.tres",
			"Vefects/Zap VFX/VFX/Zap/Materials/M_VFX_Zap_Lightning_01.tres",
			"Vefects/Zap VFX/VFX/Zap/Materials/M_VFX_Zap_Lightning_01_BG.tres",
			"Vefects/Zap VFX/VFX/Zap/Materials/M_VFX_Zap_Lightning_01_LUT.tres",
			"Vefects/Zap VFX/VFX/Zap/Materials/M_VFX_Zap_Lightning_01_LUT_Add.tres",
			"Vefects/Zap VFX/VFX/Zap/Materials/M_VFX_Zap_Lightning_01_LUT_Add_Vertical.tres",
			"Vefects/Zap VFX/VFX/Zap/Materials/M_VFX_Zap_Lightning_02_LUT.tres",
			"Vefects/Zap VFX/VFX/Zap/Materials/M_VFX_Zap_Lightning_02_LUT_Add.tres",
			"Vefects/Zap VFX/VFX/Zap/Materials/M_VFX_Zap_Lightning_02_LUT_Add_Vertical.tres",
			"Vefects/Zap VFX/VFX/Zap/Textures/T_VFX_Flare_01.png",
			"Vefects/Zap VFX/VFX/Zap/Textures/T_VFX_Scorch_Mark_01.png",
			"Vefects/Zap VFX/VFX/Zap/Textures/T_VFX_Zap_LUT_01.png",
			"Vefects/Zap VFX/VFX/Zap/Textures/T_VFX_Zap_LUT_02.png",
			"Vefects/Zap VFX/VFX/Zap/Textures/T_VFX_Zap_LUT_03.png",
			"Vefects/Zap VFX/VFX/Zap/Textures/T_VFX_Zap_Lightning_01_BG_H_Opti.png",
			"Vefects/Zap VFX/VFX/Zap/Textures/T_VFX_Zap_Lightning_01_H_Opti.png",
			"Vefects/Zap VFX/VFX/Zap/Textures/T_VFX_Zap_Lightning_01_Opti.png",
			"Vefects/Zap VFX/Shared/Shaders/SH_VFX_Particles_Shuriken.gdshader",
			"Vefects/Zap VFX/Shared/Shaders/SH_Vefects_Extra_Particles_URP.gdshader",
			"Vefects/Zap VFX/Shared/Shaders/SH_Vefects_Extra_Particles_URP.gdshaderinc",
			"Vefects/Zap VFX/Shared/Shaders/SH_Vefects_Extra_Particles_URP_Add.gdshader",
			"Vefects/Zap VFX/Shared/Shaders/SH_Vefects_Zap_URP.gdshader",
			"Vefects/Zap VFX/Shared/Shaders/SH_Vefects_Zap_URP.gdshaderinc",
			"Vefects/Zap VFX/Shared/Shaders/SH_Vefects_Zap_URP_Add.gdshader",
			"Vefects/Zap VFX/Shared/Shaders/VFX_Shuriken_Render.gdshaderinc",
			"Vefects/Zap VFX/Shared/Shaders/VFX_Unity_Common.gdshaderinc",
			"Vefects/Zap VFX/LICENSE.txt",
			"game/characters/ZhaoSounds.gd",
			"game/characters/ice_mist.gdshader",
			"game/characters/ice_beam.gdshader",
			"game/characters/ice_row.gdshader",
			"game/characters/ice_floor.gdshader",
			"game/characters/ice_arc.gdshader",
			"game/characters/impact_frame.gdshader",
			"game/characters/frost_edge.gdshader",
			"game/characters/HudStyle.gd",
			"game/characters/GroundMarks.gd",
			"game/characters/ground_impact.gdshader",
			"game/characters/ground_scratch.gdshader",
			"game/characters/zhao_toon.gdshader",
			"game/characters/zhao_outline.gdshader",
			"game/characters/sword_trail.gdshader",
			"game/characters/ice_flash.gdshader",
			"game/characters/ice_shockwave.gdshader",
			"game/characters/ice_spikes.gdshader",
			"game/characters/ui/hud_bold.ttf",
			"game/characters/ui/LICENSE-DejaVu.txt",
			"game/characters/ui/zhao_portrait.png",
			"game/characters/ui/swords.png",
			"game/characters/ui/flame.png",
			"game/characters/ui/arrow-up.png",
			"game/characters/ui/sparkles.png",
			"game/characters/ui/LICENSE-Lucide.txt",
			"game/characters/LICENSE.txt",
		],
	},
	"enemies": {
		"order": 30,
		"files": ["game/assets/divider.png", "game/enemies/CREDITS.txt", "game/enemies/ComplexCorrupted.gd", "game/enemies/ComplexCorrupted.glb",
			"game/enemies/Monster.gd", "game/enemies/MonsterVfx.gd", "game/enemies/MonsterSounds.gd",
			"game/enemies/monster_trail.gdshader", "game/enemies/monster_flash.gdshader",
			"game/enemies/monster_ground.gdshader", "game/enemies/monster_column.gdshader",
			"game/enemies/Dullahan.gd", "game/enemies/Dullahan.glb", "game/enemies/CREDITS-Dullahan.txt",
			"game/enemies/WaterMonster.gd", "game/enemies/WaterVfx.gd", "game/enemies/WaterMonster.glb",
			"game/enemies/water_body.gdshader", "game/enemies/water_ball.gdshader", "game/enemies/water_splash.gdshader",
			"game/enemies/water_ground.gdshader", "game/enemies/water_jet.gdshader"],
	},
	"world": {
		"order": 40,
		# the whole diorama lives in this pack: scene, camera and every texture.
		"files": [
			"game/assets/bg.png",
			"game/world/Diorama.tscn",
			"game/world/Diorama.gd",
			"game/world/Weather.gd",
			"game/world/HologramArtifact.gd",
			"game/world/hologram.gdshader",
			"game/world/scanner.gdshader",
			"game/world/island_ground.gdshader",
			"game/world/island_water.gdshader",
			"game/world/ground_color.gdshaderinc",
			"game/world/shore.gdshaderinc",
			"game/world/foliage.gdshader",
			"game/world/painted.gdshader",
			"game/world/gem.gdshader",
			"game/world/toon_grass.gdshader",
			"game/world/Grass.gd",
			"game/world/Farming.gd",
			"game/world/Progression.gd",
			"game/world/PlacementMode.gd",
			"game/world/day_sky.gdshader",
			"game/world/island.json",
			"game/world/models/nature.glb",
			"game/world/models/house.glb",
			"game/world/models/fishing_boat.glb", "game/world/models/rowboat.glb",
			"game/world/models/LICENSE-cartoon-3d-harbour.txt",
			"game/world/kitmodels/shop_fence.glb",
			"game/world/kitmodels/shop_wood_wall.glb",
			"game/world/kitmodels/shop_gate.glb",
			"game/world/kitmodels/shop_stone_wall.glb",
			"game/world/kitmodels/shop_crate.glb",
			"game/world/kitmodels/shop_floor_brick.glb",
			"game/world/kitmodels/shop_floor_redbrick.glb",
			"game/world/kitmodels/shop_floor_unevenbrick.glb",
			"game/world/kitmodels/shop_floor_wooddark.glb",
			"game/world/kitmodels/shop_floor_wooddark_half1.glb",
			"game/world/kitmodels/shop_floor_wooddark_half2.glb",
			"game/world/kitmodels/shop_floor_wooddark_half3.glb",
			"game/world/kitmodels/shop_floor_wooddark_overhangcorner.glb",
			"game/world/kitmodels/shop_floor_wooddark_overhangcorner2.glb",
			"game/world/kitmodels/shop_floor_woodlight.glb",
			"game/world/kitmodels/shop_floor_woodlight_overhangcorner.glb",
			"game/world/kitmodels/shop_floor_woodlight_overhangcorner2.glb",
			"game/world/kitmodels/shop_stair_interior_rails.glb",
			"game/world/kitmodels/shop_stair_interior_simple.glb",
			"game/world/kitmodels/shop_stair_interior_solid.glb",
			"game/world/kitmodels/shop_stair_interior_solidextended.glb",
			"game/world/kitmodels/shop_stairs_exterior_nofirststep.glb",
			"game/world/kitmodels/shop_stairs_exterior_platform.glb",
			"game/world/kitmodels/shop_stairs_exterior_platform45.glb",
			"game/world/kitmodels/shop_stairs_exterior_platform45clean.glb",
			"game/world/kitmodels/shop_stairs_exterior_platformu.glb",
			"game/world/kitmodels/shop_stairs_exterior_sideplatform.glb",
			"game/world/kitmodels/shop_stairs_exterior_sides.glb",
			"game/world/kitmodels/shop_stairs_exterior_sides45.glb",
			"game/world/kitmodels/shop_stairs_exterior_sidesu.glb",
			"game/world/kitmodels/shop_stairs_exterior_singleside.glb",
			"game/world/kitmodels/shop_stairs_exterior_singlesidethick.glb",
			"game/world/kitmodels/shop_stairs_exterior_straight.glb",
			"game/world/kitmodels/shop_stairs_exterior_straight_center.glb",
			"game/world/kitmodels/shop_stairs_exterior_straight_l.glb",
			"game/world/kitmodels/shop_stairs_exterior_straight_r.glb",
			"game/world/kitmodels/shop_window_roof_thin.glb",
			"game/world/kitmodels/shop_window_roof_wide.glb",
			"game/world/kitmodels/shop_window_thin_flat1.glb",
			"game/world/kitmodels/shop_window_thin_round1.glb",
			"game/world/kitmodels/shop_window_wide_flat1.glb",
			"game/world/kitmodels/shop_window_wide_round1.glb",
			"game/world/kitmodels/shop_windowshutters_thin_flat_closed.glb",
			"game/world/kitmodels/shop_windowshutters_thin_flat_open.glb",
			"game/world/kitmodels/shop_windowshutters_thin_round_closed.glb",
			"game/world/kitmodels/shop_windowshutters_thin_round_open.glb",
			"game/world/kitmodels/shop_windowshutters_wide_flat_closed.glb",
			"game/world/kitmodels/shop_windowshutters_wide_flat_open.glb",
			"game/world/kitmodels/shop_windowshutters_wide_round_closed.glb",
			"game/world/kitmodels/shop_windowshutters_wide_round_open.glb",
			"game/world/kitmodels/shop_balcony_cross_corner.glb",
			"game/world/kitmodels/shop_balcony_cross_straight.glb",
			"game/world/kitmodels/shop_balcony_simple_corner.glb",
			"game/world/kitmodels/shop_balcony_simple_straight.glb",
			"game/world/kitmodels/shop_door_1_round.glb",
			"game/world/kitmodels/shop_door_2_flat.glb",
			"game/world/kitmodels/shop_door_2_round.glb",
			"game/world/kitmodels/shop_doorframe_flat_brick.glb",
			"game/world/kitmodels/shop_doorframe_flat_wooddark.glb",
			"game/world/kitmodels/shop_doorframe_round_brick.glb",
			"game/world/kitmodels/shop_doorframe_round_wooddark.glb",
			"game/world/kitmodels/shop_overhang_plaster_corner.glb",
			"game/world/kitmodels/shop_overhang_plaster_corner_front.glb",
			"game/world/kitmodels/shop_overhang_plaster_long.glb",
			"game/world/kitmodels/shop_overhang_plaster_short.glb",
			"game/world/kitmodels/shop_overhang_roof_plaster.glb",
			"game/world/kitmodels/shop_overhang_roof_unevenbricks.glb",
			"game/world/kitmodels/shop_overhang_roofincline_plaster.glb",
			"game/world/kitmodels/shop_overhang_roofincline_unevenbricks.glb",
			"game/world/kitmodels/shop_overhang_side_plaster_long_l.glb",
			"game/world/kitmodels/shop_overhang_side_plaster_long_r.glb",
			"game/world/kitmodels/shop_overhang_side_plaster_short_l.glb",
			"game/world/kitmodels/shop_overhang_side_plaster_short_r.glb",
			"game/world/kitmodels/shop_overhang_side_unevenbrick_long_l.glb",
			"game/world/kitmodels/shop_overhang_side_unevenbrick_long_r.glb",
			"game/world/kitmodels/shop_overhang_side_unevenbrick_short_l.glb",
			"game/world/kitmodels/shop_overhang_side_unevenbrick_short_r.glb",
			"game/world/kitmodels/shop_overhang_unevenbrick_corner.glb",
			"game/world/kitmodels/shop_overhang_unevenbrick_corner_front.glb",
			"game/world/kitmodels/shop_overhang_unevenbrick_long.glb",
			"game/world/kitmodels/shop_overhang_unevenbrick_short.glb",
			"game/world/kitmodels/shop_prop_support.glb",
			"game/world/kitmodels/shop_wall_arch.glb",
			"game/world/kitmodels/shop_wall_bottomcover.glb",
			"game/world/kitmodels/shop_wall_plaster_door_flat.glb",
			"game/world/kitmodels/shop_wall_plaster_door_round.glb",
			"game/world/kitmodels/shop_wall_plaster_door_roundinset.glb",
			"game/world/kitmodels/shop_wall_plaster_straight.glb",
			"game/world/kitmodels/shop_wall_plaster_straight_base.glb",
			"game/world/kitmodels/shop_wall_plaster_straight_l.glb",
			"game/world/kitmodels/shop_wall_plaster_straight_r.glb",
			"game/world/kitmodels/shop_wall_plaster_window_thin_round.glb",
			"game/world/kitmodels/shop_wall_plaster_window_wide_flat.glb",
			"game/world/kitmodels/shop_wall_plaster_window_wide_flat2.glb",
			"game/world/kitmodels/shop_wall_plaster_window_wide_round.glb",
			"game/world/kitmodels/shop_wall_unevenbrick_door_flat.glb",
			"game/world/kitmodels/shop_wall_unevenbrick_door_round.glb",
			"game/world/kitmodels/shop_wall_unevenbrick_window_thin_round.glb",
			"game/world/kitmodels/shop_wall_unevenbrick_window_wide_flat.glb",
			"game/world/kitmodels/shop_wall_unevenbrick_window_wide_round.glb",
			"game/world/kitmodels/shop_corner_exterior_brick.glb",
			"game/world/kitmodels/shop_corner_exterior_topdown.glb",
			"game/world/kitmodels/shop_corner_exterior_toponly.glb",
			"game/world/kitmodels/shop_corner_exterior_wood.glb",
			"game/world/kitmodels/shop_corner_exteriorwide_brick.glb",
			"game/world/kitmodels/shop_corner_exteriorwide_wood.glb",
			"game/world/kitmodels/shop_corner_interior_big.glb",
			"game/world/kitmodels/shop_corner_interior_small.glb",
			"game/world/kitmodels/shop_door_4_flat.glb",
			"game/world/kitmodels/shop_door_4_round.glb",
			"game/world/kitmodels/shop_door_8_flat.glb",
			"game/world/kitmodels/shop_door_8_round.glb",
			"game/world/kitmodels/shop_roof_2x4_roundtile.glb",
			"game/world/kitmodels/shop_roof_dormer_roundtile.glb",
			"game/world/kitmodels/shop_roof_front_brick2.glb",
			"game/world/kitmodels/shop_roof_front_brick4.glb",
			"game/world/kitmodels/shop_roof_front_brick4_half_l.glb",
			"game/world/kitmodels/shop_roof_front_brick4_half_r.glb",
			"game/world/kitmodels/shop_roof_front_brick6.glb",
			"game/world/kitmodels/shop_roof_front_brick6_half_l.glb",
			"game/world/kitmodels/shop_roof_front_brick6_half_r.glb",
			"game/world/kitmodels/shop_roof_front_brick8.glb",
			"game/world/kitmodels/shop_roof_front_brick8_half_l.glb",
			"game/world/kitmodels/shop_roof_front_brick8_half_r.glb",
			"game/world/kitmodels/shop_roof_frontsupports.glb",
			"game/world/kitmodels/shop_roof_log.glb",
			"game/world/kitmodels/shop_roof_modular_roundtiles.glb",
			"game/world/kitmodels/shop_roof_roundtile_2x1.glb",
			"game/world/kitmodels/shop_roof_roundtile_2x1_long.glb",
			"game/world/kitmodels/shop_roof_roundtiles_4x4.glb",
			"game/world/kitmodels/shop_roof_roundtiles_4x6.glb",
			"game/world/kitmodels/shop_roof_roundtiles_4x8.glb",
			"game/world/kitmodels/shop_roof_roundtiles_6x10.glb",
			"game/world/kitmodels/shop_roof_roundtiles_6x12.glb",
			"game/world/kitmodels/shop_roof_roundtiles_6x14.glb",
			"game/world/kitmodels/shop_roof_roundtiles_6x4.glb",
			"game/world/kitmodels/shop_roof_roundtiles_6x6.glb",
			"game/world/kitmodels/shop_roof_roundtiles_6x8.glb",
			"game/world/kitmodels/shop_roof_roundtiles_8x10.glb",
			"game/world/kitmodels/shop_roof_roundtiles_8x12.glb",
			"game/world/kitmodels/shop_roof_roundtiles_8x14.glb",
			"game/world/kitmodels/shop_roof_roundtiles_8x8.glb",
			"game/world/kitmodels/shop_roof_support2.glb",
			"game/world/kitmodels/shop_roof_tower_roundtiles.glb",
			"game/world/kitmodels/shop_roof_wooden_2x1.glb",
			"game/world/kitmodels/shop_roof_wooden_2x1_center.glb",
			"game/world/kitmodels/shop_roof_wooden_2x1_center_mirror.glb",
			"game/world/kitmodels/shop_roof_wooden_2x1_corner.glb",
			"game/world/kitmodels/shop_roof_wooden_2x1_l.glb",
			"game/world/kitmodels/shop_roof_wooden_2x1_middle.glb",
			"game/world/kitmodels/shop_roof_wooden_2x1_r.glb",
			"game/world/kitmodels/shop_prop_brick1.glb",
			"game/world/kitmodels/shop_prop_brick2.glb",
			"game/world/kitmodels/shop_prop_brick3.glb",
			"game/world/kitmodels/shop_prop_brick4.glb",
			"game/world/kitmodels/shop_prop_chimney.glb",
			"game/world/kitmodels/shop_prop_chimney2.glb",
			"game/world/kitmodels/shop_prop_exteriorborder_corner.glb",
			"game/world/kitmodels/shop_prop_exteriorborder_straight1.glb",
			"game/world/kitmodels/shop_prop_exteriorborder_straight2.glb",
			"game/world/kitmodels/shop_prop_metalfence_ornament.glb",
			"game/world/kitmodels/shop_prop_metalfence_simple.glb",
			"game/world/kitmodels/shop_prop_vine1.glb",
			"game/world/kitmodels/shop_prop_vine2.glb",
			"game/world/kitmodels/shop_prop_vine4.glb",
			"game/world/kitmodels/shop_prop_vine5.glb",
			"game/world/kitmodels/shop_prop_vine6.glb",
			"game/world/kitmodels/shop_prop_vine9.glb",
			"game/world/kitmodels/shop_prop_wagon.glb",
			"game/world/kitmodels/shop_prop_woodenfence_extension1.glb",
			"game/world/kitmodels/shop_prop_woodenfence_extension2.glb",
			"game/world/textures/ground.png",
			"game/world/textures/map.png",
			"game/world/textures/noise.png",
			"game/world/Station.gd",
			"game/world/station.gdshader",
			"game/world/station_house.gdshader",
			"game/world/RailLine.gd",
			"game/world/Railway.gd",
			"game/world/Train.gd",
			"game/world/FarIsland.gd",
			"game/world/ShopHouse.gd",
			"game/world/LavenderShop.gd",
			"game/world/LavenderVoice.gd",
			"game/world/ShopShip.gd",
			"game/world/shophouse/lavender.glb",
			"game/world/shophouse/bench.glb",
			"game/world/shophouse/table_large.glb",
			"game/world/shophouse/chair_1.glb",
			"game/world/shophouse/stool.glb",
			"game/world/shophouse/cabinet.glb",
			"game/world/shophouse/shelf_small_bottles.glb",
			"game/world/shophouse/shelf_simple.glb",
			"game/world/shophouse/bookcase_2.glb",
			"game/world/shophouse/chest_wood.glb",
			"game/world/shophouse/barrel.glb",
			"game/world/shophouse/barrel_apples.glb",
			"game/world/shophouse/crate_wooden.glb",
			"game/world/shophouse/farmcrate_apple.glb",
			"game/world/shophouse/farmcrate_carrot.glb",
			"game/world/shophouse/nightstand_shelf.glb",
			"game/world/shophouse/candlestick_stand.glb",
			"game/world/train.gdshader",
			"game/world/train_inside.gdshader",
			"game/world/train_glass.gdshader",
			"game/world/train_wake.gdshader",
			"game/world/pile_rings.gdshader",
			"game/world/mountain.gdshader",
			"game/world/smoke.gdshader",
			"game/world/railway/train.glb",
			"game/world/railway/mountain.glb",
			"game/world/railway/far.json",
			"game/world/railway/ground.png",
			"game/world/railway/map.webp",
			"game/world/railway/sound/rails.ogg",
			"game/world/railway/sound/wind.ogg",
			"game/world/railway/sound/brakes.ogg",
			"game/world/railway/sound/whistle.ogg",
			"game/world/railway/sound/bell.ogg",
			"game/world/railway/sound/door_open.ogg",
			"game/world/railway/sound/door_close.ogg",
			"game/world/railway/sound/pemberhentian-v1.ogg",
			"game/world/railway/sound/pemberhentian-v2.ogg",
			"game/world/railway/sound/pemberhentian-v3.ogg",
			"game/world/railway/sound/pemberhentian-v4.ogg",
			"game/world/railway/sound/pemberhentian-v5.ogg",
			"game/world/railway/sound/pemberhentian-v6.ogg",
			"game/world/station/station.glb",
			"game/world/station/ground.png",
			"game/world/MiniMap.gd",
			"game/world/night_sky.gdshader",
			"game/world/DioramaCamera.gd",
			"game/world/WorldArt.gd",
			"game/world/tiltshift.gdshader",
			"game/world/path.gdshader",
			"game/world/models/CommonTree_1.glb",
			"game/world/models/CommonTree_2.glb",
			"game/world/models/Pine_1.glb",
			"game/world/models/Pine_2.glb",
			"game/world/models/Rock_Medium_1.glb",
			"game/world/models/Rock_Medium_2.glb",
			"game/world/models/Rock_Medium_3.glb",
			"game/world/models/Grass_Common_Short.glb",
			"game/world/models/Grass_Common_Tall.glb",
			"game/world/models/Bush_Common.glb",
			"game/world/models/LICENSE_Quaternius.txt",
			"game/world/textures/tree_pine.png",
			"game/world/textures/tree_oak.png",
			"game/world/textures/cottage.png",
			"game/world/textures/bush.png",
			"game/world/textures/rock.png",
			"game/world/textures/grass_tile.png",
			"game/world/textures/stone_anime.png",
			"game/world/textures/path_tile.png",
		],
	},
	"ui": {
		"order": 50,
		"files": [
			"game/assets/Jacquard12.woff2",
			"game/assets/PixelifySans.woff2",
			"game/ui/icons/icon_arena.png",
			"game/ui/icons/icon_backpack.png",
			"game/ui/icons/icon_hammer.png",
			"game/ui/icons/icon_axe.png",
			"game/ui/icons/icon_wood.png",
			"game/ui/icons/shop_fence.png",
			"game/ui/icons/shop_wood_wall.png",
			"game/ui/icons/shop_gate.png",
			"game/ui/icons/shop_stone_wall.png",
			"game/ui/food/bread_loaf.png", "game/ui/food/bubble_tea.png",
			"game/ui/food/coffee_cup.png", "game/ui/food/croissant.png",
			"game/ui/food/cupcake.png", "game/ui/food/donut.png",
			"game/ui/food/macaron.png", "game/ui/food/sushi.png",
			"game/ui/food/candy.png", "game/ui/food/chef_hat.png",
			"game/ui/food/LICENSE-kawaii-cafe.txt",
			"game/ui/icons/shop_crate.png",
			"game/ui/icons/shop_floor_brick.png",
			"game/ui/icons/shop_floor_redbrick.png",
			"game/ui/icons/shop_floor_unevenbrick.png",
			"game/ui/icons/shop_floor_wooddark.png",
			"game/ui/icons/shop_floor_wooddark_half1.png",
			"game/ui/icons/shop_floor_wooddark_half2.png",
			"game/ui/icons/shop_floor_wooddark_half3.png",
			"game/ui/icons/shop_floor_wooddark_overhangcorner.png",
			"game/ui/icons/shop_floor_wooddark_overhangcorner2.png",
			"game/ui/icons/shop_floor_woodlight.png",
			"game/ui/icons/shop_floor_woodlight_overhangcorner.png",
			"game/ui/icons/shop_floor_woodlight_overhangcorner2.png",
			"game/ui/icons/shop_stair_interior_rails.png",
			"game/ui/icons/shop_stair_interior_simple.png",
			"game/ui/icons/shop_stair_interior_solid.png",
			"game/ui/icons/shop_stair_interior_solidextended.png",
			"game/ui/icons/shop_stairs_exterior_nofirststep.png",
			"game/ui/icons/shop_stairs_exterior_platform.png",
			"game/ui/icons/shop_stairs_exterior_platform45.png",
			"game/ui/icons/shop_stairs_exterior_platform45clean.png",
			"game/ui/icons/shop_stairs_exterior_platformu.png",
			"game/ui/icons/shop_stairs_exterior_sideplatform.png",
			"game/ui/icons/shop_stairs_exterior_sides.png",
			"game/ui/icons/shop_stairs_exterior_sides45.png",
			"game/ui/icons/shop_stairs_exterior_sidesu.png",
			"game/ui/icons/shop_stairs_exterior_singleside.png",
			"game/ui/icons/shop_stairs_exterior_singlesidethick.png",
			"game/ui/icons/shop_stairs_exterior_straight.png",
			"game/ui/icons/shop_stairs_exterior_straight_center.png",
			"game/ui/icons/shop_stairs_exterior_straight_l.png",
			"game/ui/icons/shop_stairs_exterior_straight_r.png",
			"game/ui/icons/shop_window_roof_thin.png",
			"game/ui/icons/shop_window_roof_wide.png",
			"game/ui/icons/shop_window_thin_flat1.png",
			"game/ui/icons/shop_window_thin_round1.png",
			"game/ui/icons/shop_window_wide_flat1.png",
			"game/ui/icons/shop_window_wide_round1.png",
			"game/ui/icons/shop_windowshutters_thin_flat_closed.png",
			"game/ui/icons/shop_windowshutters_thin_flat_open.png",
			"game/ui/icons/shop_windowshutters_thin_round_closed.png",
			"game/ui/icons/shop_windowshutters_thin_round_open.png",
			"game/ui/icons/shop_windowshutters_wide_flat_closed.png",
			"game/ui/icons/shop_windowshutters_wide_flat_open.png",
			"game/ui/icons/shop_windowshutters_wide_round_closed.png",
			"game/ui/icons/shop_windowshutters_wide_round_open.png",
			"game/ui/icons/shop_balcony_cross_corner.png",
			"game/ui/icons/shop_balcony_cross_straight.png",
			"game/ui/icons/shop_balcony_simple_corner.png",
			"game/ui/icons/shop_balcony_simple_straight.png",
			"game/ui/icons/shop_door_1_round.png",
			"game/ui/icons/shop_door_2_flat.png",
			"game/ui/icons/shop_door_2_round.png",
			"game/ui/icons/shop_doorframe_flat_brick.png",
			"game/ui/icons/shop_doorframe_flat_wooddark.png",
			"game/ui/icons/shop_doorframe_round_brick.png",
			"game/ui/icons/shop_doorframe_round_wooddark.png",
			"game/ui/icons/shop_overhang_plaster_corner.png",
			"game/ui/icons/shop_overhang_plaster_corner_front.png",
			"game/ui/icons/shop_overhang_plaster_long.png",
			"game/ui/icons/shop_overhang_plaster_short.png",
			"game/ui/icons/shop_overhang_roof_plaster.png",
			"game/ui/icons/shop_overhang_roof_unevenbricks.png",
			"game/ui/icons/shop_overhang_roofincline_plaster.png",
			"game/ui/icons/shop_overhang_roofincline_unevenbricks.png",
			"game/ui/icons/shop_overhang_side_plaster_long_l.png",
			"game/ui/icons/shop_overhang_side_plaster_long_r.png",
			"game/ui/icons/shop_overhang_side_plaster_short_l.png",
			"game/ui/icons/shop_overhang_side_plaster_short_r.png",
			"game/ui/icons/shop_overhang_side_unevenbrick_long_l.png",
			"game/ui/icons/shop_overhang_side_unevenbrick_long_r.png",
			"game/ui/icons/shop_overhang_side_unevenbrick_short_l.png",
			"game/ui/icons/shop_overhang_side_unevenbrick_short_r.png",
			"game/ui/icons/shop_overhang_unevenbrick_corner.png",
			"game/ui/icons/shop_overhang_unevenbrick_corner_front.png",
			"game/ui/icons/shop_overhang_unevenbrick_long.png",
			"game/ui/icons/shop_overhang_unevenbrick_short.png",
			"game/ui/icons/shop_prop_support.png",
			"game/ui/icons/shop_wall_arch.png",
			"game/ui/icons/shop_wall_bottomcover.png",
			"game/ui/icons/shop_wall_plaster_door_flat.png",
			"game/ui/icons/shop_wall_plaster_door_round.png",
			"game/ui/icons/shop_wall_plaster_door_roundinset.png",
			"game/ui/icons/shop_wall_plaster_straight.png",
			"game/ui/icons/shop_wall_plaster_straight_base.png",
			"game/ui/icons/shop_wall_plaster_straight_l.png",
			"game/ui/icons/shop_wall_plaster_straight_r.png",
			"game/ui/icons/shop_wall_plaster_window_thin_round.png",
			"game/ui/icons/shop_wall_plaster_window_wide_flat.png",
			"game/ui/icons/shop_wall_plaster_window_wide_flat2.png",
			"game/ui/icons/shop_wall_plaster_window_wide_round.png",
			"game/ui/icons/shop_wall_unevenbrick_door_flat.png",
			"game/ui/icons/shop_wall_unevenbrick_door_round.png",
			"game/ui/icons/shop_wall_unevenbrick_window_thin_round.png",
			"game/ui/icons/shop_wall_unevenbrick_window_wide_flat.png",
			"game/ui/icons/shop_wall_unevenbrick_window_wide_round.png",
			"game/ui/icons/shop_corner_exterior_brick.png",
			"game/ui/icons/shop_corner_exterior_topdown.png",
			"game/ui/icons/shop_corner_exterior_toponly.png",
			"game/ui/icons/shop_corner_exterior_wood.png",
			"game/ui/icons/shop_corner_exteriorwide_brick.png",
			"game/ui/icons/shop_corner_exteriorwide_wood.png",
			"game/ui/icons/shop_corner_interior_big.png",
			"game/ui/icons/shop_corner_interior_small.png",
			"game/ui/icons/shop_door_4_flat.png",
			"game/ui/icons/shop_door_4_round.png",
			"game/ui/icons/shop_door_8_flat.png",
			"game/ui/icons/shop_door_8_round.png",
			"game/ui/icons/shop_roof_2x4_roundtile.png",
			"game/ui/icons/shop_roof_dormer_roundtile.png",
			"game/ui/icons/shop_roof_front_brick2.png",
			"game/ui/icons/shop_roof_front_brick4.png",
			"game/ui/icons/shop_roof_front_brick4_half_l.png",
			"game/ui/icons/shop_roof_front_brick4_half_r.png",
			"game/ui/icons/shop_roof_front_brick6.png",
			"game/ui/icons/shop_roof_front_brick6_half_l.png",
			"game/ui/icons/shop_roof_front_brick6_half_r.png",
			"game/ui/icons/shop_roof_front_brick8.png",
			"game/ui/icons/shop_roof_front_brick8_half_l.png",
			"game/ui/icons/shop_roof_front_brick8_half_r.png",
			"game/ui/icons/shop_roof_frontsupports.png",
			"game/ui/icons/shop_roof_log.png",
			"game/ui/icons/shop_roof_modular_roundtiles.png",
			"game/ui/icons/shop_roof_roundtile_2x1.png",
			"game/ui/icons/shop_roof_roundtile_2x1_long.png",
			"game/ui/icons/shop_roof_roundtiles_4x4.png",
			"game/ui/icons/shop_roof_roundtiles_4x6.png",
			"game/ui/icons/shop_roof_roundtiles_4x8.png",
			"game/ui/icons/shop_roof_roundtiles_6x10.png",
			"game/ui/icons/shop_roof_roundtiles_6x12.png",
			"game/ui/icons/shop_roof_roundtiles_6x14.png",
			"game/ui/icons/shop_roof_roundtiles_6x4.png",
			"game/ui/icons/shop_roof_roundtiles_6x6.png",
			"game/ui/icons/shop_roof_roundtiles_6x8.png",
			"game/ui/icons/shop_roof_roundtiles_8x10.png",
			"game/ui/icons/shop_roof_roundtiles_8x12.png",
			"game/ui/icons/shop_roof_roundtiles_8x14.png",
			"game/ui/icons/shop_roof_roundtiles_8x8.png",
			"game/ui/icons/shop_roof_support2.png",
			"game/ui/icons/shop_roof_tower_roundtiles.png",
			"game/ui/icons/shop_roof_wooden_2x1.png",
			"game/ui/icons/shop_roof_wooden_2x1_center.png",
			"game/ui/icons/shop_roof_wooden_2x1_center_mirror.png",
			"game/ui/icons/shop_roof_wooden_2x1_corner.png",
			"game/ui/icons/shop_roof_wooden_2x1_l.png",
			"game/ui/icons/shop_roof_wooden_2x1_middle.png",
			"game/ui/icons/shop_roof_wooden_2x1_r.png",
			"game/ui/icons/shop_prop_brick1.png",
			"game/ui/icons/shop_prop_brick2.png",
			"game/ui/icons/shop_prop_brick3.png",
			"game/ui/icons/shop_prop_brick4.png",
			"game/ui/icons/shop_prop_chimney.png",
			"game/ui/icons/shop_prop_chimney2.png",
			"game/ui/icons/shop_prop_exteriorborder_corner.png",
			"game/ui/icons/shop_prop_exteriorborder_straight1.png",
			"game/ui/icons/shop_prop_exteriorborder_straight2.png",
			"game/ui/icons/shop_prop_metalfence_ornament.png",
			"game/ui/icons/shop_prop_metalfence_simple.png",
			"game/ui/icons/shop_prop_vine1.png",
			"game/ui/icons/shop_prop_vine2.png",
			"game/ui/icons/shop_prop_vine4.png",
			"game/ui/icons/shop_prop_vine5.png",
			"game/ui/icons/shop_prop_vine6.png",
			"game/ui/icons/shop_prop_vine9.png",
			"game/ui/icons/shop_prop_wagon.png",
			"game/ui/icons/shop_prop_woodenfence_extension1.png",
			"game/ui/icons/shop_prop_woodenfence_extension2.png",
			"game/ui/icons/icon_stone.png",
			"game/ui/icons/icon_bed.png",
			"game/ui/icons/icon_character.png",
			"game/ui/icons/icon_check.png",
			"game/ui/icons/icon_close.png",
			"game/ui/icons/icon_door.png",
			"game/ui/icons/icon_house.png",
			"game/ui/icons/icon_island.png",
			"game/ui/icons/icon_lake.png",
			"game/ui/icons/icon_map.png",
			"game/ui/icons/icon_pause.png",
			"game/ui/icons/icon_play.png",
			"game/ui/icons/icon_railway.png",
			"game/ui/icons/icon_retry.png",
			"game/ui/icons/icon_sit.png",
			"game/ui/icons/icon_station.png",
			"game/ui/icons/icon_walk.png",
			"game/ui/icons/icon_waypoint.png",
			"game/world/FullMap.gd",
			"game/world/HouseInterior.gd",
			# NIMBLUX Lite rain (MIT, gennai), see the licence note at the top of each file.
			"addons/nimblux_fx/core/nimblux_effect_3d.gd",
			"addons/nimblux_fx/core/nimblux_meshes.gd",
			"addons/nimblux_fx/nodes_3d/nimblux_rain_3d.gd",
			"addons/nimblux_fx/shaders/nimblux_common.gdshaderinc",
			"addons/nimblux_fx/shaders/nimblux_precip.gdshader",
			"addons/nimblux_fx/shaders/nimblux_splash.gdshader",
		],
	},
	"audio": {
		"order": 60,
		"files": ["game/audio/music/guzheng.mp3", "game/audio/music/orchestra.mp3", "game/audio/music/lullaby.mp3", "game/audio/music/season_sunny.mp3", "game/audio/music/season_rain.mp3", "game/audio/music/season_dry.mp3", "game/audio/music/season_snow.mp3", "game/audio/music/rain_sound.mp3", "game/audio/sfx/magic_charge.wav", "game/audio/sfx/magic_release.wav", "game/audio/sfx/fire_impact.wav", "game/audio/sfx/spear_whoosh.wav",
			"game/audio/lavender/lav01_sapaan.mp3", "game/audio/lavender/lav02_tawaran.mp3",
			"game/audio/lavender/lav03_makanan.mp3", "game/audio/lavender/lav04_minuman.mp3",
			"game/audio/lavender/lav05_bayar.mp3", "game/audio/lavender/lav06_terima_kasih.mp3",
			"game/audio/lavender/lav07_sampai_jumpa.mp3", "game/audio/lavender/lav08_malam.mp3",
			"game/audio/lavender/subtitle-lavender.txt",
			"game/audio/zhao/CREDITS.txt",
			"game/audio/zhao/AttackBranch_A_v1.ogg",
			"game/audio/zhao/AttackBranch_A_v2.ogg",
			"game/audio/zhao/AttackBranch_A_v3.ogg",
			"game/audio/zhao/AttackCharge_2_v1.ogg",
			"game/audio/zhao/AttackCharge_2_v2.ogg",
			"game/audio/zhao/AttackCharge_2_v3.ogg",
			"game/audio/zhao/AttackCharge_v1.ogg",
			"game/audio/zhao/AttackCharge_v2.ogg",
			"game/audio/zhao/AttackCharge_v3.ogg",
			"game/audio/zhao/AttackCounter_2_v1.ogg",
			"game/audio/zhao/AttackCounter_2_v2.ogg",
			"game/audio/zhao/AttackCounter_2_v3.ogg",
			"game/audio/zhao/AttackLight_A_v1.ogg",
			"game/audio/zhao/AttackLight_A_v2.ogg",
			"game/audio/zhao/AttackLight_A_v3.ogg",
			"game/audio/zhao/AttackLight_A_v4.ogg",
			"game/audio/zhao/AttackLight_B_v1.ogg",
			"game/audio/zhao/AttackLight_B_v2.ogg",
			"game/audio/zhao/AttackLight_B_v3.ogg",
			"game/audio/zhao/AttackLight_B_v4.ogg",
			"game/audio/zhao/AttackLight_C_v1.ogg",
			"game/audio/zhao/AttackLight_C_v2.ogg",
			"game/audio/zhao/AttackLight_C_v3.ogg",
			"game/audio/zhao/AttackLight_C_v4.ogg",
			"game/audio/zhao/AttackRush_End_v1.ogg",
			"game/audio/zhao/AttackRush_End_v2.ogg",
			"game/audio/zhao/AttackRush_v1.ogg",
			"game/audio/zhao/AttackRush_v2.ogg",
			"game/audio/zhao/AttackRush_v3.ogg",
			"game/audio/zhao/Death_v1.ogg",
			"game/audio/zhao/Death_v2.ogg",
			"game/audio/zhao/Death_v3.ogg",
			"game/audio/zhao/Death_v4.ogg",
			"game/audio/zhao/Death_v5.ogg",
			"game/audio/zhao/Death_v6.ogg",
			"game/audio/zhao/Idle_End_v1.ogg",
			"game/audio/zhao/Idle_End_v2.ogg",
			"game/audio/zhao/Idle_End_v3.ogg",
			"game/audio/zhao/Idle_End_v4.ogg",
			"game/audio/zhao/Idle_v1.ogg",
			"game/audio/zhao/Idle_v2.ogg",
			"game/audio/zhao/Idle_v3.ogg",
			"game/audio/zhao/Idle_v4.ogg",
			"game/audio/zhao/Impact_Attack_AssaultAid_1.ogg",
			"game/audio/zhao/Impact_Attack_AssaultAid_2.ogg",
			"game/audio/zhao/Impact_Attack_AssaultAid_3.ogg",
			"game/audio/zhao/Impact_Attack_AssaultAid_4.ogg",
			"game/audio/zhao/Impact_Attack_AssaultAid_5.ogg",
			"game/audio/zhao/Impact_Attack_Counter_3.ogg",
			"game/audio/zhao/Impact_Attack_Counter_4.ogg",
			"game/audio/zhao/Impact_Attack_Normal_01.ogg",
			"game/audio/zhao/Impact_Attack_Normal_02.ogg",
			"game/audio/zhao/Impact_Attack_Run_End.ogg",
			"game/audio/zhao/Impact_Attack_Rush_1.ogg",
			"game/audio/zhao/Impact_Attack_Rush_2.ogg",
			"game/audio/zhao/Impact_Attack_Rush_3.ogg",
			"game/audio/zhao/Impact_Attack_Rush_4.ogg",
			"game/audio/zhao/Impact_SwitchIn_Attack_3.ogg",
			"game/audio/zhao/Impact_SwitchIn_Attack_Ex_1.ogg",
			"game/audio/zhao/Impact_SwitchIn_Attack_Ex_2.ogg",
			"game/audio/zhao/Impact_SwitchIn_Attack_Ex_3.ogg",
			"game/audio/zhao/Impact_SwitchIn_Attack_Ex_4.ogg",
			"game/audio/zhao/Impact_SwitchIn_Attack_Ex_5.ogg",
			"game/audio/zhao/QTE_v1.ogg",
			"game/audio/zhao/QTE_v2.ogg",
			"game/audio/zhao/QTE_v3.ogg",
			"game/audio/zhao/QTE_v4.ogg",
			"game/audio/zhao/QTE_v5.ogg",
			"game/audio/zhao/Skill_Attack_AssaultAid_1.ogg",
			"game/audio/zhao/Skill_Attack_AssaultAid_2.ogg",
			"game/audio/zhao/Skill_Attack_AssaultAid_3.ogg",
			"game/audio/zhao/Skill_Attack_AssaultAid_4.ogg",
			"game/audio/zhao/Skill_Attack_Counter_3.ogg",
			"game/audio/zhao/Skill_Attack_Rush_1.ogg",
			"game/audio/zhao/Skill_Attack_Rush_2.ogg",
			"game/audio/zhao/Skill_Attack_Rush_3.ogg",
			"game/audio/zhao/Skill_SwitchIn_Attack_Ex_1.ogg",
			"game/audio/zhao/Skill_SwitchIn_Attack_Ex_2.ogg",
			"game/audio/zhao/Skill_SwitchIn_Attack_Ex_3.ogg",
			"game/audio/zhao/Skill_SwitchIn_Attack_Ex_4.ogg",
			"game/audio/zhao/Skill_SwitchIn_Attack_Ex_5.ogg",
			"game/audio/zhao/Skill_SwitchIn_Attack_Ex_Start_v2.ogg",
			"game/audio/zhao/SwitchInAttack_1_v1.ogg",
			"game/audio/zhao/SwitchInAttack_1_v2.ogg",
			"game/audio/zhao/SwitchInAttack_1_v4.ogg",
			"game/audio/zhao/SwitchInAttack_2_v1.ogg",
			"game/audio/zhao/SwitchInAttack_2_v2.ogg",
			"game/audio/zhao/SwitchInAttack_2_v3.ogg",
			"game/audio/zhao/AttackCounter_1_v3.ogg",
			"game/audio/zhao/AttackCounter_1_v4.ogg",
			"game/audio/zhao/AttackCounter_1_v6.ogg",
			"game/audio/zhao/Guard_v1.ogg",
			"game/audio/zhao/Guard_v4.ogg",
			"game/audio/zhao/Impact_Attack_Counter_1.ogg",
			"game/audio/zhao/Impact_Attack_Counter_2.ogg",
			"game/audio/zhao/Impact_Attack_Counter_6.ogg",
			"game/audio/zhao/Impact_SwitchIn_Attack_2.ogg",
			"game/audio/zhao/Impact_SwitchIn_Attack_5.ogg",
			"game/audio/zhao/Parry_2_v1.ogg",
			"game/audio/zhao/Parry_2_v3.ogg",
			"game/audio/zhao/Skill_Attack_Counter_1.ogg",
			"game/audio/zhao/Skill_Attack_Counter_2.ogg",
			"game/audio/zhao/Skill_Attack_Counter_4.ogg",
			"game/audio/zhao/Skill_SwitchIn_Attack_5.ogg",
			"game/audio/zhao/yanagi_ayunan_rush.ogg",
			"game/audio/zhao/suara-ulti-zao-akhir-serangan.ogg",
			"game/audio/zhao/suara-ulti-zao-sayatan-sebelum-dentuman.ogg",
			"game/audio/zhao/parry_aid_heavy_sword_hit_1.ogg",
			"game/audio/Ambience.gd",
			"game/audio/Music.gd",
			"game/audio/ambience/amb_wind_v1.ogg",
			"game/audio/ambience/amb_port_v3.ogg",
			"game/audio/ambience/amb_port_v4.ogg",
			"game/enemies/ThreatFlash.gd",
			"game/enemies/threat_flash.gdshader",
			"game/audio/monsters/CREDITS.txt",
			"game/audio/monsters/complex-corrupted/sfx_Attack_01_A_v1.ogg",
			"game/audio/monsters/complex-corrupted/sfx_Attack_01_A_v2.ogg",
			"game/audio/monsters/complex-corrupted/sfx_Attack_01_B_v1.ogg",
			"game/audio/monsters/complex-corrupted/sfx_Attack_01_B_v2.ogg",
			"game/audio/monsters/complex-corrupted/sfx_Attack_01_B_v3.ogg",
			"game/audio/monsters/complex-corrupted/sfx_Attack_01_B_v4.ogg",
			"game/audio/monsters/complex-corrupted/sfx_Attack_02_A_v1.ogg",
			"game/audio/monsters/complex-corrupted/sfx_Attack_02_A_v2.ogg",
			"game/audio/monsters/complex-corrupted/sfx_Attack_02_B_v1.ogg",
			"game/audio/monsters/complex-corrupted/sfx_Attack_02_B_v2.ogg",
			"game/audio/monsters/complex-corrupted/sfx_Attack_04_H_v1.ogg",
			"game/audio/monsters/complex-corrupted/sfx_Attack_04_H_v2.ogg",
			"game/audio/monsters/complex-corrupted/sfx_Attack_04_R_v1.ogg",
			"game/audio/monsters/complex-corrupted/sfx_Attack_04_R_v2.ogg",
			"game/audio/monsters/complex-corrupted/sfx_Attack_05_L_v1.ogg",
			"game/audio/monsters/complex-corrupted/sfx_Attack_05_L_v2.ogg",
			"game/audio/monsters/complex-corrupted/sfx_Attack_05_R_v1.ogg",
			"game/audio/monsters/complex-corrupted/sfx_Attack_05_R_v2.ogg",
			"game/audio/monsters/complex-corrupted/sfx_Attack_06_v1.ogg",
			"game/audio/monsters/complex-corrupted/sfx_Attack_06_v2.ogg",
			"game/audio/monsters/complex-corrupted/sfx_Attack_08_v1.ogg",
			"game/audio/monsters/complex-corrupted/sfx_Attack_08_v2.ogg",
			"game/audio/monsters/complex-corrupted/sfx_Attack_Turn_01_v1.ogg",
			"game/audio/monsters/complex-corrupted/sfx_Attack_Turn_01_v2.ogg",
			"game/audio/monsters/complex-corrupted/sfx_Attack_Turn_02_v1.ogg",
			"game/audio/monsters/complex-corrupted/sfx_Attack_Turn_02_v2.ogg",
			"game/audio/monsters/complex-corrupted/sfx_ChangePhase.ogg",
			"game/audio/monsters/complex-corrupted/sfx_ChangePhase_Attack.ogg",
			"game/audio/monsters/complex-corrupted/sfx_ChangePhase_L.ogg",
			"game/audio/monsters/complex-corrupted/suara_Born_01_Weak.ogg",
			"game/audio/monsters/complex-corrupted/suara_ChangePhase.ogg",
			"game/audio/monsters/complex-corrupted/suara_Common_v1.ogg",
			"game/audio/monsters/complex-corrupted/suara_Common_v2.ogg",
			"game/audio/monsters/complex-corrupted/suara_Common_v3.ogg",
			"game/audio/monsters/complex-corrupted/suara_Common_v4.ogg",
			"game/audio/monsters/complex-corrupted/suara_Common_v5.ogg",
			"game/audio/monsters/dullahan/sfx_Attack_01_01.ogg",
			"game/audio/monsters/dullahan/sfx_Attack_01_02.ogg",
			"game/audio/monsters/dullahan/sfx_Attack_01_03.ogg",
			"game/audio/monsters/dullahan/sfx_Attack_02_1.ogg",
			"game/audio/monsters/dullahan/sfx_Attack_02_2.ogg",
			"game/audio/monsters/dullahan/sfx_Attack_03.ogg",
			"game/audio/monsters/dullahan/sfx_Attack_04_01_1.ogg",
			"game/audio/monsters/dullahan/sfx_Attack_04_01_2.ogg",
			"game/audio/monsters/dullahan/sfx_Attack_04_02_1.ogg",
			"game/audio/monsters/dullahan/sfx_Attack_04_02_2.ogg",
			"game/audio/monsters/dullahan/sfx_Attack_04_02_3.ogg",
			"game/audio/monsters/dullahan/sfx_Attack_04_03.ogg",
			"game/audio/monsters/dullahan/sfx_Attack_05_1.ogg",
			"game/audio/monsters/dullahan/sfx_Attack_05_2.ogg",
			"game/audio/monsters/dullahan/sfx_Attack_05_3.ogg",
			"game/audio/monsters/dullahan/sfx_Attack_06_01.ogg",
			"game/audio/monsters/dullahan/sfx_Attack_06_02_1.ogg",
			"game/audio/monsters/dullahan/sfx_Attack_06_02_2.ogg",
			"game/audio/monsters/dullahan/sfx_Death_Back_B.ogg",
			"game/audio/monsters/dullahan/sfx_Hurt_L_End_v1.ogg",
			"game/audio/monsters/dullahan/sfx_Hurt_L_End_v2.ogg",
			"game/audio/monsters/dullahan/sfx_Hurt_L_End_v3.ogg",
			"game/audio/monsters/dullahan/sfx_Hurt_L_End_v4.ogg",
			"game/audio/monsters/dullahan/sfx_Hurt_L_v1.ogg",
			"game/audio/monsters/dullahan/sfx_Hurt_L_v2.ogg",
			"game/audio/monsters/dullahan/sfx_Hurt_L_v3.ogg",
			"game/audio/monsters/dullahan/sfx_Hurt_L_v4.ogg",
			"game/audio/monsters/dullahan/sfx_Skill_01.ogg",
			"game/audio/monsters/dullahan/sfx_Skill_01_Counter_1.ogg",
			"game/audio/monsters/dullahan/sfx_Skill_01_Counter_2.ogg",
			"game/audio/monsters/dullahan/sfx_Skill_01_Revenge_1.ogg",
			"game/audio/monsters/dullahan/sfx_Skill_01_Revenge_2.ogg",
			"game/audio/monsters/necalevia/air_ancang.ogg",
			"game/audio/monsters/necalevia/air_bola_besar.ogg",
			"game/audio/monsters/necalevia/air_gelombang.ogg",
			"game/audio/monsters/necalevia/air_kena_v1.ogg",
			"game/audio/monsters/necalevia/air_kena_v2.ogg",
			"game/audio/monsters/necalevia/air_kena_v3.ogg",
			"game/audio/monsters/necalevia/air_ledakan.ogg",
			"game/audio/monsters/necalevia/air_marah.ogg",
			"game/audio/monsters/necalevia/air_pecah_v1.ogg",
			"game/audio/monsters/necalevia/air_pecah_v2.ogg",
			"game/audio/monsters/necalevia/air_semburan.ogg",
			"game/audio/monsters/necalevia/air_tembak_v1.ogg",
			"game/audio/monsters/necalevia/air_tembak_v2.ogg",
			"game/audio/monsters/necalevia/air_tembak_v3.ogg",
			"game/audio/monsters/necalevia/necalevia-die.ogg",
			"game/audio/monsters/necalevia/necalevia-select.ogg",
			"game/audio/monsters/dullahan/suara_Attack_01_03_Explode_Start_v1.ogg",
			"game/audio/monsters/dullahan/suara_Attack_01_03_Explode_Start_v2.ogg",
			"game/audio/monsters/dullahan/suara_Die_v1.ogg",
			"game/audio/monsters/dullahan/suara_Die_v2.ogg",
		],
	},
}

const CODE_EXTENSIONS := ["gd", "tscn", "gdshader", "gdshaderinc"]
const CODE_ORDER := 100
const PATCH_ORDER := {
	"animations": 110, "character_art": 120, "enemy_art": 130,
	"world_art": 140, "kitmodels": 145, "ui_art": 150, "sounds": 160,
	"dullahan": 170, "monster_sounds": 180, "hud_art": 190,
	"counter": 200, "ultimate": 210, "water_monster": 220, "station": 230, "railway": 240,
}
const ULTIMATE_FILES := [
	"SwitchIn_Attack_Ex_Start", "SwitchIn_Attack_Ex", "SwitchIn_Attack_Ex_End", "Attack_Branch_01_Start", "Attack_Branch_01_End", "Attack_Branch_02",
	"yanagi_ayunan_rush", "suara-ulti-zao-akhir-serangan", "suara-ulti-zao-sayatan-sebelum-dentuman", "parry_aid_heavy_sword_hit_1",
	"amb_wind_v1", "amb_port_v3", "amb_port_v4",
]
const COUNTER_FILES := [
	"Attack_Counter_01", "Attack_Counter_01_End", "Evade_Front_01", "ParryAid_H", "ParryAid_H_End", "ParryAid_Start", "AttackCounter_1_v3", "AttackCounter_1_v4", "AttackCounter_1_v6", "Guard_v1", "Guard_v4", "Impact_Attack_Counter_1", "Impact_Attack_Counter_2", "Impact_Attack_Counter_6", "Impact_SwitchIn_Attack_2", "Impact_SwitchIn_Attack_5", "Parry_2_v1", "Parry_2_v3", "Skill_Attack_Counter_1", "Skill_Attack_Counter_2", "Skill_Attack_Counter_4", "Skill_SwitchIn_Attack_5",
]

var base_path := ""
var base_dir := ""
var game_dir := ""
var out_dir := ""
var private_key_path := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var a := String(arg)
		if a.begins_with("--game-dir="):
			game_dir = a.substr("--game-dir=".length())
		elif a.begins_with("--out="):
			out_dir = a.substr("--out=".length())
		elif a.begins_with("--private-key="):
			private_key_path = a.substr("--private-key=".length())
		elif a.begins_with("--base="):
			base_path = a.substr("--base=".length())
		elif a.begins_with("--base-dir="):
			base_dir = a.substr("--base-dir=".length())
	if game_dir == "" or out_dir == "":
		printerr("Butuh --game-dir= dan --out=")
		get_tree().quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out_dir.path_join("packs"))
	DirAccess.make_dir_recursive_absolute(out_dir.path_join("manifests"))
	if base_path != "":
		get_tree().quit(0 if _build_on_base() else 1)
		return
	_build_all()
	get_tree().quit(0)


static func is_code(rel: String) -> bool:
	return rel.get_extension() in CODE_EXTENSIONS


static func all_files() -> Array:
	var seen := {}
	for name in PACK_FILES:
		for rel in PACK_FILES[name]["files"]:
			seen[rel] = true
	return seen.keys()


static func part_of(rel: String) -> String:
	# The parry, the counter and the perfect dodge came later than the other clips
	# and sounds of hers; in a part of their own those are not sent again.
	if rel.get_file().get_basename() in COUNTER_FILES:
		return "counter"
	if rel.get_file().get_basename() in ULTIMATE_FILES:
		return "ultimate"
	if rel.begins_with("game/characters/zhao/animations/"):
		return "animations"
	if rel.begins_with("game/characters/ui/") or rel.begins_with("game/assets/") or rel.begins_with("game/ui/"):
		return "ui_art"
	# Later additions have their own parts, so older ones are not sent again.
	if rel.begins_with("game/hud/"):
		return "hud_art"
	if rel.contains("/necalevia/") or rel.ends_with("/WaterMonster.glb"):
		return "water_monster"
	if rel.begins_with("game/audio/monsters/"):
		return "monster_sounds"
	if rel.begins_with("game/enemies/") and rel.contains("Dullahan"):
		return "dullahan"
	if rel.begins_with("game/audio/"):
		return "sounds"
	if rel.begins_with("game/enemies/"):
		return "enemy_art"
	if rel.begins_with("game/world/kitmodels/"):
		return "kitmodels"
	if rel.begins_with("game/world/railway/"):
		return "railway"
	if rel.begins_with("game/world/station/"):
		return "station"
	if rel.begins_with("game/world/"):
		return "world_art"
	return "character_art"


func _code_pack(tag: String) -> Dictionary:
	return _write_pack("code", tag, all_files().filter(is_code), CODE_ORDER,
		{"code/stamp.txt": "stamp code v1.0.0\n"})


## Release build: published packs unchanged + code + patches for changed assets.
func _build_on_base() -> bool:
	var base := Util.read_json(base_path)
	var known: Dictionary = base.get("files", {})
	var packs := {}
	for pkg in base.get("packages", []):
		var file_name := String(pkg["file"])
		var target := out_dir.path_join("packs").path_join(file_name)
		if DirAccess.copy_absolute(base_dir.path_join(file_name), target) != OK \
				or Hasher.sha256_file(target) != String(pkg["sha256"]):
			printerr("Paket dasar hilang atau berubah: %s" % file_name)
			return false
		packs[pkg["name"]] = {
			"name": pkg["name"], "url": "packs/" + file_name, "size": int(pkg["size"]),
			"sha256": pkg["sha256"], "load_order": int(pkg["load_order"]),
		}
		print("[FIXTURES] %s  dasar, tidak berubah" % file_name)
	if packs.size() != PACK_FILES.size():
		printerr("Daftar paket dasar tidak lengkap.")
		return false
	packs["code"] = _code_pack("100")
	var changed := {}
	for rel in all_files():
		if is_code(rel) or Hasher.sha256_file(game_dir.path_join(rel)) == String(known.get(rel, "")):
			continue
		var part := part_of(rel)
		if not changed.has(part):
			changed[part] = []
		changed[part].append(rel)
	for part in changed:
		print("[FIXTURES] aset berubah (%s): %s" % [part, ", ".join(changed[part])])
		packs["patch_" + part] = _write_pack("patch_" + part, "100", changed[part], PATCH_ORDER[part], {})
	for name in packs:
		if packs[name].is_empty():
			return false
	_write_manifest("v100", "1.0.0", 1, packs, ["Rilis."])
	return true


func _build_all() -> void:
	# ---- v1.0.0 -------------------------------------------------------------
	var v100 := {}
	for name in PACK_FILES.keys():
		var extra := {"%s/stamp.txt" % name: "stamp %s v1.0.0\n" % name}
		if name == "audio":
			extra["audio/silence.txt"] = "placeholder audio payload for the demo pack\n"
		v100[name] = _pack(name, "100", extra)
	v100["code"] = _code_pack("100")
	_write_manifest("v100", "1.0.0", 1, v100, [
		"Rilis pertama: enam paket aset dan satu paket kode.",
		"Dunia contoh dimuat dari paket, bukan dari APK.",
	])

	# ---- v1.1.0 : only characters.pck changes -------------------------------
	var v110 := v100.duplicate(true)
	v110["characters"] = _pack("characters", "110",
		{"characters/stamp.txt": "stamp characters v1.1.0\n"})
	_write_manifest("v110", "1.1.0", 1, v110, [
		"Rambut dan jubah karakter diperbarui.",
		"Update ini hanya mengunduh characters.pck.",
	])

	# ---- v1.2.0 : core.pck ships a deliberately broken boot -----------------
	var v120 := v110.duplicate(true)
	v120["core"] = _pack("core", "120", {"game/FAIL_BOOT": "boom\n"})
	_write_manifest("v120_broken", "1.2.0", 1, v120, [
		"Uji rollback: paket core sengaja rusak.",
	])

	# ---- bad hash manifest --------------------------------------------------
	var bad := v110.duplicate(true)
	var ch: Dictionary = bad["characters"].duplicate(true)
	var h := String(ch["sha256"])
	h = ("0" if h[0] != "0" else "1") + h.substr(1)
	ch["sha256"] = h
	bad["characters"] = ch
	_write_manifest("v110_badhash", "1.1.0", 1, bad, ["Uji hash rusak."])

	# ---- launcher too old ---------------------------------------------------
	_write_manifest("v100_toonew", "1.0.0", 99, v100, ["Uji min_launcher_version."])

	# ---- slow single-pack manifest (resume test) ----------------------------
	var slow := {}
	var slow_pack := _pack("world", "slow", {
		"world/stamp.txt": "stamp world slow\n",
	}, "/slow/packs/")
	slow["world"] = slow_pack
	_write_manifest("slow", "2.0.0", 1, slow, ["Uji jeda & lanjut unduhan."])

	# ---- signed manifest ----------------------------------------------------
	if private_key_path != "":
		_write_manifest("v100_signed", "1.0.0", 1, v100, [
			"Manifest bertanda tangan.",
		], true)
		_write_manifest("v100_badsig", "1.0.0", 1, v100, [
			"Manifest dengan tanda tangan rusak.",
		], true, true)

	print("[FIXTURES] selesai di %s" % out_dir)


func _pack(name: String, tag: String, extra_files: Dictionary,
		url_prefix: String = "packs/") -> Dictionary:
	var spec: Dictionary = PACK_FILES[name]
	return _write_pack(name, tag, spec["files"], int(spec["order"]), extra_files, url_prefix)


## The dest_files of a .import file: the res:// paths its imported data lives at.
static func _import_dests(text: String) -> Array:
	var out := []
	var m := RegEx.new()
	m.compile("dest_files=\\[(.*?)\\]")
	var r := m.search(text)
	if r != null:
		var q := RegEx.new()
		q.compile("\"([^\"]+)\"")
		for s in q.search_all(r.get_string(1)):
			out.append(s.get_string(1))
	return out


func _write_pack(name: String, tag: String, files: Array, order: int,
		extra_files: Dictionary, url_prefix: String = "packs/") -> Dictionary:
	var file_name := "%s_%s.pck" % [name, tag]
	var pck_path := out_dir.path_join("packs").path_join(file_name)
	var pck := PCKPacker.new()
	if pck.pck_start(pck_path, 32) != OK:
		printerr("pck_start gagal: %s" % pck_path)
		return {}
	for rel in files:
		var src := game_dir.path_join(rel)
		if not FileAccess.file_exists(src):
			printerr("Hilang: %s" % src)
			continue
		pck.add_file("res://" + rel, src)
		# The Vefects zap materials reference their textures as ext_resources, so
		# the runtime loader must resolve them: pack the import remap and the
		# imported .ctex files next to the raw PNGs, like an exported game does.
		# (Every other packed texture in this game is loaded in code from raw
		# bytes; the zap scenes are the first to need loader-resolved textures.)
		if rel.begins_with("Vefects/Zap VFX/VFX/Zap/Textures/") and rel.ends_with(".png"):
			var import_path := src + ".import"
			if FileAccess.file_exists(import_path):
				pck.add_file("res://" + rel + ".import", import_path)
				for dest in _import_dests(FileAccess.get_file_as_string(import_path)):
					var dest_file := game_dir.path_join(dest.trim_prefix("res://"))
					if FileAccess.file_exists(dest_file):
						pck.add_file(dest, dest_file)
	for target in extra_files.keys():
		var data := String(extra_files[target]).to_utf8_buffer()
		# write a scratch file so add_file can stay the single code path
		var scratch := out_dir.path_join("_scratch.bin")
		var f := FileAccess.open(scratch, FileAccess.WRITE)
		f.store_buffer(data)
		f.flush()
		f = null
		pck.add_file("res://game/" + String(target), scratch)
	pck.flush()

	var size := Util.file_size(pck_path)
	var sha := Hasher.sha256_file(pck_path)
	print("[FIXTURES] %s  %s  %s" % [file_name, Util.human_size(size), sha.substr(0, 12)])
	return {
		"name": name,
		"url": url_prefix + file_name,
		"size": size,
		"sha256": sha,
		"load_order": order,
	}


func _write_manifest(tag: String, version: String, min_launcher: int,
		packs: Dictionary, changelog: Array, sign: bool = false,
		corrupt_signature: bool = false) -> void:
	var entries: Array = []
	for name in packs.keys():
		var p: Dictionary = packs[name]
		if p.is_empty():
			continue
		entries.append(p)
	var data := {
		"schema": 1,
		"game": Cfg.GAME_ID,
		"version": version,
		"min_launcher_version": min_launcher,
		"released_at": Util.now_iso(),
		"main_scene": "res://game/Main.tscn",
		"changelog": changelog,
		"packages": entries,
	}
	var text := JSON.stringify(data, "  ")
	var path := out_dir.path_join("manifests").path_join(tag + ".json")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.flush()
	f = null
	if sign:
		if not FileAccess.file_exists(private_key_path):
			printerr("Kunci privat tidak ada: %s" % private_key_path)
		else:
			var key := CryptoKey.new()
			if key.load_from_string(FileAccess.get_file_as_string(private_key_path)) != OK:
				printerr("Kunci privat tidak valid.")
			else:
				var digest := Manifest.digest_bytes(text.to_utf8_buffer())
				var sig := Crypto.new().sign(HashingContext.HASH_SHA256, digest, key)
				if corrupt_signature and sig.size() > 8:
					sig[4] = (sig[4] + 1) % 256
				var sf := FileAccess.open(path + ".sig", FileAccess.WRITE)
				sf.store_string(Marshalls.raw_to_base64(sig))
				sf.flush()
				sf = null
				print("[FIXTURES] tanda tangan %s (%d bita)%s" % [
					tag, sig.size(), " RUSAK" if corrupt_signature else ""])
	# release-folder layout: version.json sits next to packs/
	var root_copy := out_dir.path_join(tag + ".json")
	var rf := FileAccess.open(root_copy, FileAccess.WRITE)
	rf.store_string(text)
	rf.flush()
	rf = null
	if sign and FileAccess.file_exists(path + ".sig"):
		DirAccess.copy_absolute(path + ".sig", root_copy + ".sig")
	print("[FIXTURES] manifest %s -> %s (+ root copy)" % [tag, path])

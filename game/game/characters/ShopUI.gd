extends Control
## The shop, top right beside her axe: the whole Medieval Village kit,
## piece by piece, bought with the wood and stone gathered by farming.
## A bought piece goes straight into the backpack. Prices are paced so a
## piece of work takes a little gathering: a wooden wall is 12 wood (one
## felled tree pays 18), a fence half of that, stonework priced by the
## stone a few rocks pay out. Finer pieces (stairs, corners, roofs,
## props) need her level to rise first: experience comes from chopping,
## mining and defeating monsters, and the bar at the panel's top shows
## where she stands.

const STYLE = preload("res://game/characters/HudStyle.gd")
const ITEM_ART := preload("res://game/characters/ItemArt.gd")
const WOOD_ICON := "res://game/ui/icons/icon_wood.png"
const STONE_ICON := "res://game/ui/icons/icon_stone.png"

const CATALOG := [
	{"id": "fence", "name": "Pagar Kayu", "wood": 6, "stone": 0, "level": 1},
	{"id": "wood_wall", "name": "Dinding Kayu", "wood": 12, "stone": 0, "level": 1},
	{"id": "gate", "name": "Pintu Kayu", "wood": 14, "stone": 2, "level": 1},
	{"id": "stone_wall", "name": "Tembok Batu", "wood": 0, "stone": 10, "level": 1},
	{"id": "crate", "name": "Peti Kayu", "wood": 4, "stone": 0, "level": 1},
	{"id": "floor_brick", "name": "Lantai Bata", "wood": 4, "stone": 8, "level": 2},
	{"id": "floor_redbrick", "name": "Lantai Bata Merah", "wood": 4, "stone": 8, "level": 2},
	{"id": "floor_unevenbrick", "name": "Lantai Bata Kasar", "wood": 4, "stone": 8, "level": 2},
	{"id": "floor_wooddark", "name": "Lantai Kayu Gelap", "wood": 8, "stone": 0, "level": 2},
	{"id": "floor_wooddark_half1", "name": "Lantai Kayu Gelap Setengah 1", "wood": 8, "stone": 0, "level": 2},
	{"id": "floor_wooddark_half2", "name": "Lantai Kayu Gelap Setengah 2", "wood": 8, "stone": 0, "level": 2},
	{"id": "floor_wooddark_half3", "name": "Lantai Kayu Gelap Setengah 3", "wood": 8, "stone": 0, "level": 2},
	{"id": "floor_wooddark_overhangcorner", "name": "Lantai Kayu Gelap Overhang Sudut", "wood": 10, "stone": 4, "level": 2},
	{"id": "floor_wooddark_overhangcorner2", "name": "Lantai Kayu Gelap Overhang Sudut 2", "wood": 10, "stone": 4, "level": 2},
	{"id": "floor_woodlight", "name": "Lantai Kayu Terang", "wood": 8, "stone": 0, "level": 2},
	{"id": "floor_woodlight_overhangcorner", "name": "Lantai Kayu Terang Overhang Sudut", "wood": 10, "stone": 4, "level": 2},
	{"id": "floor_woodlight_overhangcorner2", "name": "Lantai Kayu Terang Overhang Sudut 2", "wood": 10, "stone": 4, "level": 2},
	{"id": "stair_interior_rails", "name": "Tangga Dalam Rel", "wood": 16, "stone": 6, "level": 3},
	{"id": "stair_interior_simple", "name": "Tangga Dalam Sederhana", "wood": 12, "stone": 4, "level": 3},
	{"id": "stair_interior_solid", "name": "Tangga Dalam Kokoh", "wood": 12, "stone": 4, "level": 3},
	{"id": "stair_interior_solidextended", "name": "Tangga Dalam Kokoh Panjang", "wood": 16, "stone": 6, "level": 3},
	{"id": "stairs_exterior_nofirststep", "name": "Tangga Luar No First Step", "wood": 12, "stone": 4, "level": 3},
	{"id": "stairs_exterior_platform", "name": "Tangga Luar Platform", "wood": 16, "stone": 6, "level": 3},
	{"id": "stairs_exterior_platform45", "name": "Tangga Luar Platform 45", "wood": 16, "stone": 6, "level": 3},
	{"id": "stairs_exterior_platform45clean", "name": "Tangga Luar Platform 45 Bersih", "wood": 16, "stone": 6, "level": 3},
	{"id": "stairs_exterior_platformu", "name": "Tangga Luar Platform", "wood": 16, "stone": 6, "level": 3},
	{"id": "stairs_exterior_sideplatform", "name": "Tangga Luar Samping Platform", "wood": 16, "stone": 6, "level": 3},
	{"id": "stairs_exterior_sides", "name": "Tangga Luar Sides", "wood": 12, "stone": 4, "level": 3},
	{"id": "stairs_exterior_sides45", "name": "Tangga Luar Sides 45", "wood": 12, "stone": 4, "level": 3},
	{"id": "stairs_exterior_sidesu", "name": "Tangga Luar Sides", "wood": 12, "stone": 4, "level": 3},
	{"id": "stairs_exterior_singleside", "name": "Tangga Luar Satu Samping", "wood": 12, "stone": 4, "level": 3},
	{"id": "stairs_exterior_singlesidethick", "name": "Tangga Luar Satu Samping Tebal", "wood": 12, "stone": 4, "level": 3},
	{"id": "stairs_exterior_straight", "name": "Tangga Luar Lurus", "wood": 12, "stone": 4, "level": 3},
	{"id": "stairs_exterior_straight_center", "name": "Tangga Luar Lurus Tengah", "wood": 12, "stone": 4, "level": 3},
	{"id": "stairs_exterior_straight_l", "name": "Tangga Luar Lurus", "wood": 12, "stone": 4, "level": 3},
	{"id": "stairs_exterior_straight_r", "name": "Tangga Luar Lurus", "wood": 12, "stone": 4, "level": 3},
	{"id": "window_roof_thin", "name": "Jendela Atap Tipis", "wood": 12, "stone": 4, "level": 3},
	{"id": "window_roof_wide", "name": "Jendela Atap Lebar", "wood": 12, "stone": 4, "level": 3},
	{"id": "window_thin_flat1", "name": "Jendela Tipis Datar 1", "wood": 8, "stone": 2, "level": 3},
	{"id": "window_thin_round1", "name": "Jendela Tipis Bulat 1", "wood": 8, "stone": 2, "level": 3},
	{"id": "window_wide_flat1", "name": "Jendela Lebar Datar 1", "wood": 10, "stone": 2, "level": 3},
	{"id": "window_wide_round1", "name": "Jendela Lebar Bulat 1", "wood": 10, "stone": 2, "level": 3},
	{"id": "windowshutters_thin_flat_closed", "name": "Jendela Daun Tipis Datar Tertutup", "wood": 8, "stone": 2, "level": 3},
	{"id": "windowshutters_thin_flat_open", "name": "Jendela Daun Tipis Datar Terbuka", "wood": 8, "stone": 2, "level": 3},
	{"id": "windowshutters_thin_round_closed", "name": "Jendela Daun Tipis Bulat Tertutup", "wood": 8, "stone": 2, "level": 3},
	{"id": "windowshutters_thin_round_open", "name": "Jendela Daun Tipis Bulat Terbuka", "wood": 8, "stone": 2, "level": 3},
	{"id": "windowshutters_wide_flat_closed", "name": "Jendela Daun Lebar Datar Tertutup", "wood": 8, "stone": 2, "level": 3},
	{"id": "windowshutters_wide_flat_open", "name": "Jendela Daun Lebar Datar Terbuka", "wood": 8, "stone": 2, "level": 3},
	{"id": "windowshutters_wide_round_closed", "name": "Jendela Daun Lebar Bulat Tertutup", "wood": 8, "stone": 2, "level": 3},
	{"id": "windowshutters_wide_round_open", "name": "Jendela Daun Lebar Bulat Terbuka", "wood": 8, "stone": 2, "level": 3},
	{"id": "balcony_cross_corner", "name": "Balkon Cross Sudut", "wood": 16, "stone": 6, "level": 4},
	{"id": "balcony_cross_straight", "name": "Balkon Cross Lurus", "wood": 16, "stone": 6, "level": 4},
	{"id": "balcony_simple_corner", "name": "Balkon Sederhana Sudut", "wood": 16, "stone": 6, "level": 4},
	{"id": "balcony_simple_straight", "name": "Balkon Sederhana Lurus", "wood": 16, "stone": 6, "level": 4},
	{"id": "door_1_round", "name": "Pintu 1 Bulat", "wood": 18, "stone": 6, "level": 4},
	{"id": "door_2_flat", "name": "Pintu 2 Datar", "wood": 18, "stone": 6, "level": 4},
	{"id": "door_2_round", "name": "Pintu 2 Bulat", "wood": 18, "stone": 6, "level": 4},
	{"id": "doorframe_flat_brick", "name": "Rangka Pintu Datar Bata", "wood": 6, "stone": 10, "level": 4},
	{"id": "doorframe_flat_wooddark", "name": "Rangka Pintu Datar Kayu Gelap", "wood": 12, "stone": 2, "level": 4},
	{"id": "doorframe_round_brick", "name": "Rangka Pintu Bulat Bata", "wood": 6, "stone": 10, "level": 4},
	{"id": "doorframe_round_wooddark", "name": "Rangka Pintu Bulat Kayu Gelap", "wood": 12, "stone": 2, "level": 4},
	{"id": "overhang_plaster_corner", "name": "Overhang Plaster Sudut", "wood": 14, "stone": 6, "level": 4},
	{"id": "overhang_plaster_corner_front", "name": "Overhang Plaster Sudut Depan", "wood": 14, "stone": 6, "level": 4},
	{"id": "overhang_plaster_long", "name": "Overhang Plaster Panjang", "wood": 14, "stone": 6, "level": 4},
	{"id": "overhang_plaster_short", "name": "Overhang Plaster Pendek", "wood": 14, "stone": 6, "level": 4},
	{"id": "overhang_roof_plaster", "name": "Overhang Atap Plaster", "wood": 14, "stone": 6, "level": 4},
	{"id": "overhang_roof_unevenbricks", "name": "Overhang Atap Bata Kasar s", "wood": 14, "stone": 6, "level": 4},
	{"id": "overhang_roofincline_plaster", "name": "Overhang Kemiringan Atap Plaster", "wood": 18, "stone": 8, "level": 4},
	{"id": "overhang_roofincline_unevenbricks", "name": "Overhang Kemiringan Atap Bata Kasar s", "wood": 18, "stone": 8, "level": 4},
	{"id": "overhang_side_plaster_long_l", "name": "Overhang Samping Plaster Panjang", "wood": 14, "stone": 6, "level": 4},
	{"id": "overhang_side_plaster_long_r", "name": "Overhang Samping Plaster Panjang", "wood": 14, "stone": 6, "level": 4},
	{"id": "overhang_side_plaster_short_l", "name": "Overhang Samping Plaster Pendek", "wood": 14, "stone": 6, "level": 4},
	{"id": "overhang_side_plaster_short_r", "name": "Overhang Samping Plaster Pendek", "wood": 14, "stone": 6, "level": 4},
	{"id": "overhang_side_unevenbrick_long_l", "name": "Overhang Samping Bata Kasar Panjang", "wood": 14, "stone": 6, "level": 4},
	{"id": "overhang_side_unevenbrick_long_r", "name": "Overhang Samping Bata Kasar Panjang", "wood": 14, "stone": 6, "level": 4},
	{"id": "overhang_side_unevenbrick_short_l", "name": "Overhang Samping Bata Kasar Pendek", "wood": 14, "stone": 6, "level": 4},
	{"id": "overhang_side_unevenbrick_short_r", "name": "Overhang Samping Bata Kasar Pendek", "wood": 14, "stone": 6, "level": 4},
	{"id": "overhang_unevenbrick_corner", "name": "Overhang Bata Kasar Sudut", "wood": 14, "stone": 6, "level": 4},
	{"id": "overhang_unevenbrick_corner_front", "name": "Overhang Bata Kasar Sudut Depan", "wood": 14, "stone": 6, "level": 4},
	{"id": "overhang_unevenbrick_long", "name": "Overhang Bata Kasar Panjang", "wood": 14, "stone": 6, "level": 4},
	{"id": "overhang_unevenbrick_short", "name": "Overhang Bata Kasar Pendek", "wood": 14, "stone": 6, "level": 4},
	{"id": "prop_support", "name": "Penopang", "wood": 10, "stone": 2, "level": 4},
	{"id": "wall_arch", "name": "Dinding Lengkung", "wood": 20, "stone": 12, "level": 4},
	{"id": "wall_bottomcover", "name": "Dinding Penutup Bawah", "wood": 10, "stone": 4, "level": 4},
	{"id": "wall_plaster_door_flat", "name": "Dinding Plaster Pintu Datar", "wood": 18, "stone": 10, "level": 4},
	{"id": "wall_plaster_door_round", "name": "Dinding Plaster Pintu Bulat", "wood": 18, "stone": 10, "level": 4},
	{"id": "wall_plaster_door_roundinset", "name": "Dinding Plaster Pintu Bulat Sisip", "wood": 18, "stone": 10, "level": 4},
	{"id": "wall_plaster_straight", "name": "Dinding Plaster Lurus", "wood": 14, "stone": 6, "level": 4},
	{"id": "wall_plaster_straight_base", "name": "Dinding Plaster Lurus Dasar", "wood": 14, "stone": 6, "level": 4},
	{"id": "wall_plaster_straight_l", "name": "Dinding Plaster Lurus", "wood": 14, "stone": 6, "level": 4},
	{"id": "wall_plaster_straight_r", "name": "Dinding Plaster Lurus", "wood": 14, "stone": 6, "level": 4},
	{"id": "wall_plaster_window_thin_round", "name": "Dinding Plaster Jendela Tipis Bulat", "wood": 16, "stone": 10, "level": 4},
	{"id": "wall_plaster_window_wide_flat", "name": "Dinding Plaster Jendela Lebar Datar", "wood": 16, "stone": 10, "level": 4},
	{"id": "wall_plaster_window_wide_flat2", "name": "Dinding Plaster Jendela Lebar Datar 2", "wood": 16, "stone": 10, "level": 4},
	{"id": "wall_plaster_window_wide_round", "name": "Dinding Plaster Jendela Lebar Bulat", "wood": 16, "stone": 10, "level": 4},
	{"id": "wall_unevenbrick_door_flat", "name": "Dinding Bata Kasar Pintu Datar", "wood": 18, "stone": 10, "level": 4},
	{"id": "wall_unevenbrick_door_round", "name": "Dinding Bata Kasar Pintu Bulat", "wood": 18, "stone": 10, "level": 4},
	{"id": "wall_unevenbrick_window_thin_round", "name": "Dinding Bata Kasar Jendela Tipis Bulat", "wood": 16, "stone": 10, "level": 4},
	{"id": "wall_unevenbrick_window_wide_flat", "name": "Dinding Bata Kasar Jendela Lebar Datar", "wood": 16, "stone": 10, "level": 4},
	{"id": "wall_unevenbrick_window_wide_round", "name": "Dinding Bata Kasar Jendela Lebar Bulat", "wood": 16, "stone": 10, "level": 4},
	{"id": "corner_exterior_brick", "name": "Sudut Luar Bata", "wood": 20, "stone": 12, "level": 5},
	{"id": "corner_exterior_topdown", "name": "Sudut Luar Atas Bawah", "wood": 20, "stone": 12, "level": 5},
	{"id": "corner_exterior_toponly", "name": "Sudut Luar Atas Saja", "wood": 20, "stone": 12, "level": 5},
	{"id": "corner_exterior_wood", "name": "Sudut Luar Kayu", "wood": 20, "stone": 12, "level": 5},
	{"id": "corner_exteriorwide_brick", "name": "Sudut Luar Lebar Bata", "wood": 20, "stone": 12, "level": 5},
	{"id": "corner_exteriorwide_wood", "name": "Sudut Luar Lebar Kayu", "wood": 20, "stone": 12, "level": 5},
	{"id": "corner_interior_big", "name": "Sudut Dalam Besar", "wood": 24, "stone": 14, "level": 5},
	{"id": "corner_interior_small", "name": "Sudut Dalam Kecil", "wood": 16, "stone": 10, "level": 5},
	{"id": "door_4_flat", "name": "Pintu 4 Datar", "wood": 22, "stone": 8, "level": 5},
	{"id": "door_4_round", "name": "Pintu 4 Bulat", "wood": 22, "stone": 8, "level": 5},
	{"id": "door_8_flat", "name": "Pintu 8 Datar", "wood": 26, "stone": 10, "level": 5},
	{"id": "door_8_round", "name": "Pintu 8 Bulat", "wood": 26, "stone": 10, "level": 5},
	{"id": "roof_2x4_roundtile", "name": "Atap 2x4 Genteng Bulat", "wood": 18, "stone": 10, "level": 6},
	{"id": "roof_dormer_roundtile", "name": "Atap Dormer Genteng Bulat", "wood": 30, "stone": 16, "level": 6},
	{"id": "roof_front_brick2", "name": "Atap Depan Bata 2", "wood": 12, "stone": 10, "level": 6},
	{"id": "roof_front_brick4", "name": "Atap Depan Bata 4", "wood": 14, "stone": 14, "level": 6},
	{"id": "roof_front_brick4_half_l", "name": "Atap Depan Bata 4 Setengah", "wood": 8, "stone": 8, "level": 6},
	{"id": "roof_front_brick4_half_r", "name": "Atap Depan Bata 4 Setengah", "wood": 8, "stone": 8, "level": 6},
	{"id": "roof_front_brick6", "name": "Atap Depan Bata 6", "wood": 16, "stone": 18, "level": 6},
	{"id": "roof_front_brick6_half_l", "name": "Atap Depan Bata 6 Setengah", "wood": 10, "stone": 11, "level": 6},
	{"id": "roof_front_brick6_half_r", "name": "Atap Depan Bata 6 Setengah", "wood": 10, "stone": 11, "level": 6},
	{"id": "roof_front_brick8", "name": "Atap Depan Bata 8", "wood": 18, "stone": 22, "level": 6},
	{"id": "roof_front_brick8_half_l", "name": "Atap Depan Bata 8 Setengah", "wood": 11, "stone": 13, "level": 6},
	{"id": "roof_front_brick8_half_r", "name": "Atap Depan Bata 8 Setengah", "wood": 11, "stone": 13, "level": 6},
	{"id": "roof_frontsupports", "name": "Atap Penopang Depan", "wood": 12, "stone": 4, "level": 6},
	{"id": "roof_log", "name": "Atap Batang Kayu", "wood": 20, "stone": 6, "level": 6},
	{"id": "roof_modular_roundtiles", "name": "Atap Modular Genteng Bulat", "wood": 28, "stone": 14, "level": 6},
	{"id": "roof_roundtile_2x1", "name": "Atap Genteng Bulat 2x1", "wood": 15, "stone": 9, "level": 6},
	{"id": "roof_roundtile_2x1_long", "name": "Atap Genteng Bulat 2x1 Panjang", "wood": 15, "stone": 9, "level": 6},
	{"id": "roof_roundtiles_4x4", "name": "Atap Genteng Bulat 4x4", "wood": 21, "stone": 13, "level": 6},
	{"id": "roof_roundtiles_4x6", "name": "Atap Genteng Bulat 4x6", "wood": 25, "stone": 15, "level": 6},
	{"id": "roof_roundtiles_4x8", "name": "Atap Genteng Bulat 4x8", "wood": 28, "stone": 18, "level": 6},
	{"id": "roof_roundtiles_6x10", "name": "Atap Genteng Bulat 6x10", "wood": 41, "stone": 26, "level": 6},
	{"id": "roof_roundtiles_6x12", "name": "Atap Genteng Bulat 6x12", "wood": 46, "stone": 30, "level": 6},
	{"id": "roof_roundtiles_6x14", "name": "Atap Genteng Bulat 6x14", "wood": 52, "stone": 33, "level": 6},
	{"id": "roof_roundtiles_6x4", "name": "Atap Genteng Bulat 6x4", "wood": 25, "stone": 15, "level": 6},
	{"id": "roof_roundtiles_6x6", "name": "Atap Genteng Bulat 6x6", "wood": 30, "stone": 19, "level": 6},
	{"id": "roof_roundtiles_6x8", "name": "Atap Genteng Bulat 6x8", "wood": 36, "stone": 22, "level": 6},
	{"id": "roof_roundtiles_8x10", "name": "Atap Genteng Bulat 8x10", "wood": 50, "stone": 32, "level": 6},
	{"id": "roof_roundtiles_8x12", "name": "Atap Genteng Bulat 8x12", "wood": 57, "stone": 37, "level": 6},
	{"id": "roof_roundtiles_8x14", "name": "Atap Genteng Bulat 8x14", "wood": 64, "stone": 42, "level": 6},
	{"id": "roof_roundtiles_8x8", "name": "Atap Genteng Bulat 8x8", "wood": 43, "stone": 27, "level": 6},
	{"id": "roof_support2", "name": "Atap Penopang 2", "wood": 12, "stone": 4, "level": 6},
	{"id": "roof_tower_roundtiles", "name": "Atap Menara Genteng Bulat", "wood": 34, "stone": 18, "level": 6},
	{"id": "roof_wooden_2x1", "name": "Atap Kayu 2x1", "wood": 12, "stone": 2, "level": 6},
	{"id": "roof_wooden_2x1_center", "name": "Atap Kayu 2x1 Tengah", "wood": 12, "stone": 2, "level": 6},
	{"id": "roof_wooden_2x1_center_mirror", "name": "Atap Kayu 2x1 Tengah Cermin", "wood": 12, "stone": 2, "level": 6},
	{"id": "roof_wooden_2x1_corner", "name": "Atap Kayu 2x1 Sudut", "wood": 12, "stone": 2, "level": 6},
	{"id": "roof_wooden_2x1_l", "name": "Atap Kayu 2x1", "wood": 12, "stone": 2, "level": 6},
	{"id": "roof_wooden_2x1_middle", "name": "Atap Kayu 2x1 Middle", "wood": 12, "stone": 2, "level": 6},
	{"id": "roof_wooden_2x1_r", "name": "Atap Kayu 2x1", "wood": 12, "stone": 2, "level": 6},
	{"id": "prop_brick1", "name": "Bata 1", "wood": 0, "stone": 3, "level": 7},
	{"id": "prop_brick2", "name": "Bata 2", "wood": 0, "stone": 3, "level": 7},
	{"id": "prop_brick3", "name": "Bata 3", "wood": 0, "stone": 3, "level": 7},
	{"id": "prop_brick4", "name": "Bata 4", "wood": 0, "stone": 3, "level": 7},
	{"id": "prop_chimney", "name": "Cerobong", "wood": 6, "stone": 12, "level": 7},
	{"id": "prop_chimney2", "name": "Cerobong 2", "wood": 8, "stone": 16, "level": 7},
	{"id": "prop_exteriorborder_corner", "name": "Pembatas Luar Sudut", "wood": 8, "stone": 6, "level": 7},
	{"id": "prop_exteriorborder_straight1", "name": "Pembatas Luar Lurus 1", "wood": 8, "stone": 6, "level": 7},
	{"id": "prop_exteriorborder_straight2", "name": "Pembatas Luar Lurus 2", "wood": 8, "stone": 6, "level": 7},
	{"id": "prop_metalfence_ornament", "name": "Pagar Besi Hiasan", "wood": 8, "stone": 14, "level": 7},
	{"id": "prop_metalfence_simple", "name": "Pagar Besi Sederhana", "wood": 6, "stone": 10, "level": 7},
	{"id": "prop_vine1", "name": "Rambatan 1", "wood": 6, "stone": 0, "level": 7},
	{"id": "prop_vine2", "name": "Rambatan 2", "wood": 6, "stone": 0, "level": 7},
	{"id": "prop_vine4", "name": "Rambatan 4", "wood": 6, "stone": 0, "level": 7},
	{"id": "prop_vine5", "name": "Rambatan 5", "wood": 6, "stone": 0, "level": 7},
	{"id": "prop_vine6", "name": "Rambatan 6", "wood": 6, "stone": 0, "level": 7},
	{"id": "prop_vine9", "name": "Rambatan 9", "wood": 6, "stone": 0, "level": 7},
	{"id": "prop_wagon", "name": "Gerobak", "wood": 32, "stone": 12, "level": 7},
	{"id": "prop_woodenfence_extension1", "name": "Pagar Kayu Sambungan 1", "wood": 5, "stone": 0, "level": 7},
	{"id": "prop_woodenfence_extension2", "name": "Pagar Kayu Sambungan 2", "wood": 5, "stone": 0, "level": 7},
]

var farm
var backpack
var progression

var _font: Font
var _panel_root: Control
var _wood_label: Label
var _stone_label: Label
var _feedback: Label
var _coin_label: Label
var _level_label: Label
var _exp_label: Label
var _level_bar: ProgressBar
var _price_labels: Array = []
var _buy_buttons: Array = []


func _ready() -> void:
	# The HUD root is sized by hand (no anchors): match its size/offset,
	# like the farming UI does. The button anchors to this root's top right.
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	var parent := get_parent()
	if parent is Control:
		size = (parent as Control).size
		position = (parent as Control).position
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = STYLE.font()
	_build_button()
	_build_panel()
	_panel_root.visible = false
	get_viewport().size_changed.connect(_resync)
	if farm != null:
		farm.counts_changed.connect(_on_counts)
		_on_counts(int(farm.get("wood")), int(farm.get("stone")), "")
	if progression != null:
		progression.exp_changed.connect(_on_exp)
		var lv0: int = int(progression.get("level"))
		_on_exp(lv0, int(progression.get("exp")), int(progression.call("xp_to_next", lv0)))


func _resync() -> void:
	var parent := get_parent()
	if parent is Control:
		size = (parent as Control).size
		position = (parent as Control).position


func toggle_panel() -> void:
	if _panel_root.visible:
		close_panel()
	else:
		open_panel()


func open_panel() -> void:
	_refresh_prices()
	_panel_root.visible = true
	_set_player_flag(true)


func close_panel() -> void:
	_panel_root.visible = false
	_set_player_flag(false)


func _set_player_flag(open: bool) -> void:
	var p = backpack.get("player") if backpack != null else null
	if p != null:
		p.set("shop_open", open)


# ------------------------------------------------------------------ button --
func _build_button() -> void:
	var button := Button.new()
	button.name = "ShopButton"
	button.tooltip_text = "Toko"
	button.focus_mode = Control.FOCUS_NONE
	STYLE.dress_rpg(button, _font, 17)
	button.custom_minimum_size = Vector2(48, 48)
	button.anchor_left = 1.0
	button.anchor_right = 1.0
	button.anchor_top = 0.0
	button.anchor_bottom = 0.0
	# Same size as the axe beside it, tight in the same top-right row.
	button.offset_left = -242.0
	button.offset_right = -194.0
	button.offset_top = 16.0
	button.offset_bottom = 64.0
	add_child(button)
	var icon = ITEM_ART.new()
	icon.set("item_id", "shop")
	icon.name = "ShopIcon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.anchor_left = 0.5
	icon.anchor_right = 0.5
	icon.anchor_top = 0.5
	icon.anchor_bottom = 0.5
	icon.offset_left = -16.0
	icon.offset_right = 16.0
	icon.offset_top = -16.0
	icon.offset_bottom = 16.0
	button.add_child(icon)
	button.pressed.connect(toggle_panel)
	_build_coin_chip()


# The coin wallet tight against the shop button's left: the gathered
# wood+stone (the island's coin) as one uncapped amount, compacted
# (999 stays, 1000 shows "1k", then "1.5k", "12k", "1M"...).
func _build_coin_chip() -> void:
	var chip := PanelContainer.new()
	chip.name = "CoinChip"
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.anchor_left = 1.0
	chip.anchor_right = 1.0
	chip.anchor_top = 0.0
	chip.anchor_bottom = 0.0
	chip.offset_left = -374.0
	chip.offset_right = -250.0
	chip.offset_top = 16.0
	chip.offset_bottom = 64.0
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.40, 0.26, 0.18, 0.94)
	box.border_color = Color(0.84, 0.66, 0.50, 0.90)
	box.set_border_width_all(1)
	box.set_corner_radius_all(10)
	box.content_margin_left = 10.0
	box.content_margin_right = 10.0
	box.content_margin_top = 6.0
	box.content_margin_bottom = 6.0
	chip.add_theme_stylebox_override("panel", box)
	add_child(chip)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	chip.add_child(row)
	var coin = ITEM_ART.new()
	coin.set("item_id", "coin")
	coin.name = "CoinIcon"
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin.custom_minimum_size = Vector2(28, 28)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(coin)
	_coin_label = Label.new()
	_coin_label.name = "CoinCount"
	_coin_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_coin_label.text = "0"
	_coin_label.add_theme_font_override("font", _font)
	_coin_label.add_theme_font_size_override("font_size", 20)
	_coin_label.add_theme_color_override("font_color", Color(0.98, 0.93, 0.85))
	_coin_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(_coin_label)


func _compact_coin(n: int) -> String:
	if n < 1000:
		return str(n)
	if n < 1000000:
		return _trim1(float(n) / 1000.0) + "k"
	return _trim1(float(n) / 1000000.0) + "M"


func _trim1(v: float) -> String:
	if absf(v - roundf(v)) < 0.05:
		return str(int(roundf(v)))
	return "%.1f" % v


# ------------------------------------------------------------------- panel --
func _build_panel() -> void:
	_panel_root = Control.new()
	_panel_root.name = "ShopPanel"
	_panel_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_panel_root)
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.10, 0.07, 0.05, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			close_panel())
	_panel_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_root.add_child(center)

	var panel := Panel.new()
	panel.name = "PanelBox"
	panel.custom_minimum_size = Vector2(660, 480)
	var outer := StyleBoxFlat.new()
	outer.bg_color = Color(0.32, 0.20, 0.13, 0.98)
	outer.border_color = Color(0.78, 0.61, 0.42)
	outer.set_border_width_all(3)
	outer.set_corner_radius_all(8)
	outer.anti_aliasing = true
	panel.add_theme_stylebox_override("panel", outer)
	center.add_child(panel)

	var tab := PanelContainer.new()
	tab.name = "Tab"
	var tab_box := StyleBoxFlat.new()
	tab_box.bg_color = Color(0.60, 0.42, 0.27)
	tab_box.border_color = Color(0.35, 0.22, 0.14)
	tab_box.set_border_width_all(2)
	tab_box.set_corner_radius_all(6)
	tab_box.content_margin_left = 16.0
	tab_box.content_margin_right = 16.0
	tab_box.content_margin_top = 3.0
	tab_box.content_margin_bottom = 5.0
	tab_box.anti_aliasing = true
	tab.add_theme_stylebox_override("panel", tab_box)
	tab.anchor_left = 0.5
	tab.anchor_right = 0.5
	tab.offset_left = -100.0
	tab.offset_right = 100.0
	tab.offset_top = -14.0
	tab.offset_bottom = 24.0
	tab.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.add_child(tab)
	var tab_label := Label.new()
	tab_label.text = "TOKO"
	tab_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tab_label.add_theme_font_override("font", _font)
	tab_label.add_theme_font_size_override("font_size", 18)
	tab_label.add_theme_color_override("font_color", Color(0.24, 0.15, 0.10))
	tab.add_child(tab_label)

	var inset := PanelContainer.new()
	inset.name = "Inset"
	var inset_box := StyleBoxFlat.new()
	inset_box.bg_color = Color(0.24, 0.15, 0.10, 0.98)
	inset_box.border_color = Color(0.72, 0.55, 0.38)
	inset_box.set_border_width_all(2)
	inset_box.set_corner_radius_all(6)
	inset_box.content_margin_left = 12.0
	inset_box.content_margin_right = 12.0
	inset_box.content_margin_top = 12.0
	inset_box.content_margin_bottom = 12.0
	inset_box.anti_aliasing = true
	inset.add_theme_stylebox_override("panel", inset_box)
	inset.clip_contents = true
	inset.set_anchors_preset(Control.PRESET_FULL_RECT)
	inset.offset_left = 16.0
	inset.offset_right = -16.0
	inset.offset_top = 28.0
	inset.offset_bottom = -16.0
	panel.add_child(inset)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	inset.add_child(column)
	column.add_child(_build_level_bar())
	column.add_child(_build_header())
	# A fixed-height viewport row breaks the scroll child's minimum-size
	# pull on the column, so the list stays inside the panel.
	var viewport_row := Control.new()
	viewport_row.custom_minimum_size = Vector2(0, 280)
	viewport_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(viewport_row)
	var scroll := ScrollContainer.new()
	scroll.name = "ShopScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	viewport_row.add_child(scroll)
	var grid := GridContainer.new()
	grid.name = "ShopGrid"
	grid.columns = 1
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(grid)
	for i in CATALOG.size():
		grid.add_child(_build_card(i))
	_feedback = Label.new()
	_feedback.name = "ShopFeedback"
	_feedback.custom_minimum_size = Vector2(0, 24)
	_feedback.add_theme_font_override("font", _font)
	_feedback.add_theme_font_size_override("font_size", 16)
	_feedback.add_theme_color_override("font_color", Color(0.92, 0.76, 0.58))
	column.add_child(_feedback)


func _build_level_bar() -> Control:
	var row := HBoxContainer.new()
	row.name = "LevelBarRow"
	row.add_theme_constant_override("separation", 10)
	_level_label = Label.new()
	_level_label.name = "LevelLabel"
	_level_label.text = "Lv 1"
	_level_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_level_label.add_theme_font_override("font", _font)
	_level_label.add_theme_font_size_override("font_size", 20)
	_level_label.add_theme_color_override("font_color", Color(0.98, 0.93, 0.85))
	row.add_child(_level_label)
	_level_bar = ProgressBar.new()
	_level_bar.name = "LevelBar"
	_level_bar.min_value = 0.0
	_level_bar.max_value = 100.0
	_level_bar.value = 0.0
	_level_bar.show_percentage = false
	_level_bar.custom_minimum_size = Vector2(0, 16)
	_level_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_level_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_level_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.16, 0.10, 0.07)
	bg.border_color = Color(0.72, 0.55, 0.38)
	bg.set_border_width_all(1)
	bg.set_corner_radius_all(8)
	_level_bar.add_theme_stylebox_override("background", bg)
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.84, 0.66, 0.50)
	fill.set_corner_radius_all(8)
	_level_bar.add_theme_stylebox_override("fill", fill)
	row.add_child(_level_bar)
	_exp_label = Label.new()
	_exp_label.name = "ExpLabel"
	_exp_label.text = "0/100"
	_exp_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_exp_label.add_theme_font_override("font", _font)
	_exp_label.add_theme_font_size_override("font_size", 16)
	_exp_label.add_theme_color_override("font_color", Color(0.92, 0.76, 0.58))
	row.add_child(_exp_label)
	return row


func _on_exp(lv: int, into: int, needed: int) -> void:
	if _level_label != null:
		_level_label.text = "Lv %d" % lv
	if _exp_label != null:
		_exp_label.text = "%d/%d" % [into, needed]
	if _level_bar != null:
		_level_bar.max_value = float(needed)
		_level_bar.value = float(into)
	_refresh_prices()


func _build_header() -> Control:
	var row := HBoxContainer.new()
	row.name = "ShopStock"
	row.add_theme_constant_override("separation", 10)
	var title := Label.new()
	title.text = "Persediaanmu:"
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_theme_font_override("font", _font)
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.98, 0.93, 0.85))
	row.add_child(title)
	_wood_label = _stock_chip(row, "HeaderWoodCount", WOOD_ICON)
	_stone_label = _stock_chip(row, "HeaderStoneCount", STONE_ICON)
	return row


func _stock_chip(row: HBoxContainer, chip_name: String, icon_path: String) -> Label:
	var icon := TextureRect.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.texture = _icon_texture(icon_path)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(26, 26)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var label := Label.new()
	label.name = chip_name
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.text = "0"
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", 19)
	label.add_theme_color_override("font_color", Color(0.98, 0.93, 0.85))
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	return label


func _build_card(index: int) -> Control:
	var entry: Dictionary = CATALOG[index]
	var card := PanelContainer.new()
	card.name = "Card%d" % index
	card.custom_minimum_size = Vector2(0, 84)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.38, 0.25, 0.17)
	box.border_color = Color(0.72, 0.55, 0.38)
	box.set_border_width_all(2)
	box.set_corner_radius_all(10)
	box.content_margin_left = 10.0
	box.content_margin_right = 10.0
	box.content_margin_top = 8.0
	box.content_margin_bottom = 8.0
	box.anti_aliasing = true
	card.add_theme_stylebox_override("panel", box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)
	# The piece's picture is rendered from the medieval kit model itself.
	var icon := TextureRect.new()
	icon.texture = _icon_texture("res://game/ui/icons/shop_%s.png" % str(entry["id"]))
	icon.name = "CardIcon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(58, 58)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(texts)
	var name_label := Label.new()
	name_label.text = str(entry["name"])
	name_label.add_theme_font_override("font", _font)
	name_label.add_theme_font_size_override("font_size", 18)
	name_label.add_theme_color_override("font_color", Color(0.98, 0.93, 0.85))
	texts.add_child(name_label)
	var price := Label.new()
	price.name = "Price%d" % index
	price.add_theme_font_override("font", _font)
	price.add_theme_font_size_override("font_size", 16)
	texts.add_child(price)
	_price_labels.append(price)
	var buy := Button.new()
	buy.name = "Buy%d" % index
	buy.text = "Beli"
	buy.focus_mode = Control.FOCUS_NONE
	STYLE.dress_rpg(buy, _font, 16)
	buy.custom_minimum_size = Vector2(74, 44)
	buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buy.pressed.connect(_buy.bind(index))
	row.add_child(buy)
	_buy_buttons.append(buy)
	return card


func _price_text(entry: Dictionary) -> String:
	var parts: Array = []
	if int(entry["wood"]) > 0:
		parts.append("%d kayu" % int(entry["wood"]))
	if int(entry["stone"]) > 0:
		parts.append("%d batu" % int(entry["stone"]))
	if int(entry.get("level", 1)) > 1:
		parts.append("Lv %d" % int(entry.get("level", 1)))
	return " · ".join(parts)


func _locked(entry: Dictionary) -> bool:
	if progression == null:
		return false
	return int(progression.get("level")) < int(entry.get("level", 1))


func _afford(entry: Dictionary) -> bool:
	if farm == null:
		return false
	return int(farm.get("wood")) >= int(entry["wood"]) and int(farm.get("stone")) >= int(entry["stone"])


func _refresh_prices() -> void:
	for i in CATALOG.size():
		var entry: Dictionary = CATALOG[i]
		var afford := _afford(entry)
		var locked := _locked(entry)
		_price_labels[i].text = _price_text(entry)
		_price_labels[i].add_theme_color_override("font_color",
				Color(0.98, 0.93, 0.85) if afford and not locked else Color(0.96, 0.60, 0.48))
		_buy_buttons[i].disabled = locked or not afford
		_buy_buttons[i].modulate.a = 1.0 if afford else 0.45


func _buy(index: int) -> void:
	var entry: Dictionary = CATALOG[index]
	if farm == null or backpack == null:
		return
	if _locked(entry):
		_feedback.text = "Butuh Lv %d — naik level dulu (nebang, menambang, kalahkan monster)." % int(entry.get("level", 1))
		return
	if bool(farm.call("spend", int(entry["wood"]), int(entry["stone"]))):
		backpack.call("add_item", str(entry["id"]))
		_feedback.text = "%s dibeli — masuk backpack." % str(entry["name"])
		_refresh_prices()


func _on_counts(wood: int, stone: int, _kind: String) -> void:
	if _coin_label != null:
		_coin_label.text = _compact_coin(int(farm.get("coins")) if farm != null else 0)
	if _wood_label != null:
		_wood_label.text = str(wood)
	if _stone_label != null:
		_stone_label.text = str(stone)
	_refresh_prices()


func _unhandled_key_input(event: InputEvent) -> void:
	if _panel_root.visible and event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_ESCAPE:
		close_panel()
		get_viewport().set_input_as_handled()


func _icon_texture(path: String) -> Texture2D:
	# Packed textures are loaded from raw bytes in this game (there is no
	# import remap inside the packs for ResourceLoader to resolve).
	var img := Image.new()
	if img.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
		return ImageTexture.create_from_image(img)
	return null

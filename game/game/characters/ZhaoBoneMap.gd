extends RefCounted
## Humanoid profile for Zhao's Bip001 rig. Secondary skin, twist, shake,
## hair, cloth, cluster, and weapon bones are deliberately not retargeted.

const ZHAO := {
	"Root": "Bip001",
	"Hips": "Bip001 Pelvis",
	"Spine": "Bip001 Spine",
	"Chest": "Bip001 Spine1",
	"UpperChest": "Bip001 Spine2",
	"Neck": "Bip001 Neck",
	"Head": "Bip001 Head",
	"LeftShoulder": "Bip001 L Clavicle",
	"LeftUpperArm": "Bip001 L UpperArm",
	"LeftLowerArm": "Bip001 L Forearm",
	"LeftHand": "Bip001 L Hand",
	"RightShoulder": "Bip001 R Clavicle",
	"RightUpperArm": "Bip001 R UpperArm",
	"RightLowerArm": "Bip001 R Forearm",
	"RightHand": "Bip001 R Hand",
	"LeftUpperLeg": "Bip001 L Thigh",
	"LeftLowerLeg": "Bip001 L Calf",
	"LeftFoot": "Bip001 L Foot",
	"LeftToes": "Bip001 L Toe0",
	"RightUpperLeg": "Bip001 R Thigh",
	"RightLowerLeg": "Bip001 R Calf",
	"RightFoot": "Bip001 R Foot",
	"RightToes": "Bip001 R Toe0",
}

static func make_map() -> BoneMap:
	var map := BoneMap.new()
	map.profile = SkeletonProfileHumanoid.new()
	for profile_bone in ZHAO:
		map.set_skeleton_bone_name(profile_bone, ZHAO[profile_bone])
	return map

static func missing_bones(skeleton: Skeleton3D) -> PackedStringArray:
	var missing := PackedStringArray()
	for profile_bone in ZHAO:
		var bone_name: String = ZHAO[profile_bone]
		if skeleton.find_bone(bone_name) < 0:
			missing.append(bone_name)
	return missing

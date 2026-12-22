extends RefCounted
## Quaternius side of the humanoid retargeting profile, from the supplied map.
## This resource describes the map only: it does not import or retarget clips.

const QUATERNIUS := {
	"Hips": "pelvis", "Spine": "spine_01", "Chest": "spine_02",
	"UpperChest": "spine_03", "Neck": "neck_01", "Head": "Head",
	"LeftShoulder": "clavicle_l", "LeftUpperArm": "upperarm_l",
	"LeftLowerArm": "lowerarm_l", "LeftHand": "hand_l",
	"RightShoulder": "clavicle_r", "RightUpperArm": "upperarm_r",
	"RightLowerArm": "lowerarm_r", "RightHand": "hand_r",
	"LeftUpperLeg": "thigh_l", "LeftLowerLeg": "calf_l",
	"LeftFoot": "foot_l", "LeftToes": "ball_l",
	"RightUpperLeg": "thigh_r", "RightLowerLeg": "calf_r",
	"RightFoot": "foot_r", "RightToes": "ball_r",
}

static func make_target_map() -> BoneMap:
	var map := BoneMap.new()
	map.profile = SkeletonProfileHumanoid.new()
	for profile_bone in QUATERNIUS:
		map.set_skeleton_bone_name(profile_bone, QUATERNIUS[profile_bone])
	return map

static func missing_bones(skeleton: Skeleton3D) -> PackedStringArray:
	var missing := PackedStringArray()
	for profile_bone in QUATERNIUS:
		var bone_name: String = QUATERNIUS[profile_bone]
		if skeleton.find_bone(bone_name) < 0:
			missing.append(bone_name)
	return missing

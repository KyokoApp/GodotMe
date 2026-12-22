"""Guard the explicit Zhao profile and the animation source used for retargeting."""
import json
import re
import struct
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


class ZhaoBoneMapTests(unittest.TestCase):
    def test_humanoid_profile_is_explicit_and_excludes_secondary_bones(self):
        script = (ROOT / "game/game/characters/ZhaoBoneMap.gd").read_text()
        mapping = dict(re.findall(r'"([A-Za-z]+)": "(Bip001[^"]*)"', script))
        self.assertEqual(mapping, {
            "Root": "Bip001", "Hips": "Bip001 Pelvis", "Spine": "Bip001 Spine",
            "Chest": "Bip001 Spine1", "UpperChest": "Bip001 Spine2",
            "Neck": "Bip001 Neck", "Head": "Bip001 Head",
            "LeftShoulder": "Bip001 L Clavicle", "LeftUpperArm": "Bip001 L UpperArm",
            "LeftLowerArm": "Bip001 L Forearm", "LeftHand": "Bip001 L Hand",
            "RightShoulder": "Bip001 R Clavicle", "RightUpperArm": "Bip001 R UpperArm",
            "RightLowerArm": "Bip001 R Forearm", "RightHand": "Bip001 R Hand",
            "LeftUpperLeg": "Bip001 L Thigh", "LeftLowerLeg": "Bip001 L Calf",
            "LeftFoot": "Bip001 L Foot", "LeftToes": "Bip001 L Toe0",
            "RightUpperLeg": "Bip001 R Thigh", "RightLowerLeg": "Bip001 R Calf",
            "RightFoot": "Bip001 R Foot", "RightToes": "Bip001 R Toe0",
        })
        self.assertEqual(len(mapping.values()), len(set(mapping.values())))
        self.assertTrue(all(not re.search(r'cluster|skn_|twist|shake', v, re.I)
                            for v in mapping.values()))

    def test_requested_source_clips_are_available(self):
        with (ROOT / "game/game/characters/traveller.glb").open("rb") as f:
            self.assertEqual(f.read(4), b"glTF")
            f.read(8)
            length, kind = struct.unpack("<I4s", f.read(8))
            self.assertEqual(kind, b"JSON")
            model = json.loads(f.read(length))
        names = {animation["name"] for animation in model["animations"]}
        self.assertTrue({"Idle_Loop", "Walk_Loop", "Jog_Fwd_Loop", "Sword_Heavy_Combo",
                         "Sword_Regular_A", "Sword_Regular_B", "Sword_Regular_C",
                         "Sword_Block", "Sword_Dash"} <= names)


if __name__ == "__main__":
    unittest.main()

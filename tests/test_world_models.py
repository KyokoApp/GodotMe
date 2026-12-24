"""Structural checks for the raw GLBs that the PCK loader uses at runtime.

Run: python3 -m unittest discover -s tests
This does not replace loading and rendering in Godot/Android.
"""
import json
from pathlib import Path
import struct
import unittest

ROOT = Path(__file__).resolve().parents[1]
MODELS = ROOT / "game/game/world/models"
NAMES = ("CommonTree_1", "CommonTree_2", "Pine_1", "Pine_2", "Rock_Medium_1", "Rock_Medium_2", "Rock_Medium_3", "Grass_Common_Short", "Grass_Common_Tall", "Bush_Common")


class TreeModelsTest(unittest.TestCase):
    def test_glbs_are_self_contained_and_packaged(self):
        fixture = (ROOT / "launcher/tests/FixtureBuilder.gd").read_text()
        for name in NAMES:
            with self.subTest(name=name):
                path = MODELS / f"{name}.glb"
                data = path.read_bytes()
                magic, version, length = struct.unpack_from("<III", data)
                self.assertEqual((magic, version, length), (0x46546C67, 2, len(data)))
                json_len, json_type = struct.unpack_from("<I4s", data, 12)
                self.assertEqual(json_type, b"JSON")
                model = json.loads(data[20:20 + json_len])
                bin_len, bin_type = struct.unpack_from("<I4s", data, 20 + json_len)
                self.assertEqual(bin_type, b"BIN\0")
                self.assertEqual(28 + json_len + bin_len, len(data))
                self.assertEqual(model["buffers"][0]["byteLength"], bin_len)
                self.assertNotIn("uri", model["buffers"][0])
                self.assertTrue(model["meshes"])
                for image in model["images"]:
                    self.assertNotIn("uri", image)
                    view = model["bufferViews"][image["bufferView"]]
                    self.assertLessEqual(view.get("byteOffset", 0) + view["byteLength"], bin_len)
                    start = 28 + json_len + view.get("byteOffset", 0)
                    self.assertEqual(data[start:start + 8], b"\x89PNG\r\n\x1a\n")
                self.assertIn(f'"game/world/models/{name}.glb"', fixture)

    def test_island_matches_its_models_and_is_packaged(self):
        world = MODELS.parent
        fixture = (ROOT / "launcher/tests/FixtureBuilder.gd").read_text()
        for name in ("island.json", "models/nature.glb", "models/house.glb", "textures/ground.png", "station/ground.png", "station/station.glb", "textures/map.png", "textures/noise.png"):
            self.assertTrue((world / name).is_file())
            self.assertIn(f'"game/world/{name}"', fixture)
        plan = json.loads((world / "island.json").read_text())
        data = (MODELS / "nature.glb").read_bytes()
        length, = struct.unpack_from("<I", data, 12)
        nodes = {node["name"] for node in json.loads(data[20:20 + length])["nodes"]}
        self.assertLessEqual(set(plan["props"]) | {"Grass_Common_Short"}, nodes)
        self.assertEqual(len(plan["enemies"]), 3)


if __name__ == "__main__":
    unittest.main()

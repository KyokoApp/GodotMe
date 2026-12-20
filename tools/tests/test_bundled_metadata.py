import hashlib
import importlib.util
from pathlib import Path
import tempfile
import unittest

MODULE = Path(__file__).resolve().parents[1] / "bundled_metadata.py"
spec = importlib.util.spec_from_file_location("bundled_metadata", MODULE)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


class BundledMetadataTests(unittest.TestCase):
    def test_hash_size_and_version(self):
        import json
        with tempfile.TemporaryDirectory() as directory:
            pack = Path(directory) / "game.pck"
            output = Path(directory) / "game.json"
            pack.write_bytes(b"test")
            module.write_metadata(pack, 3, output)
            self.assertEqual(json.loads(output.read_text()), {
                "version": 3, "size": 4, "sha256": hashlib.sha256(b"test").hexdigest()
            })
            with self.assertRaises(ValueError):
                module.write_metadata(pack, 0, output)
            pack.write_bytes(b"")
            with self.assertRaises(ValueError):
                module.write_metadata(pack, 1, output)

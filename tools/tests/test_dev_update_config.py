import importlib.util
from pathlib import Path
import tempfile
import unittest

MODULE = Path(__file__).resolve().parents[1] / "configure_dev_updates.py"
spec = importlib.util.spec_from_file_location("configure_dev_updates", MODULE)
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


class DevUpdateConfigTests(unittest.TestCase):
    def test_changes_only_public_config(self):
        with tempfile.TemporaryDirectory() as tmp:
            folder = Path(tmp)
            launcher = folder / "launcher.gd"
            key = folder / "public.pem"
            launcher.write_text('const VERSION_URL := "https://old"\nconst PUBLIC_KEY_PEM := """old\n"""\nconst SAFE := true\n')
            key.write_text('-----BEGIN PUBLIC KEY-----\nYWJj\n-----END PUBLIC KEY-----\n')
            module.configure(launcher, key, 'Owner/Repo')
            self.assertIn('https://github.com/Owner/Repo/releases/download/yuka-stage-feed/version.json', launcher.read_text())
            self.assertIn(key.read_text(), launcher.read_text())
            self.assertIn('const SAFE := true', launcher.read_text())
            with self.assertRaises(ValueError):
                module.configure(launcher, key, '../Repo')
            key.write_text('not a key')
            with self.assertRaises(ValueError):
                module.configure(launcher, key, 'Owner/Repo')

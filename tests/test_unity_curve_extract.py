import io
import tempfile
import unittest
import zipfile
from pathlib import Path
from tools.convert_unity_curves import convert, extract

class UnityCurves(unittest.TestCase):
    def test_rotation_and_position_keys(self):
        data = '''  m_RotationCurves:
  - curve:
        time: 0.25
        value: {x: 0, y: 0.5, z: 0, w: 0.866}
    path: Bone_Root/Bip001
  m_PositionCurves:
  - curve:
        time: 1
        value: {x: 1, y: 2, z: 3}
    path: Bone_Root/Bip001
  m_FloatCurves: []
'''
        result = extract(io.StringIO(data))
        self.assertEqual(result['rotation']['Bone_Root/Bip001'], [[0.25, 0., 0.5, 0., 0.866]])
        self.assertEqual(result['position']['Bone_Root/Bip001'], [[1., 1., 2., 3.]])

    def test_bad_curve_rejected(self):
        with self.assertRaises(ValueError):
            extract(io.StringIO('  m_RotationCurves:\n        time: 0\n        value: {x: nan, y: 0, z: 0, w: 1}\n'))

    def test_archive_can_extract_only_selected_named_clips(self):
        body = '''  m_RotationCurves:\n  - curve:\n        time: 0\n        value: {x: 0, y: 0, z: 0, w: 1}\n    path: Bone_Root/Bip001\n'''
        with tempfile.TemporaryDirectory() as tmp:
            archive = Path(tmp) / 'source.zip'
            output = Path(tmp) / 'out'
            with zipfile.ZipFile(archive, 'w') as z:
                z.writestr('Assets/Avatar_Female_Size00_XiaoZhao_Ani_Attack_Normal_01_End.anim', body)
                z.writestr('Assets/Avatar_Female_Size00_XiaoZhao_Ani_Idle_Loop.anim', body)
            convert(archive, output, ['Attack_Normal_01_End'])
            self.assertTrue((output / 'Attack_Normal_01_End.json.gz').is_file())
            self.assertFalse((output / 'Idle_Loop.json.gz').exists())
            with self.assertRaisesRegex(ValueError, 'Requested clips missing'):
                convert(archive, Path(tmp) / 'missing', ['Evade_Back'])

import io
import unittest
from tools.convert_unity_curves import extract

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

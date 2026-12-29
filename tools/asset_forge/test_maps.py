import unittest

from verify_maps import REFERENCE, read, verify


class MaterialReport(unittest.TestCase):
    def test_channels_and_rights(self):
        verify(read(REFERENCE))
        for change, reason in (
            (lambda d: d["neutral"].update(metalness=1), "mask"),
            (lambda d: d["trim"].update(gutter=0), "trim"),
            (lambda d: d["channels"].update(normal="DirectX"), "Channel"),
            (lambda d: d["trims"]["orm"].update(px=[8192,8192]), "metadata"),
            (lambda d: d["materials"]["brick_wall_001"]["originals"]["rough"].clear(), "Source"),
        ):
            data = read(REFERENCE)
            change(data)
            with self.subTest(reason=reason), self.assertRaisesRegex(ValueError, reason):
                verify(data)

import unittest
from budgets import mip_bytes, estimate


class BudgetTests(unittest.TestCase):
    def test_mips(self):
        self.assertEqual(mip_bytes(4,4),84)
        self.assertEqual(mip_bytes(1,8),60)
        with self.assertRaises(ValueError):
            mip_bytes(0,8)

    def test_standalone_ao_excluded(self):
        outputs={}
        for i,size in enumerate((1024,512,256)):
            outputs[f"lod{i}.glb"]={"triangles":100}
            for kind in ("basecolor","normal","ao"):
                outputs[f"lod{i}-{kind}.png"]={"size":[size,size]}
        info=estimate({"outputs":outputs})
        self.assertEqual(info["all_lods_texture_bytes"],2*sum(mip_bytes(s,s) for s in (1024,512,256)))
        self.assertFalse(info["warnings"])


class DecimationRetryTests(unittest.TestCase):
    def exercise(self, counts, attempts=5):
        from types import SimpleNamespace
        from unittest.mock import patch, Mock
        import refine
        mod = SimpleNamespace(name="budget", ratio=0)
        ratios = []
        obj = SimpleNamespace(name="LOD2", modifiers=SimpleNamespace(new=lambda *a: mod))
        apply = Mock(side_effect=lambda **kw: ratios.append(mod.ratio))
        bpy = SimpleNamespace(ops=SimpleNamespace(object=SimpleNamespace(modifier_apply=apply)))
        with patch.dict("sys.modules", {"bpy": bpy}), patch.object(refine, "select"), patch.object(refine, "triangles", side_effect=counts):
            refine.reduce(obj, 1500, attempts=attempts)
        return ratios

    def test_first_pass_unchanged(self):
        self.assertEqual(self.exercise([5000, 1499]), [0.3])
        self.assertEqual(self.exercise([1500]), [])

    def test_over_budget_retry(self):
        ratios = self.exercise([5000, 2246, 1490])
        self.assertEqual(len(ratios), 2)
        self.assertAlmostEqual(ratios[1], 1500 / 2246 * 0.75)

    def test_retry_bounded_and_empty_rejected(self):
        from refine import TriangleBudgetError
        with self.assertRaises(TriangleBudgetError):
            self.exercise([5000] + [2246] * 5)
        with self.assertRaises(TriangleBudgetError):
            self.exercise([5000, 0])

    def test_collision_default_stays_one_pass(self):
        from refine import TriangleBudgetError
        with self.assertRaises(TriangleBudgetError):
            self.exercise([5000, 2246], attempts=1)

import json
from pathlib import Path
import unittest

ROOT=Path(__file__).resolve().parents[2]
class RegionalWorkOrders(unittest.TestCase):
    def test_requisitions_cover_atlas_without_dispatch(self):
        base=ROOT/"tools/asset_refinement"
        atlas=json.loads((base/"regional_concept.json").read_text())
        orders=json.loads((base/"cascadia_regional_work_orders.json").read_text())
        self.assertEqual(orders["status"],"requisition-only")
        self.assertEqual({p["place"] for p in orders["settlements"]},{p["id"] for p in atlas["places"] if p["id"]!="morrow-bay"})
        self.assertEqual([(x["a"],x["b"],x["concept_modes"],x["type"]) for x in orders["corridors"]],[(x["a"],x["b"],x["modes"],x["type"]) for x in atlas["links"]])
        self.assertTrue(all(x["status"]=="survey-required" for x in orders["corridors"]))
        self.assertFalse(orders["northern_rainbelt"]["dispatch"])
        self.assertEqual(orders["corridors"][0]["gate"],"G3")
        rows=orders["shared"]+[item for p in orders["settlements"]+orders["corridors"] for item in p["items"]]
        self.assertEqual(len(rows),len({x["id"] for x in rows}))
        self.assertGreaterEqual(len(rows),500)
        for row in rows:
            self.assertRegex(row["id"],r"^cs\.[a-z0-9.-]+$")
            self.assertIn(row["lane"],orders["lane_contracts"])
            self.assertTrue(row["brief"].strip())

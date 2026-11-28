import json
from pathlib import Path
import unittest
ROOT=Path(__file__).resolve().parent

class CascadiaTravelOrders(unittest.TestCase):
    def test_exact_atlas_links_modes_and_unique_orders(self):
        region=json.loads((ROOT/"cascadia_regional_work_orders.json").read_text())
        travel=json.loads((ROOT/"cascadia_travel_work_orders.json").read_text())
        self.assertEqual(travel["status"],"requisition-only")
        self.assertIs(travel["dispatch"],False)
        self.assertEqual(travel["return_contract"],region["return_contract"])
        self.assertEqual([(p["corridor"],p["from"],p["to"],p["concept_modes"]) for p in travel["route_plans"]],
                         [(p["id"],p["a"],p["b"],p["concept_modes"]) for p in region["corridors"]])
        rows=[]
        for p in travel["route_plans"]:
            self.assertEqual([b["order"] for b in p["beats"]],list(range(1,len(p["beats"])+1)))
            self.assertIn("road only",p["first_activation"])
            for b in p["beats"]:
                self.assertTrue(set(b["mode_requirements"])<=set(p["concept_modes"]))
                self.assertIn("survey-required",b["placement"])
                rows.extend(b["work_orders"])
        for p in travel["stop_families"]+travel["encounter_briefs"]:
            rows.extend(p["work_orders"])
        ids={x["id"] for x in rows}
        self.assertEqual(len(ids),len(rows))
        self.assertGreaterEqual(len(rows),250)
        self.assertEqual(len(travel["stop_families"]),12)
        self.assertEqual(len(travel["encounter_briefs"]),18)
        old={x["id"] for x in region["shared"]+[i for p in region["settlements"]+region["corridors"] for i in p["items"]]}
        self.assertFalse(ids&old)
        for x in rows:
            self.assertRegex(x["id"],r"^cs\.travel\.[a-z0-9.-]+$")
            self.assertTrue(x["brief"].strip())

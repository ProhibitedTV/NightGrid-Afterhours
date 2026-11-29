import json
from pathlib import Path
import unittest
from materials import PROFILES
from batch_queue import plan

ROOT=Path(__file__).resolve().parents[2]
BASE=ROOT/"tools/visual_studio"
NIGHT=BASE/"catalogs/night2"

class Night2WorkOrders(unittest.TestCase):
    def test_queue_and_catalog_coverage(self):
        ident, rows=plan(NIGHT/"queue.json")
        self.assertEqual(ident,"morrow-night2-urban")
        self.assertEqual(len(rows),5)
        old=set()
        for path in (BASE/"catalog.json", BASE/"catalog_coastal_detail.json", BASE/"catalogs/visual-002.json"):
            old.update(a["id"] for a in json.loads(path.read_text())["assets"])
        seen=set()
        for row in rows:
            d=json.loads(Path(row["catalog"]).read_text())
            self.assertEqual(d["variants"],2)
            self.assertEqual(len(d["assets"]),24)
            self.assertEqual(sum(a["kind"]=="prop" for a in d["assets"]),20)
            for a in d["assets"]:
                self.assertRegex(a["id"],r"^[a-z0-9][a-z0-9.-]{0,100}$")
                self.assertRegex(a["group"],r"^[a-z0-9][a-z0-9.-]{0,100}$")
                self.assertNotIn(a["id"],old|seen)
                self.assertTrue(0<len(a["subject"])<=1000)
                seen.add(a["id"])
                if a["kind"]=="material":
                    self.assertIn(a["id"].removeprefix("material."),PROFILES)
        self.assertEqual(len(seen),120)

    def test_specialist_order_counts(self):
        d=json.loads((NIGHT/"specialist-work-orders.json").read_text())
        self.assertEqual(d["status"],"work-orders-only")
        self.assertEqual(sum(len(x["architecture_components"]) for x in d["architecture"]),60)
        self.assertEqual(sum(len(x["building_assemblies"]) for x in d["architecture"]),20)
        self.assertEqual(sum(len(x["interior_programs"]) for x in d["architecture"]),12)
        for key,count in (("vegetation",12),("sfx",80),("music",24)):
            self.assertEqual(len(d[key]),count)
            self.assertEqual(len({x["id"] for x in d[key]}),count)

    def test_reuse_adjusted_dispatch(self):
        decision=json.loads((NIGHT/"reuse-decisions-001.json").read_text())
        _,original=plan(NIGHT/"queue.json")
        ident,rows=plan(NIGHT/"queue-reuse-001.json")
        self.assertEqual(ident,decision["id"])
        def read_jobs(rows):
            return {a["id"]:(a,d["variants"]) for row in rows
                    for d in [json.loads(Path(row["catalog"]).read_text())]
                    for a in d["assets"]}
        original_jobs,new_jobs=read_jobs(original),read_jobs(rows)
        removed={x["id"] for x in decision["excluded"]}
        self.assertEqual(set(original_jobs)-set(new_jobs),removed)
        self.assertEqual(set(new_jobs),set(original_jobs)-removed)
        self.assertTrue(all(new_jobs[k]==original_jobs[k] for k in new_jobs))
        self.assertEqual(sum(v for a,v in new_jobs.values()),236)
        self.assertEqual(sum(v for a,v in new_jobs.values() if a["kind"]=="prop"),196)
        self.assertEqual(sum(v for a,v in new_jobs.values() if a["kind"]=="material"),40)
        for old,new in zip(original,rows):
            if old["catalog_sha256"]!=new["catalog_sha256"]:
                self.assertNotEqual(old["batch"],new["batch"])

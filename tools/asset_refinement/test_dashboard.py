import tempfile
import unittest
from pathlib import Path
import json
from dashboard import collect,html,generate


class DashboardTests(unittest.TestCase):
    def test_missing_and_escaped(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            (root/"visual-001").mkdir()
            q=root/"FactoryQueues"
            q.mkdir()
            (q/"a.json").write_text(json.dumps({"id":"<script>alert(1)</script>","entries":{"visual-001":{"status":"pending","attempts":0}}}))
            batches,queues=collect(root)
            self.assertIsNone(batches[0]["counts"])
            page=html(batches,queues)
            self.assertIn("Not reported",page)
            self.assertIn("&lt;script&gt;",page)
            self.assertNotIn("<script>",page)
            generate(root)
            self.assertTrue((root/"FactoryDashboard.html").is_file())

    def test_quarantine_report_is_distinct_from_pending_and_escaped(self):
        with tempfile.TemporaryDirectory() as tmp:
            root=Path(tmp)
            (root/"visual-001").mkdir()
            refined=root/"refined-001"
            refined.mkdir()
            review={"schema":1,"bake_size":1024,"ready_for_review":1,"rows":[
                {"candidate":"good","status":"review-required"},
                {"candidate":"pending","status":"pending-refinement"},
                {"candidate":"cage","status":"quarantined-budget","reason":"2196 > 1500 <script>",
                 "quarantine_sha256":"a"*64},
                {"candidate":"material","status":"no-complete-mesh"}]}
            path=refined/"review-1024.json"
            path.write_text(json.dumps(review))
            batches,queues=collect(root)
            summary=batches[0]["refinement"]
            self.assertEqual(summary["counts"]["quarantined-budget"],1)
            self.assertEqual(summary["counts"]["pending-refinement"],1)
            self.assertEqual(summary["counts"]["invalid-source"],0)
            page=html(batches,queues)
            self.assertIn("Quarantined candidate",page)
            self.assertIn("2196 &gt; 1500 &lt;script&gt;",page)
            self.assertNotIn("<script>",page)
            review["rows"][2].pop("quarantine_sha256")
            path.write_text(json.dumps(review))
            self.assertIsNone(collect(root)[0][0]["refinement"])
            path.unlink()
            self.assertIsNone(collect(root)[0][0]["refinement"])

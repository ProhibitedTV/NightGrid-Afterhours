"""Regression tests for the offline corridor and its fail-closed gates."""
import copy
from pathlib import Path
import unittest
from tempfile import TemporaryDirectory
from unittest.mock import patch

import morrow_quay_corridor as overlay


class QuayCorridorTests(unittest.TestCase):
    def test_source_anchors_are_current(self):
        overlay.validate_current_sources(Path(__file__).resolve().parents[2])

    def test_gate_rejects_datum_and_either_moved_shore(self):
        root = Path(__file__).resolve().parents[2]
        with TemporaryDirectory() as tmp:
            folder = Path(tmp) / "scripts"
            folder.mkdir()
            for file in ("rail_system", "traffic_system", "world_plan", "city_perimeter", "slip_basin"):
                source = root / "scripts" / (file + ".gd")
                (folder / source.name).write_bytes(source.read_bytes())
            for file, original, moved in [
                ("rail_system.gd", "const TRACK_ROW = -1", "const TRACK_ROW = -2"),
                ("rail_system.gd", "street.end.x)*.5", "street.end.x)*.4"),
                ("rail_system.gd", "2*Plan.BLOCK_SIZE", "3*Plan.BLOCK_SIZE"),
                ("world_plan.gd", "const GRID_RADIUS = 4", "const GRID_RADIUS = 5"),
                ("slip_basin.gd", "const SEA = -.56", "const SEA = -1.15"),
                ("city_perimeter.gd", "SlipBasin.SEA, -658.0", "SlipBasin.SEA, -654.0"),
                ("city_perimeter.gd", "824.0, 1146.0", "824.0, 1142.0"),
            ]:
                with self.subTest(source=original):
                    path = folder / file
                    text = path.read_text(encoding="utf8")
                    self.assertIn(original, text)
                    path.write_text(text.replace(original, moved), encoding="utf8")
                    with self.assertRaisesRegex(ValueError, "Live anchor"):
                        overlay.validate_current_sources(Path(tmp))
                    path.write_text(text, encoding="utf8")

    def test_shape_and_transport(self):
        data = overlay.build()
        metrics = data["geometry_gate"]
        self.assertEqual(data["status"], "offline_design_only")
        self.assertEqual(len(data["selected_edges"]), 4)
        self.assertEqual(metrics["collector_only_m"], 164.0)
        self.assertEqual(metrics["min_water_buffer_m"], 3.4)
        self.assertEqual(metrics["proposed_feeder_spacing_m"], 117.0)
        self.assertTrue(all(x["fits_reserved_tangents"] for x in metrics["allowed_turn_geometric_checks"]))
        self.assertTrue(all(not x["fits_reserved_tangents"] for x in metrics["blocked_turn_geometric_checks"]))

    def test_existing_footing_pauses_the_diagonal_only(self):
        data = overlay.build()
        conflicts = [x for x in data["rail_footing_audit"] if x["hold_for_realignment"]]
        self.assertEqual(len(conflicts), 1)
        self.assertEqual(conflicts[0]["edge"], ["3,4", "4,3"])
        self.assertEqual(conflicts[0]["nearest_footing"], [-29.0,-46.9])
        self.assertLess(conflicts[0]["margin_m"], 0)
        self.assertIn("Pier conflict: hold diagonal", overlay.draw(data))

    def test_land_buffer_guard_is_enforced(self):
        with patch.object(overlay, "NORTH_WATER", -245.0):
            with self.assertRaisesRegex(ValueError, "Land buffer"):
                overlay.build()

    def test_parent_topology_not_optional(self):
        data = copy.deepcopy(overlay.study.build())
        data["edges"] = [e for e in data["edges"] if {e["a"], e["b"]} != {"4,0", "4,1"}]
        with self.assertRaisesRegex(ValueError, "lost a parent-network edge"):
            overlay.build(data)

    def test_curb_clearance_guard_is_enforced(self):
        bays = dict(overlay.STOP_BOXES, transfer_feeder=(2,-84,5.2,-62))
        with patch.object(overlay, "STOP_BOXES", bays):
            with self.assertRaisesRegex(ValueError, "Stop platform"):
                overlay.build()

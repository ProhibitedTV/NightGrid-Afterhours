import csv
import tempfile
import unittest
from pathlib import Path
from analyze_stationary_trace import read_rows, summarize_position

class StationaryTests(unittest.TestCase):
    def test_classifies_stationary_streaming_and_walk(self):
        rows = [(i / 10, 16., 0., -3., 4., "0") for i in range(11)]
        rows[8] = (.8, 40., 5., -3., 4., "0")
        rows += [(i / 10, 18., 0., -3. + (i - 10) * .2, 4., "0") for i in range(11, 21)]
        result = summarize_position(rows)
        self.assertEqual(result["groups"]["foot/stationary/active"]["max_ms"], 40.)
        self.assertGreater(result["groups"]["foot/stationary/idle"]["count"], 0)
        self.assertGreater(result["groups"]["foot/moving/idle"]["count"], 0)
        self.assertEqual(sum(v["count"] for v in result["groups"].values()) +
                         result["excluded_warmup_or_mode_change"], len(rows))

    def test_mode_change_restarts_window(self):
        rows = [(i / 4, 16., 0., 0., 0., "0" if i < 4 else "1") for i in range(8)]
        report = summarize_position(rows)
        self.assertEqual(report["excluded_warmup_or_mode_change"], 4)
        self.assertEqual(report["groups"]["foot/stationary/idle"]["count"], 2)
        self.assertEqual(report["groups"]["car/stationary/idle"]["count"], 2)

    def test_invalid_clock_and_signed_positions(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "trace.csv"
            with path.open("w", newline="") as f:
                writer = csv.writer(f)
                writer.writerow(["elapsed_s", "frame_ms", "stream_build_ms", "world_x", "world_z", "in_car"])
                writer.writerow([.016, 16, 0, -100, -20, 0])
            self.assertEqual(read_rows(path)[0][3], -100)
            with path.open("a") as f:
                f.write(".016,16,0,0,0,0\n")
            with self.assertRaises(ValueError):
                read_rows(path)

    def test_recorder_rounding_and_actual_long_interval_are_accepted(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "trace.csv"
            path.write_text("elapsed_s,frame_ms,stream_build_ms,world_x,world_z,in_car\n"
                            "0.0166,16.649,0,-3,4,0\n"
                            "0.0333,16.602,0,-3,4,0\n"
                            "0.6533,620.000,2,-3,4,0\n")
            self.assertEqual([row[1] for row in read_rows(path)], [16.649, 16.602, 620.0])

    def test_missing_or_spliced_frames_cannot_pollute_a_window(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "trace.csv"
            header = "elapsed_s,frame_ms,stream_build_ms,world_x,world_z,in_car\n"
            for rows, bad_row in (
                ("0.0333,16.7,0,-3,4,0\n", 2),
                ("0.0167,16.7,0,-3,4,0\n0.0501,16.7,0,-3,4,0\n", 3),
            ):
                with self.subTest(rows=rows):
                    path.write_text(header + rows)
                    with self.assertRaisesRegex(ValueError, f"elapsed/frame clock mismatch at CSV row {bad_row}"):
                        read_rows(path)

    def test_ambiguous_frame_and_position_columns_are_rejected(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "trace.csv"
            for header, row in (
                ("elapsed_s,frame_ms,frame_ms,stream_build_ms,world_x,world_z,in_car",
                 "0.016,80,16,0,-3,4,0"),
                ("elapsed_s,frame_ms,stream_build_ms,world_x,world_x,world_z,in_car",
                 "0.016,16,0,-30,-3,4,0"),
            ):
                with self.subTest(header=header):
                    path.write_text(f"{header}\n{row}\n", encoding="utf-8")
                    with self.assertRaisesRegex(ValueError, "duplicate F8 CSV columns"):
                        read_rows(path)

    def test_distinct_optional_columns_accept_recorder_intervals(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "trace.csv"
            path.write_text(
                "elapsed_s,frame_ms,stream_build_ms,world_x,world_y,world_z,in_car\n"
                "0.080,80,0,-3,12,4,0\n",
                encoding="utf-8",
            )
            self.assertEqual(read_rows(path), [(0.08, 80.0, 0.0, -3.0, 4.0, "0")])

if __name__ == "__main__":
    unittest.main()

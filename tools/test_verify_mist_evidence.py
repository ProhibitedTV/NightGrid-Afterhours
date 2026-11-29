import unittest
from verify_mist_evidence import verify, PASSES, GATES

REV = "a" * 40

def fixture():
    profile = {"revision": REV, "adapter": "NVIDIA GeForce RTX 3060", "driver": "vulkan",
               "resolution": [1920, 1080],
               "arguments": ["--measure", "--profile", "--trace-only", "--mist-ab"],
               "settings": {"profile": "cinematic", "vsync": 0, "scale": 1, "fog": True,
                            "ssr": True, "ssil": True, "ambient_occlusion": True, "glow": True,
                            "ssr_steps": 64, "physics_hz": 60},
               "mist_gate_checks": dict.fromkeys(GATES, True), "runs": [], "frames": []}
    for index, name in enumerate(PASSES):
        enabled = "-on-" in name
        profile["runs"].append({"file": name + ".csv", "frames": 60, "reached_end": True,
                                "distance_z_m": 44.6})
        for frame in range(60):
            profile["frames"].append({"pass": name, "end_us": (index * 60 + frame + 1) * 16000,
                                      "focused": True, "volumetric_fog": enabled,
                                      "mist_phase": (47 + frame * .04) % 48 if enabled else -1,
                                      "frame_ms": 12 + int(enabled), "render_cpu_ms": 5,
                                      "render_gpu_ms": 6 + int(enabled)})
    return profile

class MistEvidenceTests(unittest.TestCase):
    def test_reports_cost_and_phase_wrap(self):
        report = verify(fixture(), REV)
        self.assertEqual(report["on_minus_off_ms"]["render_gpu_ms"]["p95_ms"], 1)
        self.assertEqual(report["on_minus_off_ms"]["frame_ms"]["p99_ms"], 1)

    def test_rejects_bad_evidence(self):
        cases = [
            ("revision", lambda p: p.update(revision="b" * 40)),
            ("focus", lambda p: p["frames"][0].update(focused=False)),
            ("state", lambda p: p["frames"][0].update(volumetric_fog=True)),
            ("gate", lambda p: p["mist_gate_checks"].update(near=False)),
            ("route", lambda p: p["runs"][0].update(reached_end=False)),
            ("settings", lambda p: p["settings"].update(vsync=1)),
            ("missing", lambda p: p["frames"].pop()),
            ("invalid", lambda p: p["frames"][0].update(frame_ms=float("nan"))),
            ("time", lambda p: p["frames"][1].update(end_us=1)),
            ("stalled", lambda p: [row.update(mist_phase=1) for row in p["frames"] if "-on-" in row["pass"]]),
        ]
        for name, mutate in cases:
            with self.subTest(name=name):
                profile = fixture()
                mutate(profile)
                with self.assertRaises(ValueError):
                    verify(profile, REV)

if __name__ == "__main__":
    unittest.main()

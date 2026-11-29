#!/usr/bin/env python3
"""Validate matched native mist evidence; report costs, not visual approval."""
import argparse
import json
import math
from pathlib import Path
import re
from statistics import median
from summarize_streaming_profile import frame_stats

PASSES = ("walk-mist-off-1", "walk-mist-on-1", "walk-mist-on-2", "walk-mist-off-2")
GATES = {"near", "retains_at_29m", "releases_at_35m", "no_readmit_at_29m",
         "readmits_near", "fog_disabled", "high_profile"}
METRICS = ("frame_ms", "render_cpu_ms", "render_gpu_ms")

def require(condition, message):
    if not condition:
        raise ValueError(message)

def finite(value):
    return type(value) in (int, float) and math.isfinite(value)

def verify(profile, revision):
    require(re.fullmatch(r"[0-9a-f]{40}", revision) is not None, "full revision required")
    require(profile["revision"] == revision, "revision mismatch")
    require("RTX 3060" in profile["adapter"] and profile["driver"] == "vulkan"
            and profile["resolution"] == [1920, 1080], "native target mismatch")
    require({"--measure", "--profile", "--trace-only", "--mist-ab"} <= set(profile["arguments"]),
            "wrong capture mode")
    settings = profile["settings"]
    require(settings["profile"] == "cinematic" and settings["vsync"] == 0
            and settings["scale"] == 1 and settings["fog"] is True
            and settings["ssr"] is True and settings["ssil"] is True
            and settings["ambient_occlusion"] is True and settings["glow"] is True
            and settings["ssr_steps"] == 64 and settings["physics_hz"] == 60,
            "unmatched renderer settings")
    gates = profile["mist_gate_checks"]
    require(set(gates) == GATES and all(value is True for value in gates.values()),
            "mist gate failure or missing probe")
    routes = profile["runs"]
    require([route["file"] for route in routes] == [name + ".csv" for name in PASSES],
            "missing or misordered route")
    for route in routes:
        require(route["reached_end"] is True and finite(route["distance_z_m"])
                and 44.5 <= route["distance_z_m"] <= 46.0
                and finite(route["frames"]) and route["frames"] >= 60,
                "incomplete or unmatched walk")
    frames = profile["frames"]
    require(240 <= len(frames) < 24000, "missing or capped draw trace")
    groups = {name: [] for name in PASSES}
    previous_time = 0
    previous_pass = 0
    for row in frames:
        name = row["pass"]
        require(name in groups, "unexpected pass")
        index = PASSES.index(name)
        require(index >= previous_pass and finite(row["end_us"])
                and row["end_us"] > previous_time, "out-of-order draw trace")
        previous_time, previous_pass = row["end_us"], index
        require(row["focused"] is True, "window lost focus: " + name)
        enabled = "-on-" in name
        require(row["volumetric_fog"] is enabled, "unexpected fog state: " + name)
        phase = row["mist_phase"]
        require(finite(phase) and (0 <= phase < 48 if enabled else phase == -1),
                "invalid mist phase: " + name)
        require(all(finite(row[key]) and row[key] >= 0 for key in METRICS)
                and row["frame_ms"] > 0, "invalid timing sample")
        groups[name].append(row)
    reports = {}
    for name, rows in groups.items():
        require(len(rows) >= 60, "too few draws: " + name)
        require(any(row["render_gpu_ms"] > 0 for row in rows), "no GPU timing: " + name)
        if "-on-" in name:
            advances = [(b["mist_phase"] - a["mist_phase"]) % 48
                        for a, b in zip(rows, rows[1:])]
            require(all(delta <= .25 for delta in advances) and sum(advances) >= 1,
                    "mist phase stalled or discontinuous: " + name)
        reports[name] = {key: frame_stats([row[key] for row in rows]) for key in METRICS}
    deltas = {}
    for key in METRICS:
        deltas[key] = {}
        for stat in ("median_ms", "p95_ms", "p99_ms"):
            off = median(reports[name][key][stat] for name in PASSES if "-off-" in name)
            on = median(reports[name][key][stat] for name in PASSES if "-on-" in name)
            deltas[key][stat] = round(on - off, 3)
    return {"revision": revision, "passes": reports, "on_minus_off_ms": deltas,
            "note": "Evidence checks passed; timing differences are not automatic acceptance. "
                    "Compare both repeats, indoor transition and visual motion separately."}

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    parser.add_argument("--revision", required=True)
    args = parser.parse_args()
    try:
        profile = json.loads((args.directory / "stream-profile.json").read_text(encoding="utf-8-sig"))
        report = verify(profile, args.revision)
        for route in profile["runs"]:
            require((args.directory / route["file"]).is_file(), "missing raw F8 CSV")
        print(json.dumps(report, indent=2, allow_nan=False))
    except (OSError, ValueError, KeyError, TypeError, OverflowError) as exc:
        parser.exit(2, f"Invalid mist evidence: {exc}\n")

if __name__ == "__main__":
    main()

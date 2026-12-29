"""Compare full packaged 'time' drives, independent of render frame numbering."""

import argparse
import csv
import json
import math
import re
from pathlib import Path


# Fixed corridor stations, metres east. A five-metre window accommodates
# multiple physics steps between presented frames. Do not move these per run.
STATIONS = (2497, 2692, 2868, 3044, 3220)


def analyze(folder):
    log = (folder / "road.log").read_text(encoding="utf-8")
    setup = re.search(r"^PROOF time .*renderer=(.*)$", log, re.M)
    arrival = re.search(r"^ARRIVAL .*ticks=(\d+) grounded=(\d+).*condition=([\d.]+)", log, re.M)
    if not (setup and arrival and "DRIVE SAVE PASS" in log and "ERROR:" not in log):
        raise ValueError(f"{folder}: failed or incomplete campaign drive")
    if arrival[1] != arrival[2] or int(arrival[1]) != 5392 or float(arrival[3]) != 100:
        raise ValueError(f"{folder}: changed physics, road contact or damage")
    with (folder / "frames.csv").open(newline="") as stream:
        rows = [(float(r["x"]), float(r["wall_ms"])) for r in csv.DictReader(stream)]
    if not rows or rows[0][0] > 212 or rows[-1][0] < 3390 or any(
        not math.isfinite(x) or not math.isfinite(ms) or ms <= 0 for x, ms in rows
    ):
        raise ValueError(f"{folder}: invalid frame series")
    times = sorted(ms for _, ms in rows)
    peaks = {}
    for station in STATIONS:
        window = [(ms, x) for x, ms in rows if abs(x - station) <= 2.5]
        if not window:
            raise ValueError(f"{folder}: missing window at x={station}")
        ms, x = max(window)
        peaks[station] = dict(peak_ms=ms, x=x, samples=len(window))
    return {
        "setup": setup[1], "ticks": int(arrival[1]), "frames": len(times),
        "wall_fps": round(1000 * len(times) / sum(times), 2),
        "p50_p95_p99_max_ms": [times[math.ceil(len(times)*p)-1] for p in (.5, .95, .99, 1)],
        "over_16_67_33_3_50": [sum(t > w for t in times) for w in (16.67, 33.3, 50)],
        "windows": peaks,
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("drives", nargs="+", type=Path)
    parser.add_argument("--check", action="store_true", help="fail on a >33.3 ms candidate window")
    args = parser.parse_args()
    reports = [analyze(path) for path in args.drives]
    if len({run["setup"] for run in reports}) != 1:
        parser.error("mismatched adapters, dimensions, renderer or tick rate")
    print(json.dumps(reports, indent=2))
    if args.check and any(w["peak_ms"] > 33.3 for w in reports[-1]["windows"].values()):
        raise SystemExit("At least one candidate window exceeds 33.3 ms")


if __name__ == "__main__":
    main()

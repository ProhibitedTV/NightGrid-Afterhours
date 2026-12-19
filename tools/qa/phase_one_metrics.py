"""Compare two occupied Central Exchange drives, preserving per-pass workload and spikes."""
import argparse
import json
from pathlib import Path

import urban_compare as urban


def compare(before, after):
    runs = [path / "campaign" / "timing" for path in (before, after)]
    report = urban.compare(runs, "campaign", "timing", None)
    for name, folder in zip(("before", "after"), runs):
        info = json.loads((folder / "review.json").read_text())
        for lap, record in enumerate(report[name]):
            trace = urban.rows(folder / f"lap{lap}.csv")
            stages = urban.rows(folder / f"stream{lap}.csv")
            if record["unfocused"]:
                raise ValueError(f"Lost focus in {folder} lap {lap}")
            record["inventory_at_end"] = info[f"residency{lap}"]
            for key in ("visible_draws", "shadow_draws", "visible_objects", "shadow_objects",
                        "primitives", "nodes", "process_ms", "physics_ms"):
                record[key] = urban.quantiles([float(r[key]) for r in trace])
            record["total_build_ms"] = round(sum(float(r["stream_build_ms"]) for r in stages), 3)
            record["worst_stage"] = max(stages, key=lambda r: float(r["stream_build_ms"]))
            record["slowest_frames"] = sorted(trace, key=lambda r: -float(r["wall_ms"]))[:3]
    return report


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("before", type=Path)
    parser.add_argument("after", type=Path)
    args = parser.parse_args()
    print(json.dumps(compare(args.before, args.after), indent=2))

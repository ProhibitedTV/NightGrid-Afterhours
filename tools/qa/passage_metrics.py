"""Compare two matched daylight walks recorded by passage_walk.gd."""
import argparse
import csv
import json
import math
from pathlib import Path


def summary(folder, name):
    with (folder / (name + ".csv")).open() as stream:
        rows = list(csv.DictReader(stream))
    if not rows or float(rows[-1]["z"]) - float(rows[0]["z"]) < 20:
        raise ValueError(f"Incomplete route: {name}")

    def percentile(key, q):
        values = sorted(float(row[key]) for row in rows)
        return values[math.ceil(q * len(values)) - 1]

    times = [percentile("ms", x) for x in (.50, .95, .99, 1)]
    loads = [float(row["stream_us"]) for row in rows]
    return {
        "frames": len(rows), "wall_ms": times, "draws": int(percentile("draws", .5)),
        "objects": int(percentile("objects", .5)),
        "render_cpu_p95": percentile("cpu", .95), "gpu_p95": percentile("gpu", .95),
        "peak_engine_static_MiB": round(percentile("static", 1) / 2**20, 1),
        "peak_engine_video_MiB": round(percentile("video", 1) / 2**20, 1),
        "over_16_67": sum(float(row["ms"]) > 16.67 for row in rows),
        "stream_build_ms": round((loads[-1]-loads[0])/1000, 3),
    }


def compare(a, b):
    before, after = [json.loads((p/"review.json").read_text()) for p in (a, b)]
    for key in ("engine", "gpu", "driver", "method", "seed", "size", "scale", "physics_hz",
                "ssr", "ssao", "fog", "glow", "args"):
        if before[key] != after[key]:
            raise ValueError(f"Different {key}")
    results = {}
    for name in ("brickwater", "vesper-market", "afterhours", "north-quay"):
        pair = []
        for report in (before, after):
            shot = report["shots"]["day"+name]
            pair.append(shot)
            if shot["hour"] != 12.5 or shot["weather"] != "clear" or shot["film"] != 0:
                raise ValueError(f"Invalid daylight settings: {name}")
        for key in ("start", "end"):
            points = [tuple(map(float, shot[key].strip("()").split(","))) for shot in pair]
            if math.dist(*points) > .25:
                raise ValueError(f"Different {name} {key}")
        results[name] = [summary(p, name) for p in (a, b)]
    return results


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for folder in ("before", "after"):
        parser.add_argument(folder, type=Path)
    args = parser.parse_args()
    print(json.dumps(compare(args.before, args.after), indent=2))

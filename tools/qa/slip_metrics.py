"""Summarise only the native, uncapped slip_views --timing runs."""
import csv
import json
import math
from pathlib import Path
import sys


def quantiles(values):
    data = sorted(values)
    return [round(data[math.ceil(len(data) * q) - 1], 3) for q in (.5, .95, .99, 1)]


def report(file):
    with file.open(encoding="utf-8") as src:
        rows = list(csv.DictReader(src))
    wall = [float(r["wall_ms"]) for r in rows]
    if len(wall) < 60 or min(wall) <= 0:
        raise ValueError(f"Incomplete native capture {file}")
    result = {"frames": len(rows), "interval_ms": quantiles(wall),
              "over_16_67_ms": sum(t > 1000/60 for t in wall),
              "over_33_33_ms": sum(t > 1000/30 for t in wall),
              "peak_video_MiB": round(max(int(r["video_bytes"]) for r in rows) / 2**20, 2),
              "draw_calls": quantiles([int(r["calls"]) for r in rows]),
              "pipeline_delta": int(rows[-1]["pipelines"]) - int(rows[0]["pipelines"])}
    for metric in ("viewport_cpu_ms", "viewport_gpu_ms"):
        times = [float(r[metric]) for r in rows]
        result[metric] = quantiles(times) if any(times) else None
    return result


if __name__ == "__main__":
    print(json.dumps({d: [report(Path(d) / f"lap{lap}.csv") for lap in (0, 1)]
                      for d in sys.argv[1:]}, indent=2))

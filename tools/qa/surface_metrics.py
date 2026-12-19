"""Check native pose and settings parity, then summarize uncapped dwell traces."""
import argparse
import csv
import json
import math
from pathlib import Path


def measure(file):
    with file.open() as stream:
        rows = list(csv.DictReader(stream))
    if len(rows) != 120:
        raise ValueError(f"Expected 120 samples in {file}")

    def quantile(name, p):
        series = sorted(float(r[name]) for r in rows)
        if not all(math.isfinite(v) and v >= 0 for v in series):
            raise ValueError(f"Invalid {name} in {file}")
        return series[math.ceil(len(rows)*p)-1]

    if quantile("gpu", .5) == 0 or quantile("cpu", .5) == 0:
        raise ValueError(f"No render measurement in {file}")
    return {
        "wall_ms": [quantile("wall", p) for p in (.5, .95, .99, 1)],
        "above_16_67": sum(float(row["wall"]) > 16.67 for row in rows),
        "render_cpu_p95": quantile("cpu", .95), "gpu_p95": quantile("gpu", .95),
        **{key: int(quantile(key, .5)) for key in ("draws","shadow","objects")},
        **{key+"_peak_MiB": round(quantile(key, 1)/2**20, 2) for key in ("static","video","texture")}
    }


def compare(paths):
    output = {}
    for path in paths:
        info = json.loads((path/"review.json").read_text())
        source = json.loads((path/"source.json").read_text(encoding="utf-8-sig"))
        if not info["shots"] or info["size"] != "(1920, 1080)" or info["scale"] != 1:
            raise ValueError(f"Missing native shots at {path}")
        settings = {k:info[k] for k in ("driver","method","engine","gpu","physics_hz","seed",
                                         "size","scale","ssao","ssr","fog","glow","shots")}
        settings["driver_sha256"] = source["script_sha256"]
        for key in ("tonemap","exposure","sdfgi","volumetric"):
            if key in info:
                settings[key] = info[key]
        if output.setdefault("settings", settings) != settings:
            mismatch = [k for k in settings if settings[k] != output["settings"][k]]
            raise ValueError(f"Settings mismatch in {path}: {mismatch}")
        for name in settings["shots"]:
            if not (path/(name+".jpg")).is_file():
                raise ValueError(f"Missing {name} at {path}")
        traces = {f.stem: measure(f) for f in sorted(path.glob("*.csv"))}
        if not traces or (output.get("runs") and traces.keys() != output["runs"][0]["poses"].keys()):
            raise ValueError(f"Unmatched traces at {path}")
        output.setdefault("runs",[]).append({"id":path.parents[1].name,
            "occlusion":info.get("occlusion"),"ready_ms":info["ready_ms"],"poses":traces})
    return output


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("timing_directories", type=Path, nargs="+")
    print(json.dumps(compare(cli.parse_args().timing_directories), indent=2))

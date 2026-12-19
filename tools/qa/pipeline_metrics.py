"""Summarize exported campaign/assembly probes without averaging frame rates or filtering hitches."""
import argparse
import csv
import gzip
import json
import math
import re
from collections import defaultdict
from datetime import datetime
from pathlib import Path


def read(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def rows(path):
    with path.open(encoding="utf-8-sig", newline="") as f:
        return [{k: float(v) for k, v in row.items()} for row in csv.DictReader(f)]


def quantiles(values):
    data = sorted(values)
    if not data or not all(map(math.isfinite, data)):
        raise ValueError("missing or invalid samples")
    return [round(data[math.ceil(len(data)*p)-1], 4) for p in (.50, .95, .99, 1)]


def summarize(samples):
    wall = [s.get("wall_ms", s.get("wall")) for s in samples]
    if min(wall) <= 0:
        raise ValueError("non-positive interval")
    out = dict(frames=len(wall), fps=round(len(wall)*1000/sum(wall), 2),
               over=[sum(w > t for w in wall) for t in (16.67, 33.3, 50)],
               slowest_index=wall.index(max(wall)))
    for k in samples[0]:
        if k not in {"x", "z", "focus", "static", "static_bytes"}:
            out[k] = quantiles(s[k] for s in samples)
    return out


def trace(doc, split):
    # The first interval straddles probe arming. Preserve it in the archive.
    frames = [dict(zip(doc["columns"], f, strict=True)) for f in doc["frames"][1:]]
    excluded = {"layers", "elapsed", "x", "z"}
    if split:
        # Overlapping callbacks can deliver stale phase stamps. Retain raw
        # markers but do not claim a serial decomposition of these frames.
        excluded.update(("physics_phase", "idle_to_pre", "pre_post", "post_to_start"))
    result = {k: quantiles(f[k] for f in frames) for k in doc["columns"] if k not in excluded}
    result["layers_us"] = {k: quantiles(f["layers"].get(k, 0) for f in frames)
                           for k in sorted(set().union(*(f["layers"] for f in frames)))}
    result["slow"] = [{k: v for k, v in f.items() if k not in excluded or k in ("layers", "z", "elapsed")}
                      for f in sorted(frames, key=lambda f: -f["wall"])[:4]]
    events = defaultdict(list)
    for e in doc["events"]:
        events[e["category"]].append(e["duration_us"])
    result["events_us"] = {k: quantiles(v) for k, v in events.items()}
    return result


def hardware(folder, info, archive):
    low, high = info["start0"], info["end1"]
    result = {}
    for name, fmt in (("engines", "%m/%d/%Y"), ("nvidia", "%Y/%m/%d")):
        data = []
        with (folder / (name + ".csv")).open(encoding="utf-8-sig", newline="") as f:
            reader = csv.reader(f, skipinitialspace=True)
            header = next(reader)
            for row in reader:
                if len(row) != len(header) or not row[0][:1].isdigit():
                    continue
                when = datetime.strptime(row[0], fmt + " %H:%M:%S.%f").timestamp()
                if not low <= when <= high:
                    continue
                if name == "engines":
                    item = {"dedicated": float(row[-2]), "shared": float(row[-1])}
                    for key, value in zip(header[1:-2], row[1:-2]):
                        engine = key.split("engtype_")[-1].split(")")[0]
                        if value.strip():
                            item[engine] = max(item.get(engine, 0), float(value))
                else:
                    item = dict(zip(("core_MHz", "mem_MHz", "gpu_pct", "mem_activity_pct",
                                     "used_MiB", "watts"), map(float, row[3:]), strict=True))
                    item["pstate"] = row[2]
                data.append([when, item])
        archive[name] = data
        result[name] = {k: quantiles(v[k] for _, v in data if k in v)
                        for k in data[0][1] if k != "pstate"}
        if name == "nvidia":
            result[name]["states"] = sorted({v["pstate"] for _, v in data})
    threads = defaultdict(list)
    with (folder / "threads.csv").open() as f:
        for stamp, tid, total in csv.reader(f):
            if low <= int(stamp)/1000 <= high:
                threads[tid].append((int(stamp), int(total)))
    ratios = [(v[-1][1]-v[0][1])/(v[-1][0]-v[0][0]) for v in threads.values()
              if v[-1][0]-v[0][0] > (high-low)*900]
    result["top_core_fractions"] = [round(x, 3) for x in sorted(ratios, reverse=True)[:8]]
    archive["thread_samples_ms"] = list(threads.values())
    return result


def run(folder):
    info = read(folder / "review.json")
    source = read(folder / "source.json")
    if (info["size"], info["scale"], info["physics_hz"], info["driver"], info["method"],
        info["gpu"], info["seed"]) != ("(1920, 1080)", 1, 60, "vulkan", "forward_plus",
                                       "NVIDIA GeForce RTX 3060", 834726):
        raise ValueError(f"Unexpected comparison settings at {folder}")
    if "render_tid" in info and (info["render_tid"] != info["main_tid"]) != (source["thread"] == "separate"):
        raise ValueError("Render thread mismatch")
    process = rows(folder / "process.csv")
    out = {"source": source, "ready_ms": info["ready_ms"],
           "peak_working_MiB": round(max(p["working_bytes"] for p in process)/2**20),
           "peak_private_MiB": round(max(p["private_bytes"] for p in process)/2**20)}
    archive = dict(source=source, info=info, process=process)
    for key in ["lap0", "lap1", "enter", "exit", *info["shots"]]:
        path = folder / (key + ".csv")
        if not path.exists():
            if key in info:
                raise ValueError(f"Missing {path}")
            continue
        data = archive[key] = rows(path)
        summary = out[key] = summarize(data)
        if key.startswith("lap"):
            ix = key[-1]
            if len(data) != info[key]["frames"]:
                raise ValueError("Incomplete lap")
            summary.update(info[key], peak_kph=round(info["peak_speed_kph"+ix], 2))
            stream = archive["stream"+ix] = rows(folder / ("stream"+ix+".csv"))
            summary["stream"] = {k: [round(sum(f[k] for f in stream), 3), max(f[k] for f in stream)]
                                 for k in ("stream_build_ms", "stream_stage_steps", "loaded_blocks")}
            if source["trace"]:
                doc = archive["diagnostic"+ix] = read(folder / ("diagnostic"+ix+".json"))
                out["trace"+ix] = trace(doc, source["thread"] == "separate")
    if source["counters"]:
        out["hardware"] = hardware(folder, info, archive)
    if source["gpu_profile"]:
        log = (folder / "run.log").read_text(encoding="utf-8-sig").split("URBAN drive ")[1]
        passes = defaultdict(list)
        for k, t in re.findall(r"^\s*-(.*?): ([0-9.]+)ms", log, re.M):
            passes[k].append(float(t))
        archive["repeat_gpu_ms"] = passes
        out["repeat_gpu_ms"] = {k: quantiles(v) for k, v in passes.items()}
    return out, archive


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("runs", nargs="+")
    ap.add_argument("--root", type=Path, default=Path("qa-output/urban"))
    ap.add_argument("--out", type=Path, required=True)
    args = ap.parse_args()
    args.out.mkdir(exist_ok=True, parents=True)
    summaries, archives, settings = {}, {}, {}
    for tag in args.runs:
        item, archive = run(args.root / ("pipe-" + tag))
        route = item["source"]["route"]
        fields = ["engine", "shots", "ssao", "ssr", "fog", "glow", "tonemap", "hour0", "hour1",
                  "occlusion", "exposure", "shadow_distance"]
        signature = [archive["info"].get(k) for k in fields]
        for lap in ("lap0", "lap1"):
            if lap in item:
                signature.extend(item[lap][k] for k in ("weather", "film"))
        if settings.setdefault(route, signature) != signature:
            raise ValueError("Unmatched conditions in " + tag)
        summaries[tag], archives[tag] = item, archive
        for k, v in item.items():
            if isinstance(v, dict) and "fps" in v:
                print(tag, k, v["fps"], v.get("wall_ms", v.get("wall")), v["over"], v["draws"][0])
    (args.out / "metrics.json").write_text(json.dumps(summaries, indent=1)+"\n", encoding="utf-8")
    raw = json.dumps(archives, separators=(",", ":")).encode()
    (args.out / "frames.json.gz").write_bytes(gzip.compress(raw, mtime=0))


if __name__ == "__main__":
    main()

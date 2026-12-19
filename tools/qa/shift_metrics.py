"""Summarize source-project A/B stations separately from release driving."""
import argparse
import gzip
import json
from pathlib import Path
from pipeline_metrics import read, rows, summarize


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--root', type=Path, default=Path("qa-output/urban"))
    ap.add_argument('--out', type=Path, required=True)
    ap.add_argument('--passages', action='store_true', help='Check surface_review captures including untimed views')
    ap.add_argument('runs', nargs='+')
    args = ap.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    summary, raw, poses = {}, {}, {}
    settings = None
    for tag in args.runs:
        folder = args.root / ("pipe-" + tag)
        info = read(folder / 'review.json')
        keys = ("gpu", "driver", "engine", "method", "physics_hz", "size", "seed", "scale", "exposure",
                "tonemap", "ssil", "fog", "glow", "ssr", "ssao")
        keys += ("sdfgi", "occlusion", "volumetric") if args.passages else ("walls", "shadow_distance", "vsync")
        signature = [info[k] for k in keys]
        if args.passages:
            timed = set(info["shots"]) if "--lining-detail" in info["args"] else {
                "coil", "supper", "pickup", "shelter", "supper-rain", "drain-rain"}
            if not info["ssil"] and "--lining-detail" not in info["args"]:
                timed.add("supper-ssil")
            if not timed or not timed.issubset(info["shots"]):
                raise ValueError(f"missing passage stations in {tag}")
            signature.append(set(info["shots"]))
        if settings is None:
            settings = signature
        if signature != settings or info["size"] != "(1920, 1080)" or info["method"] != "forward_plus":
            raise ValueError(f"settings changed in {tag}")
        raw[tag] = {"info": info}
        summary[tag] = {}
        for name, pose in info["shots"].items():
            if poses.setdefault(name, pose) != pose:
                raise ValueError(f"unmatched view {tag}/{name}")
            if args.passages:
                if not (folder / (name+".jpg")).is_file():
                    raise ValueError(f"missing photo {tag}/{name}")
                if name not in timed:
                    continue
            data = rows(folder / (name+".csv"))
            if len(data) != 120:
                raise ValueError(f"short capture {tag}/{name}")
            result = summarize(data)
            summary[tag][name] = result
            raw[tag][name] = data
            print(tag, name, result["wall"], result["gpu"][0], result["draws"][0])
        if "walk" in info:
            if poses.setdefault("walk", info["walk"]) != info["walk"]:
                raise ValueError("unmatched pedestrian route")
            if len(list(folder.glob("frame*.jpg"))) != info["walk"][-1]:
                raise ValueError("incomplete pedestrian route")
            summary[tag]["walk"] = info["walk"]
    (args.out/"stations.json").write_text(json.dumps(summary, indent=1)+"\n", encoding="utf8")
    (args.out/"stations.json.gz").write_bytes(gzip.compress(json.dumps(raw).encode(),mtime=0))


if __name__ == "__main__":
    main()

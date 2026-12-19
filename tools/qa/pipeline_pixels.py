"""Check original 1080p JPEG frames before video encoding. Requires Pillow."""
import argparse
import json
from pathlib import Path

from PIL import Image, ImageChops, ImageStat


def compare(base, target):
    reference, candidate = [json.loads((p/"review.json").read_bytes()) for p in (base, target)]
    keys = ("gpu", "method", "size", "engine", "driver", "scale", "physics_hz", "seed",
            "ssao", "ssr", "glow", "fog", "shots", "hour0", "lap0", "film_fps",
            "tonemap", "shadow_distance", "exposure", "jpg_quality")
    mismatch = [k for k in keys if reference.get(k) != candidate.get(k)]
    files = sorted(base.glob("*.jpg"))
    names = [f.name for f in files]
    expected = reference.get("lap0", {}).get("frames", len(reference["shots"]))
    if mismatch or not files or len(files) != expected or names != sorted(f.name for f in target.glob("*.jpg")):
        raise ValueError(f"Unmatched views or settings at {target.name}, mismatches {mismatch}")
    changes = []
    for f in files:
        g = target / f.name
        if f.read_bytes() == g.read_bytes():
            continue
        with Image.open(f) as i, Image.open(g) as j:
            if i.size != j.size or i.size != (1920, 1080):
                raise ValueError(f"Invalid frame size at {f.name}")
            diff = ImageChops.difference(i, j)
            red, green, blue = diff.split()
            hist = ImageChops.lighter(ImageChops.lighter(red, green), blue).histogram()
            changes.append(dict(name=f.name, bbox=diff.getbbox(),
                                mae=round(sum(ImageStat.Stat(diff).mean)/3, 7),
                                max_delta=max(h[1] for h in diff.getextrema()),
                                pixels=sum(hist[1:]), over8=sum(hist[9:]), over32=sum(hist[33:])))
    return dict(base=base.name, frames=len(files), different=changes)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("pairs", nargs="+", help="comma-separated before,after run names")
    ap.add_argument("--root", type=Path, default=Path("qa-output/urban"))
    ap.add_argument("--out", type=Path, required=True)
    args = ap.parse_args()
    data = {}
    for pair in args.pairs:
        a, b = pair.split(",")
        data[b] = compare(args.root / ("pipe-" + a), args.root / ("pipe-" + b))
    args.out.write_text(json.dumps(data, indent=1)+"\n", encoding="utf-8")


if __name__ == "__main__":
    main()

"""Summarize matched Exchange runs. Reject mismatched camera or renderer settings."""
import argparse
import json
from pathlib import Path

import phase_one_metrics
import surface_metrics
import urban_compare


def read(path, name):
    return json.loads((path / f"{name}.json").read_text(encoding="utf-8-sig"))


def views(runs):
    result = surface_metrics.compare(runs)
    for folder, run in zip(runs, result["runs"], strict=True):
        meta = read(folder, "review")
        run["revision"] = read(folder, "source")["revision"]
        for key in ("occlusion", "shadow_distance"):
            if result["settings"].setdefault(key, meta[key]) != meta[key]:
                raise ValueError(f"Changed {key} at {folder}")
        if "exchange_discovery" in meta:
            # Masking happens only after the final capture.
            run["paused_draw_delta"] = {
                label: dict(visible=visible, shadow=shadow, nodes=nodes)
                for _, visible, shadow, nodes, label in meta["exchange_discovery"]
                if label != "rest"
            }
    return result


def spans(runs):
    result = {}
    controls = None
    for folder in runs:
        meta = read(folder, "review")
        source = read(folder, "source")
        settings = [meta[key] for key in urban_compare.SETTINGS] + [source["script_sha256"]]
        if controls is not None and settings != controls:
            raise ValueError(f"Changed stream driver or settings at {folder}")
        controls = settings
        laps = []
        for lap in range(2):
            measured = urban_compare.metrics(folder, "campaign", meta, lap)
            records = meta[f"stages{lap}"]
            samples = [float(row["stream_build_ms"]) for row in urban_compare.rows(folder / f"stream{lap}.csv")
                       if int(row["stream_stage_steps"])]
            if len(records) != measured["stream_steps"] or len(records) != len(samples):
                raise ValueError(f"Incomplete stage trace {folder}, lap {lap}")
            stages = []
            for event, value in zip(records, samples, strict=True):
                # The reporting span includes a few extra microseconds of dictionary construction.
                if abs(event["duration_us"] / 1000 - value) > .2:
                    raise ValueError(f"Unmatched span {folder}, lap {lap}")
                stages.append({**event["detail"], "build_ms":value})
            laps.append({"total_ms":round(sum(samples),3), "peak_ms":max(samples), "steps":stages})
        result[folder.parents[1].name] = laps
    return result


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("mode", choices=["drive", "views", "spans"])
    cli.add_argument("runs", type=Path, nargs="+", help="urban_review run roots, reference first")
    args = cli.parse_args()
    if len(args.runs) < 2:
        cli.error("supply reference and candidate")
    if args.mode == "drive":
        result = {}
        for root in args.runs[1:]:
            pair = phase_one_metrics.compare(args.runs[0], root)
            for stage, path, revision, ready in zip(("before","after"), (args.runs[0],root),
                                                      pair["revisions"],pair["ready_ms"],strict=True):
                result[path.name] = {"revision":revision,"ready_ms":ready,"quantiles":pair["quantiles"],
                                     "laps":pair[stage]}
    else:
        folders = [p/"campaign"/"timing" for p in args.runs]
        result = views(folders) if args.mode=="views" else spans(folders)
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()

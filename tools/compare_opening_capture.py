#!/usr/bin/env python3
"""Build a local side-by-side review from two verified native storyboards."""
import argparse
import html
import json
import math
import os
from pathlib import Path
from urllib.parse import quote

from check_opening_capture import NAMES, require, verify


def compare(baseline, candidate, base_revision, candidate_revision, output):
    require(base_revision != candidate_revision, "Comparison requires distinct revisions")
    verify(baseline, base_revision, integrated=True)
    verify(candidate, candidate_revision, integrated=True)
    old = json.loads((baseline / "capture.json").read_text(encoding="utf-8"))
    new = json.loads((candidate / "capture.json").read_text(encoding="utf-8"))
    require(old["adapter"] == new["adapter"], "GPU adapter changed")
    require(old.get("engine") == new.get("engine"), "Godot engine version changed")
    hour_delta = abs(old["hour"] - new["hour"])
    require(min(hour_delta, 24 - hour_delta) <= .02, "Capture time of day differs")
    require(not output.exists(), "Refusing to overwrite existing review")
    output.parent.mkdir(parents=True, exist_ok=True)

    def image_link(directory, name):
        relative = os.path.relpath(directory.resolve() / name, output.parent.resolve())
        return html.escape(quote(Path(relative).as_posix()), quote=True)

    rows = []
    for name, a, b in zip(NAMES, old["shots"], new["shots"]):
        title = html.escape(name.removesuffix(".png"))
        camera_delta = math.dist(a["camera_local"], b["camera_local"])
        actor_delta = math.dist(a["actor_local"], b["actor_local"])
        rows.append(f'<section><h2>{title}</h2><p>Camera displacement: {camera_delta:.3f} m; '
                    f'actor displacement: {actor_delta:.3f} m; '
                    f'FOV: {a["camera_fov"]:.1f}° → {b["camera_fov"]:.1f}°. '
                    f'{"Identical image digest." if a["sha256"] == b["sha256"] else "Different image digests."}</p>'
                    '<div class="pair">' +
                    ''.join(f'<figure><figcaption>{label}</figcaption>'
                            f'<a href="{image_link(directory, name)}"><img loading="lazy" '
                            f'src="{image_link(directory, name)}" alt="{label} {title}"></a></figure>'
                            for label, directory in (("Baseline", baseline), ("Candidate", candidate))) +
                    '</div></section>')
    page = ('<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" '
            'content="width=device-width,initial-scale=1"><title>NightGrid opening comparison</title>'
            '<style>body{font:16px system-ui;background:#17191d;color:#eee;margin:24px auto;max-width:1920px;padding:0 16px}'
            '.pair{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:12px}'
            'figure{margin:0}img{width:100%;height:auto;display:block}section{border-top:1px solid #555;margin:24px 0}'
            'figcaption{padding:6px 0}a{color:#a7d8e2}@media(max-width:600px){.pair{grid-template-columns:1fr}}</style>'
            f'<h1>NightGrid opening: native A/B review</h1><p>Baseline: <code>{base_revision}</code><br>'
            f'Candidate: <code>{candidate_revision}</code><br>{html.escape(old["adapter"])} · '
            f'1920 × 1080 · Forward+ / Vulkan · hour {old["hour"]:.2f}</p>'
            '<p>Both original storyboards passed integrity verification. Camera changes alter composition; '
            'image differences are not a quality score. Inspect original frames at full size by clicking. '
            'These captures are not a performance benchmark.</p>' + ''.join(rows) + '</html>')
    with output.open("x", encoding="utf-8") as stream:
        stream.write(page)
    return len(rows)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path)
    parser.add_argument("candidate", type=Path)
    parser.add_argument("--base-revision", required=True)
    parser.add_argument("--candidate-revision", required=True)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    try:
        count = compare(args.baseline, args.candidate, args.base_revision, args.candidate_revision, args.output)
    except (ValueError, OSError, KeyError, TypeError) as exc:
        parser.exit(1, f"OPENING_AB FAIL: {exc}\n")
    print(f"OPENING_AB PASS: {count} paired original frames, visual judgment still required: {args.output}")


if __name__ == "__main__":
    main()

"""Screen draft street geometry against a native Morrow Bay survey, not lane clearance."""
import argparse
import collections
import json
import math
from pathlib import Path

from street_network_candidates import build, validate


def distance(point, a, b):
    dx, dz = b[0] - a[0], b[1] - a[1]
    t = max(0, min(1, ((point[0] - a[0]) * dx + (point[1] - a[1]) * dz)
                   / (dx * dx + dz * dz)))
    return math.hypot(point[0] - a[0] - t * dx, point[1] - a[1] - t * dz)


def segment_hits_box(a, b, low, high, margin):
    """Intersect a segment with an expanded XZ box; conservative at corners."""
    start, end = 0.0, 1.0
    for axis, world_axis in enumerate((0, 2)):
        lo, hi = low[world_axis] - margin, high[world_axis] + margin
        direction = b[axis] - a[axis]
        if direction == 0:
            if not lo <= a[axis] <= hi:
                return False
            continue
        t0, t1 = sorted(((lo - a[axis]) / direction, (hi - a[axis]) / direction))
        start, end = max(start, t0), min(end, t1)
        if start > end:
            return False
    return True


def screen(survey, plan, anchor_buffer=3.0):
    anchors = survey["anchors_world_m"]
    blocks = survey["streamed_block_collision"]
    if survey["schema"] != 1 or survey["layout_version"] != 2 or len(blocks) != 64 or not anchors:
        raise ValueError("Expected a complete schema-1 native v2 parcel survey")
    if not math.isfinite(anchor_buffer) or anchor_buffer < 0:
        raise ValueError("Nonnegative finite anchor buffer required")
    boxes = []
    unprojected = collections.Counter()
    for block_id, block in sorted(blocks.items()):
        unprojected.update(block["unprojected_shapes"])
        for path, box in sorted(block["boxes"].items()):
            lo, hi = box["min_m"], box["max_m"]
            if not all(math.isfinite(v) for v in lo + hi) or any(x > y for x, y in zip(lo, hi)):
                raise ValueError(f"Invalid collider bounds: {block_id}/{path}")
            # Exclude ground/curb pads and high overhangs, not solid walls.
            if hi[1] > 0.30 and lo[1] < 4.0:
                boxes.append((block_id, path, lo, hi))
    results = []
    for edge in sorted(plan["edges"], key=lambda item: item["id"]):
        a, b = plan["nodes"][edge["a"]], plan["nodes"][edge["b"]]
        half_width = edge["paved_width_m"] * 0.5
        anchor_hits = [name for name, (x, _, z) in sorted(anchors.items())
                       if distance((x, z), a, b) <= half_width + anchor_buffer]
        box_hits = [f"{block}/{path}" for block, path, lo, hi in boxes
                    if segment_hits_box(a, b, lo, hi, half_width)]
        results.append({"edge": edge["id"], "class": edge["class"],
                        "anchors_near_pavement": anchor_hits, "streamed_boxes_near_pavement": box_hits})
    return {"schema": 1, "status": "screening-only", "anchor_buffer_m": anchor_buffer,
            "unprojected_shapes": dict(unprojected), "edges": results}


def block_shortlist(survey):
    """Rank interior non-landmark blocks, leaving the outer 8 m untouched."""
    anchors = survey["anchors_world_m"]
    results = []
    for block_id, block in survey["streamed_block_collision"].items():
        x, z = map(int, block_id.split(","))
        if not (-3 <= x <= 2 and -3 <= z <= 2) or block["landmark"] or block["unprojected_shapes"]:
            continue
        x0, z0, x1, z1 = x * 58 + 8, z * 58 + 8, (x + 1) * 58 - 8, (z + 1) * 58 - 8
        def clearance(at):
            px, _, pz = at
            return math.hypot(max(x0 - px, 0, px - x1), max(z0 - pz, 0, pz - z1))
        margin, nearest = min((clearance(point), name) for name, point in anchors.items())
        if margin >= 5.0:
            results.append({"block": block_id, "district": block["district"],
                            "inset_min_xz_m": [x0, z0], "inset_max_xz_m": [x1, z1],
                            "nearest_anchor": nearest, "anchor_clearance_m": round(margin, 3)})
    return sorted(results, key=lambda row: (-row["anchor_clearance_m"], row["block"]))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("survey", type=Path, help="JSON from survey_morrow_bay.gd")
    parser.add_argument("--anchor-buffer", type=float, default=3.0)
    args = parser.parse_args()
    plan = build()
    validate(plan)
    survey = json.loads(args.survey.read_text(encoding="utf-8"))
    report = screen(survey, plan, args.anchor_buffer)
    report["parcel_shortlist"] = block_shortlist(survey)
    print(json.dumps(report, indent=2, sort_keys=True))


if __name__ == "__main__":
    main()

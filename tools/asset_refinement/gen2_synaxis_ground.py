"""Build the fixed, lightmapped Synaxis ground-floor envelope in lot-local metres."""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from gen2_synaxis_architecture import build, ROOT
from synaxis_frontage_layout import front_wall_boxes, window_boxes
from synaxis_retained_campus import (east_wall_boxes, annex_boxes, PODIUM, BREAKROOM,
                                     ROUTE, EGRESS_ROUTE, PARTY_OFFSET)


def ground(kit, glazed=False, campus=False):
    slab = kit.slab
    slab("Floor", (0, -.15, 0), (17, .30, 20), "Stone", .003)
    slab("Ceiling", (0, 3.50, 0), (17, .30, 20), "White", .003)
    walls = [
        ((0, 1.75, 10), (17, 3.50, .25)),
        ((-8.50, 1.75, -3.25), (.25, 3.50, 13.50)),
        ((-8.50, 1.75, 7.75), (.25, 3.50, 4.50)),
        ((-8.50, 3.05, 4.50), (.25, .90, 2.00)),
        *east_wall_boxes(campus),
        ((0, 3.15, -10), (2.60, .70, .25)),
        ((0, 3.15, -7.65), (2.60, .70, .24)),
        ((0, 1.50, -3.175), (.18, 3.00, 5.55)),
    ]
    walls.extend(front_wall_boxes(glazed))
    for x in (-4.90, 4.90):
        walls.append(((x, 1.75, -7.65), (7.20, 3.50, .24)))
    for center, size in walls:
        slab("Walls", center, size, "White", .004)
    for z in (-7.50, -2.50, 2.50, 7.50):
        for x in (-3.70, 3.70):
            if (x, z) != (3.70, 7.50):
                slab("Practicals", (x, 3.28, z), (3.20, .035, .28), "CabinDiffuser", .004)
    pitch = 5.30 / 4
    for panel in range(4):
        x = 5.20 + (panel - 1.5) * pitch
        slab("ReceptionStone", (x, 1.635, 9.848), (1.17 * pitch / 1.18, 2.93, .055),
             "Stone", .005, repeat=1.50)
    slab("ReceptionTrim", (5.20, .084, 9.856), (5.30, .168, .048), "Anodized", .003)
    slab("ReceptionTrim", (5.20, 3.129, 9.856), (5.30, .053, .048), "Anodized", .003)


if __name__ == "__main__":
    import argparse
    import json
    import hashlib
    argv = sys.argv[sys.argv.index("--")+1:] if "--" in sys.argv else []
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--glazed-candidate-out",type=Path)
    group.add_argument("--campus-candidate-out",type=Path)
    args = parser.parse_args(argv)
    if args.campus_candidate_out is not None:
        out = args.campus_candidate_out.resolve()
        root = ROOT.resolve()
        if out.exists() or out == root or root in out.parents or out in root.parents:
            raise ValueError("Use a new scratch output directory outside checkout")
        def retained_campus(kit):
            ground(kit, campus=True)
            for name, center, size, material in annex_boxes():
                kit.slab(name, center, size, material, .004)
        build("ground_envelope_campus_candidate", retained_campus, output=out)
        (out/"campus_layout.json").write_text(json.dumps({
            "mode":"candidate-not-production", "coordinate_system":"HQ-local metres",
            "recovered_from":"467c34ace01cfac0020f968dbd3753d7c872eb87",
            "east_wall_boxes":east_wall_boxes(True), "annex_boxes":annex_boxes(),
            "podium":PODIUM, "breakroom":BREAKROOM, "route":ROUTE,
            "egress_route":EGRESS_ROUTE, "party_offset":PARTY_OFFSET,
            "shell_sha256":hashlib.sha256((out/"ground_envelope_campus_candidate.glb").read_bytes()).hexdigest(),
            "requires_rebake":True
        },indent=2)+"\n",encoding="utf-8")
    elif args.glazed_candidate_out is None:
        build("ground_envelope", ground)
    else:
        out = args.glazed_candidate_out.resolve()
        root = ROOT.resolve()
        if out.exists() or out == root or root in out.parents or out in root.parents:
            raise ValueError("Use a new scratch output directory outside checkout")
        # Retain receiver names; no pane in the opaque lightmapped shell.
        # Actual transparent panes and their collisions are staged from
        # the companion datum after import, before separate native review.
        build("ground_envelope_glazed_candidate", lambda kit: ground(kit,glazed=True),output=out)
        (out/"frontage_layout.json").write_text(json.dumps({
            "mode":"candidate-not-production","coordinate_system":"HQ-local metres",
            "opaque_front_wall_boxes":front_wall_boxes(True),"transparent_pane_boxes":window_boxes(),
            "shell_sha256":hashlib.sha256((out/"ground_envelope_glazed_candidate.glb").read_bytes()).hexdigest(),
            "requires_rebake":True
        },indent=2)+"\n",encoding="utf-8")

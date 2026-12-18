# North Quay: flush edge inlay (QA only)

This separate QA branch leaves the #834 review head and ordinary Main unchanged. Before, the west and east dark trim were separate quads sitting 22 mm and 6 mm above their nearby faces. After, the photographed damp-surface material occupies the outer **100 mm** of the same 6.0 m wearing course, sharing exact coordinates and grade with the central dry bitumen at the two end tapers and the main section. This has no lowered trench, new water or outlet, no raised strip/coating, and adds no physics. Tactile geometry follows the visible ramp at a known, uniform 2 mm mesh skin. The existing whole ramp heights, art and curb openings outside these strips are not redesigned.

The before/control is the original #834 source-owned image (commit `4aead0f8`); the candidate is this branch, both using the same script flags `--visual-swap --crossing-foot --capture PATH` or the existing `--crossing-eye`. Do not compare against a bare Main image and attribute everything to the inlay. Optional `--dusk-wet` must be identical on both; the inlays use the actual registered damp paving material, not an independent wetness imitation.

Geometry check:

```
godot --headless --path . --script res://tools/qa/quay_inlay_geometry_smoke.gd
```

Run the contact witness against the imported **actual** Main in an isolated QA user profile, not a normal game save:

```sh
profile="$(mktemp -d /tmp/quay-placement-audit.XXXXXX)"
XDG_DATA_HOME="$profile" XDG_CONFIG_HOME="$profile" godot --headless --path . --fixed-fps 60 \
  --script res://tools/qa/quay_flush_contact_witness.gd
```

The production Cinder drives with actual input, chassis, wheel locations, and contact ray geometry across the relocated crossing on unchanged collision. The actual player follows a continuous pre-roll, traverses both visual curb positions, enters/egresses the original market, and returns. The proof is for unchanged physics, not for a real lowered surface, operable bus route, approved drain, accessibility code compliance, or built curb ramps.

**Still held:** the real crossing support is −0.080 m, while the present renderer-only toe is +0.020 m and its landing is +0.140 m. A genuinely lower shared plane at −0.076 m would require 84 mm to tie back to existing surrounding asphalt +0.008 m. There is only 2.1 m of owner-approved room south of this mouth; a 2% transverse design check requires 4.2 m. A real Main survey found no lower surrounding support/outlet. Resolving that larger discontinuity requires a longer controlled road/shoulder transition or a newly surveyed crossing station, an actual drainage path, and physical integration and yielding tests; the inlay intentionally does none of those.

# North Quay 28 m: opt-in connection proof

Run this after the 164 m diagnostic reports possible placement, not as a map change. It loads the real Godot Main scene and six original production parcels; it does not instantiate the graybox. It does not save or modify the playable map. The original Exchange is a covered, open-sided pavilion with real stalls. This probe goes through its existing opening to the center aisle; it does not claim a nonexistent hinged door or create a duplicate interior.

```sh
audit="$(mktemp -d /tmp/quay-placement-audit.XXXXXX)"
XDG_DATA_HOME="$audit" XDG_CONFIG_HOME="$audit" godot --headless --path . --fixed-fps 60 \
  --script res://tools/qa/quay_live_placement_proof.gd | tee "$audit/links.log"
```

- Two proposed through lanes are represented by bounding boxes, not tire physics; a 2.2×1.6×4.6 m car proxy and a conservative 2.5×3.15×10.5 m bus proxy make tangent-aligned 1 m shape casts. Both sides use a 12 m eased connection from the legacy X ±3.25 m lane references at Z −180/−232 and the 28 m straight section at X −3.375 and −6.625 m. Rotations between successive tangent poses are discretized; this does not certify low-speed steering, an active service bay, cross-flow, AI routing or tire grip.
- Floor rays run every meter on three lines over the complete 52 m including both ties. In the imported cloud worker all 159 rays met the base at Y −0.080 m. The proposed fixture crown at +0.008 m is 88 mm above that. A 4 m transition would average 2.2% longitudinal grade; actual raised ramp/crossfall still requires a drive and accessibility check. The audit applies no proposed grade.
- The actual playable player moves via the existing input actions from the crossing, across both ways, to and through the market opening, down the center aisle, and out. In the imported cloud worker all six legs stayed grounded for 827 physics frames. No gate or movement is simulated by a fake CharacterBody.
- Both unmodified navigation calls still anchor to X=0. Static geometry can accept the lane corridor; the live navigation graph cannot identify the new alignment. Do not stage a live road or preview that claims a connection until pavement, path followers, traffic and radar are tested against one opt-in topology.

`QUAY_LINK_PROOF_OK` is a pass only for these placement, floor and walking gates. The JSON before it carries the individual endpoints and witnesses.

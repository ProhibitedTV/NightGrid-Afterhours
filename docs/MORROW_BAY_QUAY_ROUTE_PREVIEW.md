# North Quay market route R1: actual Main preview

A QA-only 3D material and placement candidate in the playable Main scene. It uses the real market stalls, actual surrounding buildings and streets, and an isolated QA user directory. No graybox geometry, new collision, added shadows/lights, production launch flags, player save schema, traffic, AI routing, minimap, vehicle path handoff or default world script is changed.

The local preview edge is versioned as `morrow-north-quay-market-r1`: one 28 m market stretch at X −5 from Z −192 to −220, with two 12 m eased ties that meet the existing road center at X 0 / Z −180 and −232. The route includes a 53-station centerline and explicit legacy anchors as local QA node metadata. Only the previously measured two-lane 6.5 m throat is surfaced, not the conflict-prone 14 m full-width fixture. Original pavement stays in place. Flush edge ribbons and aligned crosswalk paint are visual-only; don't treat them as new curb collision, approved beacon/signaling, or an accessible raised crossing.

Run with the real project imported and a display:

```sh
audit="$(mktemp -d /tmp/quay-placement-audit.XXXXXX)"
export XDG_DATA_HOME="$audit" XDG_CONFIG_HOME="$audit"
godot --path . --script res://tools/qa/quay_market_route_preview.gd -- --capture "$audit/preview.png"
godot --path . --script res://tools/qa/quay_market_route_preview.gd -- --baseline --capture "$audit/original.png"
```

Add `--crossing-eye` for the fixed driver-eye review, or `--headless` before `--path` to run only the 106 placement rays and graph endpoints. Without a screenshot path the display stays open for inspection. The #833 physical route proof is required alongside this capture, but adding the visual treatment does not promote any road to production. A separate approval would require post-layout traffic routing, genuine vehicle steering and ground/crossfall, operational loading and preservation of real interiors, plus native performance and visual reviews.

## Source-owned marking study

The original 28m paint-over comparison is a rejected baseline for delivery: it doubled up pavement/edge paint and the crossing did not land. The optional `--visual-swap` is capture-only and does not enable a new road. It first plans all edits, then refuses to alter anything unless it identifies the actual two photo-road owners, exactly 392 m² of asphalt over Z −220…−192, exactly two original edge stripes and four center dashes, and 7.20 m² of non-colliding west sidewalk under the landing. Outside paint transforms, original surface materials, actual collision, signal timing, traffic, gameplay routes and saves stay unchanged. The production source files aren't patched.

The candidate uses Z −195.30, two marked stop bars on the corresponding travel lanes, one zebra between X −8 and −2 with no inherited paint in the cut, and two visible 1.8 m run / 120 mm rise landings with 2.4 m mouths. The ramps are geometry for visual review, not a claim of commissioned curb collision or accessibility. The east apron and west notch have no new PhysicsServer bodies. Do not treat the captured cut endpoints as a bus alignment or make the artwork live until the true longer alternate and both controls have been tested. Stop bar positions are a visual study only; engine braking, signal behavior and sight distance are not approved here.

For matched 67° capture pairs, use `--crossing-eye` or `--crossing-foot`, once with `--baseline` and once with `--visual-swap`. Both use the same fixed 12:30 light. A validated capture must print `QUAY_MARKING_OWNER_OK`; dummy/headless replay cannot read the real batched paint transforms and deliberately exits before any swap.

### Wearing-course construction limits

The 28 m visual cut deliberately ends at two resurfacing butt joints, not a pretend driveable connection. The dry photo-asphalt keeps the source material, world-space UV stationing and tangent. The 6.0 m wearing course eases the 12 mm height difference to the original Y +0.008 m datum over 0.48 m at the north and 0.40 m at the south. Each 25 mm dark sawcut remains inside the owned section; it isn't a lane marking. Nothing changes the zebra, two stop bars, visual ramp mouths, pre-existing markings outside the cut, camera poses, or game movement. The broader forecourt and changed roadway width still require actual longer tie-ins and traffic acceptance, not artwork at an engineering boundary.

The deterministic mesh check needs no renderer: `godot --headless --path . --script res://tools/qa/quay_course_joints_smoke.gd`. Verify both butt joints in the same-noon paired RTX study separately; no approved roadway is activated.

### Matched dusk/wet reference

Add `--dusk-wet` to both independently captured comparisons (one `--baseline`, one `--visual-swap`) with the same `--crossing-eye` or `--crossing-foot` setting. This uses the original rain sky and surface-film integrator, frozen at 19:15, with the same camera poses and exposure profile. It must print `QUAY_DUSK_WET_OK` preceded or followed by ordinary capture markers. This is a wet pavement reference, not a new precipitation simulation. No emissive road paint, art changes, collision changes, or gameplay lighting changes are introduced; the no-flag 12:30 capture remains unchanged. Review the two stop bars, zebra contrast, and both ramp mouths without letting glare or any new highlights substitute for real road clarity.

**Still not a live route:** The ramps and curb openings are visual. The existing player traversal proves the original flat collision route, not that an authored 120 mm ramp has accessible crossfall, curb landing, or reliable wheel contact. Original signals remain in authority; the QA runner only observed both stock vehicles clear their monitored zones and that a held gate qualified under green. It did not send or reserve a real bus through either intersection. A production switch still requires physical ramp grades/egress and full autonomous yielding, reservation and abort tests under congestion, red/yellow, walkers and other actors.

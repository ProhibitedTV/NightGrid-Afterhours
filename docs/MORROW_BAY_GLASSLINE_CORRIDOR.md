# Morrow Bay: Glassline corridor and city rollout

This is the first playable implementation slice under the [Cascadia master plan](CASCADIA_MASTER_PLAN.md) and [Morrow Bay street morphology](MORROW_BAY_STREET_MORPHOLOGY.md), not a parallel map. Start with the walk from the M-Line toward the existing venues and Quay Coffee. Grow by complete trips, not by placing the same storefront on every parcel.

## What to keep at the real addresses

Ground-plane notation below is (X, Z) in metres. The Z = -116 existing east-west road is the photographed street in front of the Glassline showcase, not the rail corridor. The elevated M-Line is on Z = -58. Names are gameplay labels unless marked design shorthand.

| Place | Existing location | Ownership / action |
| --- | --- | --- |
| M-Line / Helix Terminal | rail stop X = 116; rail Z = -58 | Transit platform, lift, stopping point and station address stay put. Survey the actual pedestrian route before moving a crossing. |
| Synaxis | block (1,-1), west lot, frontage near (76.5,-33.88) | Keep the campaign route, front approach, timing and sightline. Actual story interaction point is (76.5,-46.2). No road changes or replacement models in its authored scene. |
| Afterimage Lounge | block (1,-2), west lot, frontage near (76.5,-101.88) | Existing story venue, Iris, Glass Invoice and the patio are protected. Native footage showed they occupied what first looked like an ordinary lot. |
| Quay Coffee | block (2,-2), west lot, frontage (134.5,-101.88) | First authored frontage on a different ordinary lot. Existing walk-in, door hinge and collider; no new vendor system. Opt-in in [the Quay pilot](GLASSLINE_QUAY_PILOT.md). |

The sites above establish a transit anchor, story anchors and a quieter small-business destination. Do not portray the rail edge or neighboring blocks as finished. There is no approved diagonal street in the active city yet.

## Next passes, in order

1. **Finish the Quay frontage and its immediate corner.** Carry the brick/color treatment across the blank legacy wall returns. Fit the modeled frame and handle to the actual opening movement; do not replace the collision box with a large mesh. Give utility hardware, signs and plants clear addresses: building side, through-walk, curb furniture band. Design a second distinct service frontage, not another Quay Coffee. Reuse authored streetscape and botanical assets where they fit. Confirm no protected owners before committing any parcel.
2. **Connect Helix Terminal, Synaxis, Afterimage and Quay by walking.** Survey door thresholds, sidewalk height and width, corners, curb cuts, pedestrian routes, crossing approach and sightlines day/night/wet. Signs describe an actual destination and mounted height, not decoration. Survey both sides of the street but only change one segment per pass. Verify transit, quest access and chase camera; leave story doors and identifiers alone. Keep curbs, accessible routes and service access legible in the same visual language.
3. **Prototype one north/east Glassline collector junction off the story path.** Use the existing wedge study as a form/reference, not a snap-in asset or geometric substitute for roads. The 104 x 96 m study cannot fit one 58 m cell. It should look like an older route whose diagonal survived later development, with a wedge podium, connected sidewalks and physically usable turns. Build on the versioned road/parcel graph, first reproducing the current layout. Lanes, markings, signals, pathfinding, minimap, traffic, save recovery and streaming must read the same graph. Do not rotate only the road mesh.
4. **Extend by adjacent district seams.** Finish the Glassline-to-Brickwater transition before exporting the kit citywide. Brickwater gets warehouse bays, narrow service alleys and reused masonry; Vesper gets narrow storefronts and corner commerce; North Quay and West Docks get a purposeful public market vs freight boundary; Horizon gets terrain-led steps/courtyards. Keep the block-by-block hierarchy from the [architecture bible](CASCADIA_ARCHITECTURE_BIBLE.md). Open new districts only when one complete existing trip is convincing. City-to-city infrastructure remains behind existing Cascadia gates.

## Acceptance and evidence

- Show continuous shots from the real game at walking height and from the chase camera, with daytime, evening and wet comparisons. A Blender shot is an asset review only.
- For every edited parcel, cross-check venue/mission/property/transit ownership, then confirm actual collision, entries, corner sightlines, walking clearance and wheel path before enabling it. Include the storefront re-entry/door tests.
- Keep collision and physics independent of visual LOD/streaming. Measure wall-frame p50/p95/p99, >33.33 ms hitches, cold entry vs warm repeat and viewport GPU/CPU on the RTX 3060 at native 1080p; 16.67 ms remains the frame budget, not an assumed result. No blended photo texture gets accepted blindly if it cannot transfer to native Godot.
- `tools/glassline_corridor_drive.gd` is the repeatable real-car pass for the current straight corridor, with and without the existing storefront flag. Use a disposable profile, isolate the GPU, set `NIGHTGRID_GLASSLINE_DRIVE_JSON` to a **new** absolute destination, and run Windows Godot 4.7.2 with `--path . --rendering-method forward_plus --rendering-driver vulkan --resolution 1920x1080 --script res://tools/glassline_corridor_drive.gd` (append `-- --glassline-quay-pilot` for the candidate). It samples wall time between rendered frames, not GPU time. It starts with a loaded city ring and ambient vehicle traffic off, so it is not a whole-city, cold-boot or traffic performance sign-off.

See [the first matched corridor drives](playtest/glassline-corridor/README.md) for collision and frame pacing evidence.

## Pedestrian route: Helix to Quay Coffee

`tools/glassline_station_walk.gd` makes one uninterrupted trip using standard player movement: the live Helix street exit, the actual Synaxis entry, the Afterimage interaction point, then the physical door at Quay Coffee. The only position set is at the start; no jump, skip, or reset between destinations. It does not operate the lift, open venues, or advance the story.

- Helix to Synaxis: the direct line on Z = -47.7 stalled at about X = 88.32. Walk on Z = -49.45 after the first crossing and turn back into the entry.
- Synaxis to Afterimage: cross the road along X = 68.3; follow the west edge of the block and go around the building side of the signal mast near (66.9,-107). The direct turn at Z = -106 contacted the mast and stalled. At Afterimage the route checks both the nearest venue ID and the same 0.3 m anchor distance used by the game's interaction.
- Afterimage to Quay: cross X = 116 along the marked Z = -105.7 crossing, then step into the actual doorway interaction region. The test checks the real walk-in lot and verifies that the fitted door is present only in the art pilot.

Windows Godot 4.7.2 headless with a fixed 60 Hz clock: 16/16 waypoints, 1,595 physics ticks after the initial settle, 0.283 m from the Afterimage anchor, and final X/Z (134.90,-103.83). Passed with the legacy facade and with the art pilot (traffic off and one pass with the traffic system enabled). This proves route clearance in those runs, not pedestrian priority under arbitrary traffic or rendered performance.

Reproduce in an imported project and disposable profile: `godot --headless --fixed-fps 60 --path . --script res://tools/glassline_station_walk.gd -- --glassline-quay-pilot`. Append `--glassline-traffic-on` for the additional pass. Before adding signs or relocating furniture, review the same route at walking height in day, dusk and wet conditions.

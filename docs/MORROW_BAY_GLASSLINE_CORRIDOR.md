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

## First pedestrian result: Helix to Synaxis

`tools/glassline_station_walk.gd` starts at the live Helix street-side station marker, then walks through the game’s normal movement inputs. No position reset or jump once the walk starts. A straight line along Z = -47.7 past the marked crossing stalled around X = 88.32. Moving 1.75 m toward the street after the crossing, along Z = -49.45, then turning into Synaxis avoided the obstruction. All five waypoints passed and the actual Synaxis entrance interaction region was reached at (76.32,-46.75), in 449 physics ticks. This is a traffic-disabled, native-engine headless traversal, not a graphical quality or crossing-safety sign-off. It starts at street level and does not operate the lift.

To reproduce in an imported project and disposable profile: `godot --headless --path . --script res://tools/glassline_station_walk.gd -- --glassline-quay-pilot`. Extend the same survey from Synaxis to Afterimage, then Quay, before adding wayfinding or changing crossings. Retain the obstacle and proven route evidence when reviewing signage and furniture placement.
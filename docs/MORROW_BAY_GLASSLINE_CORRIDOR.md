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


## Native storefront and crossing comparison

`tools/capture_glassline_corridor.gd` renders the actual game at matched 58° pedestrian-height viewpoints. Set a new absolute `NIGHTGRID_GLASSLINE_VISUAL_DIR` and the source SHA in `NIGHTGRID_SOURCE_REVISION`; launch Godot with `--rendering-method forward_plus --rendering-driver vulkan --resolution 1920x1080 --script res://tools/capture_glassline_corridor.gd`. Append `-- --glassline-quay-pilot` for the new frontage. Each shot has its own SHA-256, exact camera, drawable size and timing in the output manifest. These are stationary, warmed samples with ambient vehicle traffic disabled and VSync off, not performance along the full walk.

Matched Windows 4.7.2 / RTX 3060 / Forward+ Vulkan at an actual drawable 1886 × 1061 (1920 × 1080 requested), 120 frames per view and condition. Noon and dusk used clear skies; the wet view used the same dusk hour, the actual rain preset and a settled 0.74 surface film. Both captures completed. This is a wet-surface review, not proof of visible precipitation.

| View | Legacy wall p95 (ms) | Pilot wall p95 (ms) | Pilot viewport CPU p95 (ms) | Pilot viewport GPU p95 (ms) |
| --- | ---: | ---: | ---: | ---: |
| crossing-day | 6.89 | 6.67 | 2.74 | 3.41 |
| quay-day | 25.18 | 24.41 | 15.65 | 7.12 |
| crossing-dusk | 9.67 | 11.85 | 6.09 | 3.63 |
| quay-dusk | 28.98 | 28.67 | 18.07 | 8.47 |
| crossing-wet | 7.92 | 7.46 | 4.29 | 3.72 |
| quay-wet | 28.63 | 27.58 | 17.80 | 7.78 |

The sidewalk crossing is within the 16.67 ms target here. Close to the shop, **both** versions miss it in all three conditions, with similar timings. This single matched comparison does not attribute the deficit to the new mesh. Profile local render submission and camera-visible batches before dropping lighting quality or changing collision. Visually, the brick and readable entry hold up at dusk and under wet reflections; the spherical planters and exposed upper wall still read as placeholders. Refine those in place only after identifying what actually costs time in the close view.

## Storefront render-submission diagnosis

`tools/profile_glassline_corridor.gd` repeats the same fixed dusk cameras with single diagnostic settings changed at a time and returns to baseline. It uses a new absolute `NIGHTGRID_GLASSLINE_PROFILE_DIR` and the same display options as the screenshot tool; append `-- --glassline-quay-pilot` for the pilot or append `--glassline-profile-distance` after that flag for the short distance-only comparison. It writes wall time, viewport CPU/GPU time, and visible and shadow draw counts. The harness changes only the disposable scene, not actual game defaults.

Two Windows Godot 4.7.2 Forward+ Vulkan runs on RTX 3060 (actual drawable 1920 × 1061), 120 frames per setting after a 55-frame settle; no movement or ambient traffic.

| Diagnostic | Wall p95 (ms) | Viewport CPU p95 (ms) | Visible draws | Shadow draws |
| --- | ---: | ---: | ---: | ---: |
| Crossing, full | 9.31 | 4.39 | 723 | 1,832 |
| Quay, full | 27.65 | 17.92 | 4,911 | 5,195 |
| Quay, sun shadows off | 22.13 | 12.75 | 4,913 | 0 |
| Quay, SSR off | 28.91 | 17.87 | 4,915 | 5,069 |
| Quay, AO off | 29.96 | 18.00 | 4,909 | 5,066 |
| Quay, regular fog off | 28.52 | 17.83 | 4,911 | 5,056 |
| Quay, glow off | 28.10 | 17.84 | 4,910 | 5,067 |
| Quay, full (distance run) | 28.16 | 17.69 | 4,909 | 5,193 |
| Quay, shadows reach 96 m | 62.71 | 15.68 | 4,913 | 2,786 |
| Quay, camera clips at 200 m | 22.91 | 14.28 | 3,296 | 5,069 |
| Quay, restored (distance run) | 28.96 | 17.97 | 4,913 | 5,067 |

The 96 m shadow test lowered draw submissions but produced an outlier run; it is not a stable win. Volumetric fog was already off, so its no-op sample is not evidence about the effect. Neither sacrificing all sun shadows nor clipping the skyline meets the 16.67 ms target. Prioritize identifying the mesh owners in the expensive frustum and selectively batching or simplifying distant detail at the same 720 m view distance. Do not lower lighting quality or change physics based on these diagnostic toggles.

### Mesh ownership and first selective batching pilot

Append `--glassline-profile-owners` to that harness to isolate scene-owned meshes, server-owned batches, flora, perimeter, venues and rail. These are temporary visibility changes, not gameplay settings; timing windows exclude changes and the full scene is restored.

At the unchanged Quay camera the full scene submitted 4,912 visible draws. Hiding only scene-owned streamed parcel geometry reduced this to 3,301 and brought wall p95 from 27.90 to 17.18 ms; the separate city RenderingServer batches stayed visible. Hiding rail reduced it to 4,073, while hiding flora reduced only 21 draws. Treat these overlapping measurements as attribution tests, not additive savings or accepted visual changes.

The independent `--mline-static-batches` pilot batches 205 opaque, non-colliding platform trim boxes into 50 material-grouped draws across five stations. Glass, lamps' settings, static bodies, board labels and lift logic are retained. The native object/material parity fixture `tests/mline_static_trim_smoke.gd` matched the original platform and solid-body inventory; the bundled transport and route smokes still pass.

For the matched native comparison, use `--glassline-quay-pilot --glassline-profile-baseline` with the batching flag off and on. Actual 1920 × 1061 RTX 3060 Forward+ captures retain the Helix geometry with 76.89 dB RGB PSNR between platform views. At Quay, visible draws fell from 4,911/4,914 to 4,785/4,790. Wall p95 was 27.76/28.92 ms without the flag versus 28.29/65.02 ms with it: **no measured frame-time improvement** in this pair. Keep the flag opt-in. The larger opportunity is the scene-owned parcel meshes, especially walk-in shells and their furnishings; split those populations before changing visibility or collision.

### Parcel detail: Synaxis dominates the Quay view

The same owner harness accepts `--glassline-profile-parcels` to split the building shells, interior furnishing batches and other parcel-owned scene geometry. Append `--glassline-profile-authored-owners` to split the latter into Synaxis HQ/forecourt, the Afterimage parcel, and the remaining parcel branches. These are isolated visibility diagnostics, not visual settings.

At the same dusk view, hiding generic walk-in shells removed 116 visible draws (4,912 to 4,796); hiding their furnishing batches removed three. In the authored-owner pass, hiding Synaxis HQ and its forecourt together removed 1,255 visible and 1,735 shadow draws (4,912 to 3,657 and 5,198 to 3,463). The Afterimage parcel and all other tested branches removed far fewer. Viewport CPU p95 changed from 17.88 to 13.15 ms in the Synaxis diagnostic, but wall p95 spiked, so report attribution rather than a stable FPS gain. The existing opaque parcel occlusion switch drew 4,699–4,767 at Quay yet did not consistently reduce wall p95; keep it disabled by default.

Next: separate remote Synaxis exterior details from its story-critical parts, and preserve the close entrance, windows, story collision and floor streaming. Prefer material-compatible facade batching or remote-only simplification to hide/disable toggles.

## Synaxis component visibility diagnostic

On Anubis (RTX 3060 / Vulkan Forward+, 1920 x 1061 drawable, 120 samples per case at the fixed Quay camera), split visual geometry into the named forecourt, meshes wholly inside conservative HQ-local bounds, and the remaining HQ geometry. The latter group includes the tower shell and exposed details, but is not an exterior-only classification. All changes are temporary visibility masks in the QA profiler.

| Case | Visible draws | Shadow draws | Wall p95 (ms) |
| --- | ---: | ---: | ---: |
| Baseline | 4,900 | 5,186 | 29.86 |
| Forecourt hidden | 4,898 | 5,128 | 52.98 |
| Enclosed candidates hidden | 4,735 | 4,977 | 27.96 |
| Remaining HQ hidden | 3,823 | 3,407 | 23.34 |
| Restored | 4,899 | 5,051 | 27.68 |

This identifies the remaining HQ geometry as the first batching target: 1,077 fewer visible calls than initial baseline and 1,644 fewer shadow calls than restored baseline. Small deltas and wall outliers are not stable evidence of speed gains. Do not hide the HQ in the shipped scene. Separate the opaque exterior by material, UV/lightmap and shadow ownership before trying a distance-specific batch; preserve skyline silhouette, transparent glass and street/lobby views.

## The parking lot, not the curtain wall

The optional --glassline-profile-hq-envelope diagnostic (use the parcels, authored-owners and hq-components flags too) split the remaining HQ bucket at the same RTX 3060 Quay viewpoint. Masking the identified curtain-wall group removed four visible and nine shadow submissions. Masking the Founder Parking bucket removed 756 visible and 1,460 shadow submissions. These are attribution masks, not shipping changes.

The separate --glassline-profile-hq-parked native A/B captures the lot and repeats the full-quality fixed Quay sample. The candidate --glassline-parked-kestrel-batches groups 385 rigid opaque primitive visuals on five parked display cars into 100 batches. Glass, emissive parts, imported bodywork, collision, and drivable variants stay on the original paths. It remains off by default.

| Fixed dusk sample | Visible draws | Shadow draws | Wall p95 (ms) |
| --- | ---: | ---: | ---: |
| Baseline 1 | 4,910 | 5,196 | 27.62 |
| Baseline 2 | 4,914 | 5,196 | 28.70 |
| Parked batches 1 | 4,627 | 4,628 | 26.63 |
| Parked batches 2 | 4,629 | 4,621 | 27.43 |

Primitive counts were unchanged in matched samples. At the close lot camera a sampled pixel comparison returned 86.26 dB. These are settled 120-frame samples, not walking/driving performance or a 60 FPS claim.
### Live walking frame pacing

Use --glassline-walk-profile with --glassline-quay-pilot and --glassline-traffic-on in tools/glassline_station_walk.gd. The harness times native rendered frames while the real controller moves, not fixed-timestep frames or a camera spline. It excludes idle setup, uses independent physics, and reports the wall-clock frame interval rather than inferring FPS from renderer timings. Do not pass --fixed-fps on a measured run.

RTX 3060, Vulkan Forward+, 1920 x 1061 drawable, dusk, traffic enabled. In ABBA order, all four runs reached Synaxis, Afterimage and the fitted Quay door in the same 16 legs and 1,595 physics ticks. The only changed option between groups was --glassline-parked-kestrel-batches.

| Run | Route p95 ms | Synaxis p95 ms | Afterimage p95 ms | Quay p95 ms | Route frames over 16.67 ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| baseline-a | 26.12 | 29.34 | 26.59 | 13.53 | 40.7% |
| batched-a | 24.18 | 27.46 | 24.18 | 13.62 | 41.1% |
| batched-b | 25.44 | 51.86 | 25.07 | 13.40 | 40.3% |
| baseline-b | 27.62 | 57.07 | 26.43 | 13.34 | 38.9% |

Both batched runs had lower route-wide p95, but this did not materially reduce the fraction of frames exceeding 16.67 ms. Afterimage improved on both runs (median shadow submissions 9,136–9,157 to 8,240–8,243). Both settings also hit multi-second Synaxis outliers on one run; the source was not isolated. Keep batching opt-in and diagnose streamed construction or other hitch sources before treating the corridor as 60 FPS ready.

### Hitch attribution

Add --glassline-walk-hitches to the native walking profile to retain up to 12 slowest walking intervals of at least 50 ms. Each entry reports the route section and waypoint, player and camera coordinates, measured viewport CPU and GPU times, visible and shadow draws, physics ticks elapsed, and city streaming counter deltas between post-draw samples. Streaming build time covers only the timed city builder stages; a zero delta does not exclude renderer, driver, other game code, or OS stalls. Viewport timings can be delayed and are not a breakdown of the wall-clock interval. The option does not change graphics, motion, traffic, or streaming behavior, and records nothing without the native walking profile.

On Anubis (RTX 3060, 1920 x 1061, dusk, traffic on), both baseline and parked-batched walks passed 16 legs in 1,595 physics ticks. The largest stalls were 6,865.6 and 6,745.2 ms, respectively, immediately after leaving Helix with the player near (124.9, -48.0). Both had zero timed city build work, stage steps, and loads during the long interval. About 0.2 s later, the reported viewport CPU measurements were 6,848.8 and 6,724.4 ms, in intervals with under 3.3 ms of timed city construction. That corroborates a CPU-side render-path stall, not a demonstrated shader compile or a GPU saturation problem. Next isolate first-view renderer initialization or pipeline work, rather than adjusting the parking batches or city-streaming budget to address this hitch.

### Pipeline-counter and first-view A/B

Use the native walking profiler with traffic and --glassline-walk-hitches. Add --glassline-walk-first-view to turn the stationary player camera toward the first walking waypoint for three frames before input starts. Controls also wait three drawn frames but do not turn first. This is a QA experiment only; it changes neither normal startup behavior nor gameplay.

Matched control/warm/warm/control on Anubis (RTX 3060, Vulkan Forward+, observed viewport 1920x1061): all four completed 16 legs and 1,596 physics ticks. Setup measured 105/46/105/74 ms, with zero player displacement or new pipeline compilations. Route p95 was 28.60/28.46/27.55/26.24 ms. The first-moving Synaxis hitch was 6.558/6.585/6.580/6.584 seconds. Each of those frames coincided with six surface-cache compilation increments, 29/37/42/31 background specialization increments, no draw-compilation increments, and no timed city-build work. The early camera turn did not fix the hitch; the counters show correlation, not time spent compiling.

Separate Afterimage hitches peaked at 7.969 and 8.319 seconds in the first two runs with no new pipeline compilations or timed city-build work in the sampled window. Do not infer one shared cause. Godot's viewport timers are deferred and can miss the wall-time spike. Next, profile the camera/visibility transition with CPU call stacks and isolate its render participants; keep first-view yaw QA-only.

Godot counter reference: https://docs.godotengine.org/en/stable/classes/class_renderingserver.html#enum-renderingserver-renderinginfo

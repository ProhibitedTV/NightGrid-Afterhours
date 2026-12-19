# Central Exchange · Phase 1 shadow and streaming review

**Draft. No 60 FPS acceptance.** Unmodified #857 (`68919e1b`) and candidate runtime `f7dd9793` on Anubis, RTX 3060 12 GB, driver 621.47, Godot 4.8 stable Forward+ Vulkan. Native 1920 × 1080, scale 1.0, uncapped rendering, fixed 60 Hz physics, seed 834726. Matched SSAO, SSR, glow, fog, exposure, 170 m shadow distance, weather and cameras. No change to lighting tiers, population, collision, simulation or save format.

## Rain drive

Two occupied laps per process at 18.5, rain film 0.74. Every lap crossed 127 m at 100 vehicle condition with no focus loss. The first launch uses the installed import cache. No OS cache purge. Frame times in ms. Draws are medians. CPU and GPU columns report Godot viewport render p95. They overlap and do not sum to wall time.

| Build and lap | p50 | p95 | p99 | Worst | Draws | Shadow | CPU | GPU | Frames >33.33 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| #857 first | 23.38 | 31.06 | 39.59 | 48.78 | 9266 | 7013 | 14.73 | 8.74 | 11/361 |
| #857 repeat | 26.98 | 37.57 | 44.40 | 51.50 | 9549 | 7265 | 17.11 | 9.81 | 37/316 |
| First candidate launch | 20.71 | 28.37 | 35.26 | 40.45 | 8146 | 5966 | 14.14 | 8.10 | 7/401 |
| Repeat | 24.04 | 31.70 | 38.08 | 52.17 | 8525 | 6270 | 14.13 | 8.93 | 8/353 |
| Second candidate launch | 21.45 | 29.95 | 34.20 | 36.53 | 8157 | 5994 | 13.86 | 8.28 | 6/389 |
| Repeat | 23.79 | 30.24 | 35.85 | 38.63 | 8492 | 6278 | 13.76 | 8.75 | 5/362 |

[Full distributions, worst frames, positions and memory](drives.json) · [Street comparisons](street.jpg)

- Every measured drive frame still exceeded 16.67 ms. The 52.17 ms outlier occurred near z=80.99, away from the slowest build. The same reference branch measured 35.10 ms repeat p95 in the prior session. Treat launch variance seriously. The drive camera and runtime actors evolve with wall time.
- With only imported shadow LODs and HQ changes (`002de67a`), repeat p95 was 32.56 ms, median draws 8997 and median primitives 4.25M. The first complete candidate repeat measured 4.27M primitives vs 4.82M at baseline. Submitted visible objects were 2632 → 2627 and shadow objects 11113 → 9992. Actual descriptor switches were not instrumented.
- End census on the repeat drive kept all 904 furnishings. Interior batches increased from 277 to 280. Geometry nodes grew from 7121 to 7156, total scene nodes from 14877 to 14928. Distinct mesh materials went from 1680 to 1643. Peak engine video memory was 1469.2 → 1480.6 MiB and engine static memory 452.0 → 454.8 MiB. These are engine counters, not whole-process RAM or total GPU allocations. Candidate startup took 23.38 and 23.36 s.
- After the last timed sample, paused owner isolation measured the six HQ exhibits at 403 → 9 shadow draws. Parking fixtures and guard contributed 226 → 36, the rest of HQ 390 → 280, venue patrons 376 → 132, other venue fixtures and performers 176 → 17. Isolation deltas are viewpoint-specific and do not add up to a frame time. All measured gameplay and captures keep these groups enabled.

## Streaming

The instrumented [chunk traces](streaming.json) attributed the worst work to Helix Espresso (0, −3) and Obscura (1, −3). Stage 0 used to build both stores' collision and presentation in the same frame. Collision, entrances, counters and furniture remain in stage 0. The existing parcel steps fit nonblocking displays, then the street step installs the clerk before publishing the chunk. Cancellation still frees the staged owner. No extra queue or worker.

Moving work alone left a 13.91 ms first-use spike in the café display step. The original machine's corrected orientation required a SurfaceTool rebuild on first arrival. Baking exactly that result reduced the instrumented peak to 5.84 ms. In uninstrumented gameplay the maximum build was 12.40 → 8.52 / 7.55 ms on first laps and 6.82 → 3.81 / 3.83 ms on repeats. All laps retained 29 steps. Total build time was 32.98 → 32.01 / 33.76 ms and 24.07 → 25.01 / 23.24 ms. Peak cost improved. Total work remains variable.

## Visual checks

[HQ entrance, security and parking](hq.jpg) · [Ink & Tonic and Exchange](venue.jpg) · [Passages](routes.jpg) · [Six timed views](focus.json) · [Original district cameras](districts.json)

Images show reference on the left and candidate on the right. Each fixed view has 28 settling frames and 120 timed samples, followed by readback. Inspect the guard, parked wheels, doorway sightlines, service signage and two moving patrons. The plain tower surfaces, repeated lit panes and sparse counter dressing remain art issues.

| View | Draws | Wall p95 (ms) |
| --- | ---: | ---: |
| Security through the glazed gate | 3764 → 3191 | 14.73 → 17.36 |
| Executive garage | 3906 → 3537 | 15.66 → 15.02 |
| Public arrival | 5346 → 4353 | 18.30 → 14.75 |
| Ink & Tonic patrons | 5008 → 4554 | 14.50 → 14.51 |
| Street outside the bar | 3668 → 3487 | 13.29 → 12.78 |
| Exchange rain | 9858 → 8623 | 31.21 → 29.75 |
| Vesper repeat night | 5583 → 5028 | 16.50 → 14.56 |
| North Quay repeat night | 5218 → 4899 | 17.78 → 23.12 |

The initial security and North Quay regressions prompted [another comparison](confirm.json) on archived #857 code and the same candidate. Security p95 went from 14.64 to 13.60 ms, then 15.52 to 13.37 ms. North Quay went from 19.47 to 16.71 ms, then 19.74 to 16.05 ms. Vesper went from 14.64 to 13.02 ms, then 15.88 to 13.26 ms. The initial regressions did not recur. Retain both sets because neither a single good nor bad sample establishes sustained performance.

SHA-256 matched for 259 of the 261 reference and candidate drive JPEG pairs. Only frames 216 and 218 differed, with FFmpeg SSIM rounding to 1.000000 for both. The paired stills and [1:1 crops](crops.jpg) retain the gate sightline, angled rear glass, counter lighting and patron silhouettes. These checks cover specific views. They cannot rule out every shadow transition. The next priority is to profile the time outside GPU execution in the occupied drive, especially the z=80.99 outlier and the remaining 6,270 median shadow draws on that lap.

## Native resources and ownership

- [Godot depth builder](../../../tools/art/bake_exchange_depth.gd) transfers imported LOD index streams via RenderingServer. It groups thresholds conservatively and retains the complete original nearest triangles. It writes `assets/models/nightgrid/shop_row/exchange_depth.res`, 4,650,816 bytes, SHA-256 `ba82f4e64c453b5748bbb0b28566dfd9608f0f20685d0dc8c9e7332553f82a38`. Sources are the existing [shop kit](../../../assets/models/nightgrid/shop_row/source.json), returns, passages, [R9](../../../assets/models/nightgrid/road_cars/source.json), Kestrel display rig and [public resident cast](../../../assets/models/nightgrid/residents/SOURCE.md). Original project rights and source terms apply. No private bank or external generation.
- Only the six immobile parking displays share a single caster per vehicle. Every drivable car retains its original articulation and damage path. Static opaque fixture shadows use a per-frontage MultiMesh. Each patron's shadow shares the actual animated skeleton and Skin. Opaque surfaces group by culling mode, cutouts retain their own UVs and materials. An earlier trial used tangent-dependent materials on opaque depth data. Final resources use plain cull-matched depth materials. No tangent warnings appeared in the final comparisons.
- [Helix builder](../../../tools/art/bake_helix.gd) uses the approved [Anubis hospitality source](../../../assets/art/anubis/hospitality/provenance.json) and existing orientation. `espresso_fit.res` is 62,926 bytes, SHA-256 `db082af50c7fecb357998c40fca65f64bf983f087066e18e5fc9d3a89241a19a`. Material and texture ownership stays with the original espresso GLB. Rebuild both resources in an imported Godot 4.8 checkout using `--headless --path . --script res://tools/art/<builder>.gd` when changing source meshes, positions or material layouts.
- [Geometry regression](../../../tests/exchange_depth_smoke.gd) checks 24 row meshes, all six parking displays, six public actor models, 122 LOD buffers including repeated parking instances, and the original espresso SurfaceTool output. The test compares the visible espresso streams, since the source shadow buffer can have different indexing. The staged streaming test checks that the same two sets of colliders survive to publication. The venue smoke checks live skeleton and skin identity.

## Reproduction

Use `tools/qa/urban_review.ps1 -Run NAME -Area campaign -Mode timing -Driver tools/qa/DRIVER.gd` against each imported revision with fresh profiles. Use the same QA scripts on both sides. Drivers are `urban_review` for uncapped drives, `exchange_focus` for the owner audit, `phase_one` for district repeats, `exchange_stream` for separate stage tracing and `exchange_confirm` for confirmation. Compare with `py -3.11 tools/qa/exchange_metrics.py MODE REFERENCE CANDIDATE` on the run roots. Modes are `drive`, `views` and `spans`. The spans report includes the intermediate split before the fit bake. Mesh-only test captures and film readbacks never count toward timings.

Both separate `urban_review` film runs traversed 127.372 m over 261 frames. The silent, fixed 30 fps side-by-side recording is local at `qa-output/urban/phase-hq-film/campaign/film/central-pair.mp4` (3840 × 1080, SHA-256 `51e17621c5fd755de40f9d37e15150b738456c6c5a96eeb5fa6d6327fece89bc`). Still comparisons are tracked here. Windows Desktop release export, public PCK audit and a 260-frame isolated Vulkan launch passed. Gameplay checks cover city layout, occupied collision, physical coherence, service access, walk-in lots, venue quests, Synaxis cinematic and legacy save startup. Full playthrough, statewide performance and visual acceptance remain open.

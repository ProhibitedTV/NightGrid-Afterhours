# Phase 1 · Central Exchange, North Quay and Vesper Market

**Draft. The 16.67 ms target remains open.** The campaign runs on Godot 4.8 stable, Forward+ Vulkan on Anubis's RTX 3060 (driver 621.47), native 1920 × 1080 at scale 1.0. VSync is off for benchmarks. Physics remains at 60 Hz. Seed 834726, SSAO, SSR, fog, glow, exposure 1.0 and the 170 m directional shadow range are unchanged. No new assets, imported textures, collision shapes, audio, light sources or save fields.

## Occupied gameplay

Times in milliseconds. Each cell runs from baseline to candidate. Draw counts are medians. CPU and GPU are viewport render p95, overlap each other and exclude other engine work. Wall intervals include that work. Do not add the columns together.

| Campaign route | p50 | p95 | p99 | Max | Draws | Render CPU | GPU |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Central Exchange, first wet drive | 28.87 → 23.81 | 34.57 → 31.76 | 49.27 → 39.18 | 50.83 → 42.33 | 11502 → 9287 | 16.83 → 15.46 | 10.64 → 9.13 |
| Central Exchange, repeat | 31.67 → 27.08 | 39.81 → 35.10 | 45.02 → 38.60 | 58.70 → 44.34 | 12113 → 9569 | 17.27 → 15.90 | 11.54 → 9.55 |
| North Quay, day walk | 18.66 → 14.11 | 24.65 → 17.76 | 26.56 → 21.94 | 28.20 → 23.52 | 5001 → 3369 | 11.60 → 8.35 | 6.44 → 4.56 |
| Vesper Market, day walk | 12.71 → 7.74 | 16.46 → 11.32 | 17.64 → 13.66 | 18.31 → 21.31 | 3212 → 1706 | 7.87 → 4.36 | 4.50 → 3.64 |

[Drive traces and worst frames](drive.json) · [All four walks](walks.json) · [Camera comparison](views.json) · [Intermediate shadow trial](stages.json)

- Both live, occupied laps crossed 127 m under rain at 18.5 with a water film of 0.74. Car condition stayed at 100. No focus loss. On the repeat lap, frames over 33.33 ms fell from 73/271 to 22/321. Every sampled Exchange frame still exceeded 16.67 ms. North Quay missed 29/280 and Vesper 3/501 on the final walks. Vesper's worst frame grew despite better percentiles.
- Repeat medians went from 3212 to 2071 visible draws and 8855 to 7311 shadow draws. Visible objects fell from 4462 to 2637 and shadow objects from 12928 to 11215. Medians are computed independently. The end census kept 904 furnishings and 277 interior batches. Distinct material resources fell from 1716 to 1680. This census cannot measure driver state changes.
- Cost shifted. Median scene nodes rose from 14482 to 14877. Full-resolution depth geometry raised median submitted primitives from 4.51M to 4.87M. Peak repeat engine static memory moved from 452.8 to 455.6 MiB and engine video memory from 1470.5 to 1469.2 MiB. These counters exclude OS working set and other GPU clients. Ready time was 24.69 → 24.04 s.
- All laps executed 29 streaming steps. Maximum first-pass build grew from 14.25 to 17.06 ms near z=11.61. Total build grew from 35.04 to 40.95 ms. Repeat maximum moved from 6.47 to 6.65 ms and total from 21.28 to 24.55 ms. This is a remaining regression. Warm reuse helps little on a first encounter. The earlier uncached trial measured 32.88 ms repeat p95 with a 10.04 ms peak build. The final run measured slower wall p95 despite less time in the worst build. A single paired run cannot isolate run-to-run variance.
- Next profile the first-use depth construction at the streamed block boundary and the HQ shadow submissions. Measure offline indexed depth LODs against this exact-geometry trial before accepting a production trade. Keep the same visible LODs, controls and settings.

## What changed

A separate paused experiment hid one owner at a time after recording its unmasked view. Exchange lost 1488 draws when hiding HQ (1019 shadows), 836 for SocialVenues, 660 for stacked floors and 433 for transit. North Quay lost 1011 for venues and 803 for transit. Vesper lost 1226 and 529 respectively. These deltas include interaction with visibility and batching. They are neither additive nor timings. No timed comparison hides these groups.

1. Share exact train and station mesh dimensions and static glow materials within their owners. Leave train doors, independent marker materials, physics and all station transforms intact.
2. Enable campaign occlusion behind drawn opaque rear, upper and side solids, inset 10 cm per face. Exclude entrances, glass, furnished space, moving leaves and the Assembly default. The campaign switch `--no-parcel-occlusion` disables this default for diagnosis.
3. Merge opaque indexed triangles into one shadow surface per eligible rigid shop piece or selected fleet part. Batch the floor shadows using the same floor transforms as the visible stack. Retain all visible materials. Skip alpha-blended glass and fall back on unknown shaders, cutouts, double-sided or deforming surfaces. Keep crash clips and lenses on their original path. No skeleton, crowd or interior removal. Cache immutable kit eligibility across reloads. Casters follow their parents and leave with the same streamed block.

## Pedestrian inspection

Each pair reads left to right, baseline then candidate. [Repeated poses](matched.jpg) and [1:1 crops](crops.jpg) run from Vesper through North Quay to Exchange. [Traversal pairs](walk.jpg) include day, dusk, night, exit and rain. [Central Exchange drive](street.jpg) follows the playable chase camera.

| Fixed view, second 120-frame sample | Wall p95 | Draws | Shadow draws |
| --- | ---: | ---: | ---: |
| Vesper supper stall, 22.1 | 29.41 → 17.19 | 9582 → 5583 | 5898 → 5146 |
| North Quay shelter, 22.1 | 27.95 → 16.75 | 7431 → 5218 | 3670 → 2917 |
| Exchange, rain at 18.5 | 32.68 → 31.91 | 11446 → 9853 | 7934 → 6603 |

The stall display, awning edges, tile highlights, brick relief, bench, cable supports and the street sightline remain readable in the sampled pairs. The large uniform panes along Exchange and the bare passage ends still need art work. The two night views both miss budget. An earlier camera run overlapped the next process starting and was excluded. All final timed runs ran serially.

## Reproduce

Use `tools/qa/urban_review.ps1` with a fresh run name, `-Area campaign -Mode timing`, imported assets and the same QA driver on each side. The driver launches the real main scene with isolated app data. Use `urban_review.gd` for occupied laps, `phase_one.gd` for fixed poses and `passage_walk.gd` for moving walks. Set `NG_DISCOVERY=1` only for a separate paused owner audit. Leave it unset for timing.

- Baseline `d3479fe7` (#856), campaign candidate `b52a482e`. The retained walk baseline `d391f662` has identical runtime scripts, scenes and shaders to #856. Later changes to the inspection driver's constant declaration satisfy project lint. Both sides of the recorded pose test used the same driver hash. Use the current driver on both sides for a new comparison.
- `views.json` contains control, original rear/upper occlusion pilot, extended side occlusion with rail sharing, and final candidate. Original pilot runs are identified by stage, since they were measured before commit. The intermediate drive following rail and culling alone measured 10621 repeat draws and 35.15 ms p95. The uncached rigid depth trial is `c07dd9be`.
- Run `py -3.11 tools/qa/phase_one_metrics.py BEFORE AFTER` on drive run roots. For `surface_metrics.py` and `passage_metrics.py` supply the corresponding `campaign/timing` directories. Keep all spikes. The recorded walks use normal movement input with a staged lens ahead of the player. Motion review uses separate fixed 30 fps captures with `-Mode film`, `surface_walk.gd` and `urban_review.gd`. No performance claims come from movie playback.
- Local candidate walk reel `qa-output/urban/phase-film/campaign/film/phase-one.mp4` contains 1058 silent 1080p frames. Nine traversal records match #856 exactly. Mean decoded SSIM was 0.98255, with a minimum of 0.96585 at zero-based frame 279. The Quay bench and masonry remained visible there. Compression and moving effects affect similarity. Run visual review alongside the similarity check.
- Local `qa-output/urban/phase-streetafter/campaign/film/central-pair.mp4` places the two 1920 × 1080 captures side by side. Both runs covered 127.372 m in 261 frames with condition 100. The baseline ran from the original archived scripts, scenes, shaders and project settings with the same assets and import cache. All footage and stills came from the native game. The review images in this directory are outside the game package.
- Windows Desktop release export passed the public pack audit and a 260-frame Forward+ Vulkan launch in an isolated profile. That is a startup check. Route timings above came from direct project runs.
- Regression coverage includes indexed triangle order, alpha and material fallback, transport reuse, walk-in clearance and occluder bounds, all 64 shop cells, passage rain, Exchange returns, trim, live shop collision, campaign fleet, R9, crash damage, staged block cancellation, interior unload, physical coherence and legacy save startup. Full campaign progression and sustained 60 FPS remain open.

| Local motion evidence | SHA-256 |
| --- | --- |
| Walks | `db32446620ec0ac800efea9ae73e948dd604d1790070064d24a1b51c5fa207a2` |
| Drive pair | `e2b195a5e56c92295e85cc82481f7d3546920334fbf9a3985fea1e8633bcf0d6` |

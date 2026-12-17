# Tideway frame pacing • Windows review, 17 December 2026

**The inland return is cheaper. The 60 FPS gate remains open.** Six material surfaces in a single warehouse also imposed a repeatable cost when its block streamed. The two changes have different effects. Neither establishes a fix for the intermittent long stalls.

Base `ccb59a45e7959392b3842e77a5787c6f16e56b7e` (runtime `8c21572e`). Tested candidate runtime `f3a6ec5ad059996765e5de0dbf21b4a87442bc08`. No changes to the launch scene, save selection, city scale, route, traffic population, controls, quality settings, shadows or physics rate. The original [Tideway design and route](MORROW_BAY_TIDEWAY.md) remain opt-in.

## Reproduce

Use an imported Godot 4.8 checkout and PowerShell 7. Supply `-Godot <console.exe>` if needed. Use a quiet GPU. The native guard checks for other work before launching each process. Outputs and user data are private to each series. Native timing never uses the editor, screenshots, artificial FPS caps or fixed rendering steps.

```powershell
./tools/qa/run_tideway.ps1 -Mode Proof
./tools/qa/run_tideway.ps1 -Mode Compare
# Pass the printed Compare directory to Node 18 or later.
node tools/qa/tideway_stats.mjs 'C:\path\to\Compare-directory'
./tools/qa/watch_tideway.ps1
./tools/qa/run_tideway.ps1 -Mode Photos -Reference
./tools/qa/run_tideway.ps1 -Mode Photos
```

Use `-Mode Trace -Reference` or `-Mode Trace` for one first/warm series. Compare uses B/A/A/B in a shared profile. A is the original Tideway treatment selected with `--tideway-reference`, B is the pilot with both optimizations. Both use the same instrumentation. Watch starts A/A and B/B in separate fresh profiles, samples process CPU externally and retains both pairs. A first run uses a new profile. A warm run starts another Godot process with the same profile, without clearing driver or filesystem caches. First does not guarantee a cold machine. The reference flag by itself does not turn on the pilot.

The additional Watch pass was deferred by the launch guard while Reach-HUD.exe was running natively. No continuous process time series is claimed here. Run the Watch command above on a quiet machine. The completed observations use the before/after CPU snapshots. The initial reference and mesh-only rows are exploratory runs before the final warehouse change. The Compare rows use the exact final runtime for both arms. The temporary mesh-only flag was replaced by the combined pilot and reference controls.

## Method

* Godot 4.8.stable.official.6b1d9928d, Windows Forward+/Vulkan 1.4.357, GeForce RTX 3060, 1920 × 1080 fullscreen, VSync disabled, Dummy audio, seed 834726, fixed 60 Hz physics. The proof follows the project entry through the studio into Main, with title acknowledged. It stages the player near (0.15, −218) and the existing first parked car at (2, −218), sets 16:15, uses normal vehicle entry, drives with actual input actions and directs the chase yaw. Simulation, streaming, HUD and traffic run normally. This is automated driving.
* Monotonic timestamps in `scope.json` mark SceneTree initialization, placement start immediately before moving the player, completion of synchronous city focus, pre-roll, the entry action after 30 physics ticks, and reaching the original exit threshold. Staging-to-input includes focus and settling. Route time includes entry and excludes export, image readbacks, frustum inspection and teardown. First-post time includes staging. The first pre/post interval spans the first measured draw. No artificial warm-up was added to the route.
* `pacing.csv` records time between completed draw callbacks, paired pre/post intervals, current X/Z and yaw, physics tick, live gameplay script spans, streamed stage work, viewport CPU/GPU milliseconds, visible/shadow/canvas calls, focus and pipeline counters. The analyzer includes only complete intervals bounded by entry and finish. Viewport timestamps can lag the draw. CPU, GPU, pre/post and wall observations overlap. None is a measure of actual presentation or input-to-photon latency. World time covers the live actor portion of World._process. Physics time covers World._physics_process, not the entire physics engine or child nodes.
* `drive.csv` is the existing F8 recorder's engine delta in milliseconds. Engine deltas can be smoothed or capped during a stall. Use wall intervals for hitches. Percentiles are nearest rank, thresholds strictly greater, counts give actual sampled frames. Scope events include stage number, block, timestamps and camera/world spans where available. The analyzer counts long intervals with same-frame build work, 1–8 draws later and beyond that window. This is a temporal check, not causal attribution. Delayed uploads, culling, driver scheduling and submission remain possible.
* `inventory.json` is a conservative scene-node census at the last chase frame after timing. It omits server-only batches and does not measure occlusion. `contention.csv` captures up to ten other surviving processes by CPU delta over the launch. Short-lived jobs can evade those snapshots. The independent Watch sampler records process names and CPU milliseconds at roughly one-second intervals including new Godot processes. No command lines, credentials or player saves are part of the evidence bundle.

## Changes and confidence

**Sustained rendering cost • high confidence in fewer draws, moderate in total frame savings.** The reference return frustum included 1,317 Kestrel BoxMesh nodes and 210 CylinderMesh nodes. Identical parts had distinct resources. The pilot now shares the immutable geometry by exact dimensions or radius/height/segments, and matching fixed seat and rubber materials. Each of three dictionaries stops growing at 128 entries. Full caches fall back to normal construction. Each node retains its own transform, ownership and material overrides. Paint, lights, transparency, moving wheel pivots, deformable parts and ride state remain independent. No fleet objects were removed.

The initial isolated mesh treatment reduced warm wall p95 from 31.79 to 27.44 ms. On the straight between Z −310 and −245 returning to the city, visible draw p95 went from 6,117 to 5,042, shadow calls from 4,375 to 3,635 and render CPU from 18.74 to 16.52 ms. Outbound wall p95 stayed near 17.4 ms. The comparison below independently repeats the draw change with both fixes. More rendered frames can also increase the raw count above a threshold.

**One streaming stage • high confidence.** Block (−4, −2), phase 2, prepares Crane & Gear. Its statistics code requested complete mesh arrays only to count vertices. ArrayMesh now supplies the resident vertex lengths in pilot mode. Other mesh types keep the original path. The same six material groups, lighting, collisions and vertex counts remain. In the two A runs the measurement itself cost 27.040 and 26.607 ms within 27.177 and 26.727 ms stages. The two B runs spent 0.045 and 0.031 ms inside 0.182 and 0.138 ms stages. This removes one stall source without shifting that work to the title screen. It cannot by itself explain the sustained p95.

## Measurements

All times below are ms. The original untouched review replay recorded 1,486 F8 rows over 28.880 s of engine deltas. Its p50/p95/p99/max were 16.667/30.000/32.256/49.998, with 334/12/0 above 16.67/33.3/50. That harness lacked a placement timer and independently measured wall time. Use the instrumented reference for those values.

### Completed-draw intervals

| Series | Frames | p50 | p95 | p99 | Max | >16.67 | >33.3 | >50 | Staging to input | Route |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| A first | 1416 | 17.017 | 33.574 | 66.742 | 1282.525 | 838 | 74 | 32 | 741.106 | 31515.091 |
| A warm | 1483 | 17.018 | 31.788 | 33.447 | 43.138 | 886 | 15 | 0 | 562.151 | 28892.013 |
| Mesh only first | 1546 | 17.091 | 27.820 | 31.058 | 47.407 | 957 | 6 | 0 | 688.830 | 28907.903 |
| Mesh only warm | 1548 | 17.017 | 27.442 | 30.049 | 41.438 | 941 | 1 | 0 | 533.458 | 28886.373 |
| 1 B | 1537 | 16.837 | 27.618 | 31.009 | 47.448 | 933 | 9 | 0 | 796.527 | 28882.850 |
| 2 A | 1480 | 16.832 | 31.566 | 33.449 | 40.480 | 885 | 16 | 0 | 544.879 | 28888.980 |
| 3 A | 1480 | 16.859 | 31.439 | 33.844 | 45.346 | 886 | 17 | 0 | 543.321 | 28899.732 |
| 4 B | 1417 | 16.960 | 29.046 | 69.015 | 1139.730 | 913 | 49 | 22 | 545.954 | 31218.399 |

### F8 for the same B/A/A/B series

| Case | Frames | p50 | p95 | p99 | Max | >16.67 | >33.3 | >50 | Visible p95 | Shadow p95 | Render CPU p95 | GPU p95 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| 1 B | 1538 | 16.667 | 26.667 | 32.069 | 53.505 | 371 | 13 | 1 | 4932 | 3314 | 15.643 | 8.245 |
| 2 A | 1481 | 16.667 | 30.535 | 31.965 | 33.549 | 344 | 6 | 0 | 6013 | 3933 | 16.953 | 9.630 |
| 3 A | 1481 | 16.667 | 30.556 | 31.944 | 45.335 | 348 | 9 | 0 | 6012 | 3934 | 17.044 | 9.719 |
| 4 B | 1418 | 16.667 | 27.778 | 83.333 | 150.000 | 551 | 45 | 21 | 4957 | 3321 | 14.593 | 8.478 |

First draw cost is real. Time from SceneTree initialization to input was 23.154, 14.133, 13.287 and 13.010 seconds respectively. Time from staging to first completed draw was 412, 158, 165 and 156 ms. Compare fresh profiles separately. Do not attribute the difference between the first and later launches to the optimization. All four runs remained focused. Each recorded 24 pipeline specializations and zero increase in draw, mesh and surface pipeline counters during the drive. These counts do not rule out delayed GPU work.

### Long stalls remain open

1. The initial instrumented reference reached 1,282.525 ms wall time at (−60, −294.29), frame 23386. F8 max was 144.721 ms. The pre/post span for that draw was 39.585 ms. An earlier 311.754 ms interval included 297.690 ms inside pre/post. This happened in a cluster, not on an isolated building spawn.
2. The fourth Compare launch reached 1,139.730 ms at (2, −290.92) about 10.08 seconds into the drive. Only 126 visible calls, 240.734 ms pre/post, 0.930 ms World processing and 0.972 ms World physics were recorded in that interval. F8 max was 150 ms. Neither maximum had a positive chunk delta. Of the 49 B4 wall intervals over 33.3 ms, seven coincided with a stage, five were 1–8 draws later, and 37 were farther away. The worst intervals occurred on opposite legs. The historical 148 ms report may have a similar symptom. Its root cause is unknown.
3. CPU snapshots on B1 included StreamDeck at 7.53 CPU seconds over 59.62 seconds and ChatGPT processes at 7.23 and 5.73. The highest surviving process on B4 was ChatGPT at 3.70 CPU seconds over 47.70 seconds. A transient Godot 4.7.2 pair appeared late in B4, after its worst interval. A separate headless Reach-HUD process was observed during the untimed image pass. The launch guard found no competing native test or render at start. These observations cannot identify which thread, driver, application or system wait caused the peaks.
4. The engine reported ObjectDB leaks during native shutdown on both treatments. No unrelated teardown changes were made.

### First and warm F8 context

| Exploratory series | Frames | p50 | p95 | p99 | Max | >16.67 | >33.3 | >50 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| A first | 1417 | 16.667 | 33.333 | 59.568 | 144.721 | 259 | 79 | 24 |
| A warm | 1484 | 16.667 | 30.589 | 32.183 | 33.734 | 336 | 5 | 0 |
| Mesh only first | 1547 | 16.667 | 25.758 | 29.088 | 33.332 | 376 | 2 | 0 |
| Mesh only warm | 1549 | 16.667 | 25.926 | 27.265 | 31.094 | 404 | 0 | 0 |

## Regression and visual checks

All 22 focused invocations passed. They cover the three cache modes, warehouse import in stock and pilot, hero car, crash isolation and repair, rear closure, courier seating and exit, physical coherence, the Tideway walk/drive proof and second-process restore, original coastal perimeter, separate Horizon Ridge, HUD radar, atomic and legacy saves, street routes and restrictions, photographic roads, studio handoff and the original quay link under the pilot flag.

The cache test compares all 101 box and cylinder parts to an independently constructed original, including positions, normals, UVs, tangents, indices, transforms, shape bounds, shadow settings and selected material values. It checks that damage to one car leaves the other intact. Warehouse tests independently read the imported vertex arrays after assembly to validate the cached length count. The existing pilot proof retained 2,095 floor rays, maximum sampled grade 4.99%, 418 sweeps, the closure detour, both map views, 64 grounded walking goals, 1,733 driving ticks and a grounded landing restore. No test modifies a player's profile.

Comparison photos are actual 1920 × 1080 viewport captures on separate reference and candidate drives. The four station triggers are 25, 76, 107 and 157 m. The chase camera interpolates on the render clock, so the views can differ by a few pixels. The final pair retains the Kestrel, shore street, beams, glazing, sunlight and road shadows. On a grid every eight pixels from the upper left (32,400 samples per pair), average absolute RGB channel differences were 1.53, 3.77, 2.18 and 5.64 out of 255. This is a visual check, not pixel equivalence. No photo run contributes to timing.

**Next bounded investigation.** Synchronize one OS scheduling and GPU queue trace with the monotonic draw timestamps, including the gap before frame_pre_draw. Correlate render-thread waits, memory pressure, uploads, driver work and process starts before changing streaming budgets. For sustained return cost, the next controlled instancing experiment should target the 725 visible-frustum walk-in lot boxes while preserving original per-lot culling, triggers and exact materials.

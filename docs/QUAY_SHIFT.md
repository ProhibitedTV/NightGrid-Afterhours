# North Quay • shift change

Local follow-up to [Tideway pacing](TIDEWAY_FRAME_PACING.md). Base `98a29b1196475b23f4d9b39f65429db403ffd774` was fetched directly from origin/main. The review branch `d226dc83` descends directly from that revision. The isolated implementation is on `codex/quay-shift`. No existing worktree, user profile, subscription or system sound configuration is part of the replay.

## Review order

1. `31fec479` stands alone on main. Crane & Gear counts vertices with ArrayMesh surface lengths. The original fallback remains for other mesh types. The independent import test still reads the complete arrays. It found 6,228 vertices across six surfaces and six material assignments, three photographic PBR families and unchanged parcel shells. The fix applies to the stock game and all test arms. No other Tideway code is required for this commit.
2. `a63e1b35` carries forward the previously reviewed opt-in route, separate slot, scoped timing and fleet reuse. The only differences from `d226dc83` at that point were the standalone warehouse change and its parity test. A uses the original unshared fleet with `--tideway-reference`. B is the reviewed shared fleet. Both include the warehouse fix, so the comparison isolates the fleet.
3. `99201dcc` adds the opt-in C treatment. The north-facing trip exposes little city geometry. On the inland return, many rooms and furnishings face away or are hidden behind continuous walls. Reuse the existing BoxOccluder3D code with the two opaque flanks of each walk-in lot as well as the existing back and upper masses. Each proxy occupies an existing stationary solid, inset 10 cm on every side. No proxy covers glazing, doors or traffic. No visibility distance, cast-shadow flag, texture, collision, physics step or population setting changes. The lot test checks all four blocker volumes against physical shapes and excludes glass. Culling remains an experiment until other streets and interior angles are checked.
4. `99c3789c` supplies the final D2 version. D adds a local service frontage to Landing 04. The rolled sheet shades follow the original bay widths and columns. Standing seams, brackets, drip edges, recessed diffusers, fluted counter cladding and enamel fascia use the pier's existing static batching. The counter bases keep their original collision and breakaway stock. The shade surface has its own mesh-derived collision. Two local soffit lights, one cool and one warm, fade between 32 and 47 metres with no shadow maps. The through aisle stays open. Original geometry and a three-wave mark, existing city metal maps, existing Anubis counter surfaces and the bundled DejaVu Sans Condensed Bold are the only art inputs. No downloaded art, new sound source or per-frame art script.

## Reproduction

Use PowerShell 7 in the isolated checkout after Godot 4.8 import. Pass `-Godot <console executable>` to override the default path. Pass `-OutputRoot <QA directory>` to select a local evidence volume. The native process check runs before each launch. Keep the GPU quiet.

```powershell
# A and B, then C and D. Each side gets its own profile and two launches.
./tools/qa/watch_tideway.ps1
./tools/qa/watch_tideway.ps1 -Quay
# Run on each printed Trace directory using Node 18+.
# D2 repeats the final pair after a sign spacing correction.
./tools/qa/watch_tideway.ps1 -OnlyBoth
node tools/qa/tideway_stats.mjs 'C:\path\to\Trace-directory'

# Untimed only. Use these after the timing passes.
./tools/qa/run_tideway.ps1 -Mode Stills
./tools/qa/run_tideway.ps1 -Mode Stills -Cull
./tools/qa/run_tideway.ps1 -Mode Stills -Cull -Canopy
./tools/qa/run_tideway.ps1 -Mode Proof -Cull -Canopy
```

Manual launch uses the unchanged project entry with `--path . -- --tideway-pilot --quay-cull --quay-canopy`. Follow X = 0 north from Central Exchange through the final shore signal. The paired city options alone leave the default roadheads and normal save slot in place. Omit both to return to the prior pilot.

### Method and limits

Windows Godot 4.8.stable.official.6b1d9928d on Anubis, RTX 3060, Vulkan 1.4.357 Forward+, 1920 × 1080 fullscreen, VSync disabled, Dummy audio, default quality. Fixed 60 Hz physics and independent uncapped rendering. The same studio-to-Main handoff, title acknowledged, world seed 834726, 16:15 clear start, staged player and car, 30 physics ticks to settle, actual entry, throttle, steering, live traffic, HUD, streaming and scripted camera yaw as the previous playback. The route spans 1,733 physics ticks at roughly 31 km/h. The measured interval begins immediately before vehicle entry and ends at the original exit threshold. No editor, image capture, altered time scale or fixed render step is used in timing. A fresh per-side profile is followed by a second launch with the same profile. OS and driver caches are not flushed.

All values are milliseconds. Engine intervals come from the F8 recorder. Wall intervals are monotonic differences between completed draws entirely within the route, excluding the incomplete boundary intervals. Neither measures display scanout. Counts use strict thresholds applied to the recorded data and nearest-rank percentiles. Changes in sample count follow actual frame cadence. CPU and GPU timers can overlap or lag. The stages include parcel work recorded before that draw. Delayed submission, uploads and driver waits can arrive after a stage. The old report used different cutoffs. The updated analyzer uses this round's thresholds on all ten runs, including A/B. This round uses 16.7, 33 and 100.

The first eight drives were A, B, C and D pairs in that order. D2 repeated the last pair after narrowing the wave and moving the lettering away from it. The final sign remained on the same header and used the same materials. D and D2 include the graphics change. Timing compares clear conditions. The wet-night passes are visual evidence only. The D2 first and warm wall p95s were 26.927 and 27.200 ms, close to the prior fleet pair. Worst-case pacing and route time worsened. None of these results justifies turning the experiment on by default.

### Completed draws

| Pass | Frames | p50 | p95 | p99 | Max | >16.7 | >33 | >100 | Stage to input | Route |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| A first | 1356 | 17.001 | 35.119 | 76.925 | 1296.503 | 808 | 89 | 12 | 724.248 | 31522.550 |
| A warm | 1477 | 16.991 | 31.481 | 34.845 | 77.880 | 884 | 28 | 0 | 552.001 | 29223.241 |
| B first | 1540 | 17.125 | 27.813 | 30.637 | 33.774 | 947 | 3 | 0 | 681.206 | 28883.642 |
| B warm | 1552 | 17.101 | 27.309 | 29.779 | 33.925 | 947 | 1 | 0 | 536.904 | 28879.434 |
| C first | 1580 | 17.169 | 25.087 | 35.331 | 84.523 | 1020 | 21 | 0 | 1504.806 | 28891.515 |
| C warm | 1487 | 17.136 | 26.210 | 61.524 | 761.322 | 979 | 41 | 12 | 536.977 | 31350.969 |
| D first | 1479 | 17.168 | 26.158 | 83.613 | 1410.354 | 974 | 39 | 12 | 661.722 | 31037.776 |
| D warm | 1508 | 16.940 | 26.424 | 72.639 | 837.874 | 899 | 51 | 14 | 526.428 | 31138.015 |
| D2 first | 1475 | 17.051 | 26.927 | 61.827 | 917.285 | 972 | 47 | 11 | 674.233 | 31409.013 |
| D2 warm | 1503 | 16.939 | 27.200 | 58.726 | 964.991 | 888 | 51 | 10 | 542.618 | 31689.344 |

### F8 engine deltas

| Pass | Frames | p50 | p95 | p99 | Max | >16.7 | >33 | >100 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| A first | 1357 | 16.667 | 37.399 | 95.234 | 145.940 | 319 | 85 | 11 |
| A warm | 1478 | 16.667 | 30 | 32.659 | 84.589 | 346 | 14 | 0 |
| B first | 1541 | 16.667 | 26.190 | 28.667 | 33.332 | 386 | 3 | 0 |
| B warm | 1553 | 16.667 | 25.758 | 27.650 | 33.332 | 390 | 1 | 0 |
| C first | 1581 | 16.667 | 23.426 | 33.333 | 61.640 | 515 | 17 | 0 |
| C warm | 1488 | 16.667 | 24.672 | 74.935 | 144.650 | 557 | 38 | 12 |
| D first | 1480 | 16.667 | 26.667 | 95.833 | 144.461 | 537 | 36 | 12 |
| D warm | 1509 | 16.667 | 25.836 | 82.575 | 149.227 | 323 | 51 | 12 |
| D2 first | 1476 | 16.667 | 26.511 | 78.302 | 147.630 | 536 | 48 | 12 |
| D2 warm | 1504 | 16.667 | 29.224 | 66.667 | 138.036 | 310 | 64 | 11 |

### Render and staging diagnostics

Each p95 is computed independently. The two draw columns are counts. Init runs from SceneTree initialization to entry input. First draw runs from staging to the first post-draw callback. The last column is elapsed time in the actual Crane & Gear phase 2 stage, not just its metadata query.

| Pass | Visible p95 | Shadow p95 | Render CPU p95 | GPU p95 | World p95 | World physics p95 | Init | First draw | Warehouse |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| A first | 6001 | 3937 | 17.267 | 10.039 | 0.839 | 0.265 | 21241.286 | 335.265 | 0.126 |
| A warm | 6015 | 3928 | 16.808 | 9.816 | 0.823 | 0.227 | 13047.126 | 161.566 | 0.194 |
| B first | 4930 | 3315 | 15.783 | 8.610 | 0.834 | 0.221 | 20759.119 | 287.694 | 0.189 |
| B warm | 4932 | 3315 | 15.158 | 8.420 | 0.826 | 0.217 | 13505.363 | 159.712 | 0.125 |
| C first | 3437 | 3325 | 13.485 | 7.466 | 0.830 | 0.213 | 24215.578 | 354.505 | 0.143 |
| C warm | 3443 | 3335 | 13.240 | 7.351 | 0.825 | 0.215 | 13072.954 | 161.428 | 0.142 |
| D first | 3441 | 3405 | 12.945 | 7.155 | 0.838 | 0.221 | 21699.743 | 261.590 | 0.144 |
| D warm | 3452 | 3414 | 11.971 | 6.292 | 0.819 | 0.211 | 13037.734 | 155.532 | 0.127 |
| D2 first | 3431 | 3365 | 13.148 | 7.407 | 0.800 | 0.223 | 21209.078 | 297.502 | 0.148 |
| D2 warm | 3427 | 3321 | 11.763 | 6.584 | 0.802 | 0.222 | 13152.712 | 161.629 | 0.143 |

## Findings

* **Draw pressure is repeatable.** On the inland straight from Z −310 to −245, warm visible call p95 fell from 6,121 in A to 5,043 in B and 3,605 in C. The corresponding render CPU p95 was 18.41, 16.63 and 14.01 ms. Shadow calls in B and C were similar. This is consistent with rejecting obstructed geometry while keeping the shadow path. C warm improved full-route wall p95 from 27.309 to 26.210 ms, but its maximum and tail were worse. The 1,505 ms staging cost on C first also needs to be counted. C and D require explicit flags.
* **Visual work has a cost.** Versus C, D adds about 70 p95 shadow submissions and two short-range light volumes. First-run wall p95 rose from 25.09 to 26.16 ms and warm from 26.21 to 26.42 ms in the initial comparison. Keep this change opt-in. It does not demonstrate 60 FPS or visual readiness across every weather, night and interior combination.
* **Long gaps track the clock more closely than location.** The largest A first gap ended around 22:38:03.36 UTC at (−48.76, −327.78), C warm at 22:43:03.51 at (2, −294.36), D first at 22:44:03.46 at (0.89, −315.94) and D warm at 22:45:02.47 at (−60, −289.83). A uses approximate process-start alignment. C/D use the recorded UTC plus monotonic offset. All 71 wall intervals above 100 ms across the ten drives ended within the first 6.2 seconds of a minute. In D2 first the longest ended at 22:50:02.958 UTC near (1.97, −308.85). D2 warm peaked near (−60.01, −296.44) at 22:51:03.303 UTC. These times are estimated from the ready timestamp and monotonic offsets, allowing for clock sampling error. This timing pattern is a lead for the earlier unexplained 148 ms report, not proof of the same cause.
* At the 1,410 ms D first peak, the recorded stage cost was 0.77 ms and the pre/post render span 49.25 ms. For the 838 ms D warm peak the corresponding values were zero and 67.44 ms. Godot CPU time in adjacent one-second samples dropped to about 0.14–0.20 CPU seconds. Explorer, ChatGPT and other desktop activity appeared in the same windows. No specific competing process can be blamed from one-second CPU samples. Stream stages, queued uploads, synchronization and OS waits can occur on different frames. All ten drives recorded no increase in the mesh, surface or draw compilation counters during the route and 24 specializations apiece. These counters do not identify driver stalls.
* The existing native ObjectDB shutdown warnings occurred in both variants and remain open. Native audio was not measured. The stock path and restore were exercised headlessly. These runs do not replace manual testing or broader city validation.

**Next bounded check.** Take one short Windows scheduling and GPU-queue trace over a minute boundary and another over the same camera segment away from it. Correlate process ready/wait time, file faults, upload queues and presents against the monotonic samples before moving any more city work. Leave the player's background services and the game quality settings alone.

## Evidence and regression scope

The local QA folder contains raw CSVs, scope events, conservative inventories, process samples and the seven untimed PNGs per review variant. The sampled CPU values are process CPU milliseconds in windows of approximately one second, not GPU utilization. A/B can be aligned approximately by launch order using the game process start times in AB-processes.csv. For C/D/D2 the interval end UTC in seconds is `ready_unix + (t_us - ready_us)/1000000`. The threshold check uses only full intervals with both endpoints in the timed drive. The first two control series use the original harness. Their weather was set by the identical untouched default clear start. C/D/D2 also record weather and the viewport occlusion switch.

The final selected 18 headless checks passed. The new launch probe ran through the project entry in stock, paired flags without pilot, prior pilot, cull and combined modes. It checked the two shore entrances, default and creator save selection, light budget, canopy clearance and center opening. The other cases covered player input and reload in separate processes, warehouse, walkable lot, perimeter, routes and closures, atomic saves, vehicle parity and damage, player entry and exit, HUD map and the existing market link. The combined physics proof retained 2,095 floor rays, 418 car sweeps, 64 targets and 2,473 grounded walking ticks. The car completed the 1,733 tick route with no airborne ticks, condition 100 and maximum sampled center error of 0.204 m. Use `-Mode Proof -Cull -Canopy` for the walk, drive, return and restore. For the startup probe use `--headless --path . --script res://tests/quay_shift_smoke.gd` with APPDATA set to a fresh isolated directory containing `quay-placement-audit`. Append the same pilot flags after `--` to check the landing.

The capture script uses identical 62° cameras and the actual Main world with a fixed clock and held city updates, no HUD. The counter camera is 1.65 m above the deck. The clear stills use 16:15 with zero film and the rainy set uses 21:45 with the built-in wetness settled at 0.74. Compared to B, sampled mean absolute RGB differences at the unchanged inland camera were 0.526/255 for C and 0.457/255 for D2 (every eighth pixel in each axis, 32,400 samples). At the rainy counter they were 0.010 and 15.461 respectively. Small framing and atmospheric variations are possible. These samples and the glass/door tests are local checks, not proof of visibility parity throughout the city.

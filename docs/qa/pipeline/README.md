# Phase 1 • Windows submission and pacing review

**Keep the default renderer and leave the stack in draft.** The repeat drive still needs 2.65 ms at the median and 9.92 ms at p95 to reach 16.67 ms. A severe inland-view stall was traced to a forced respawn in the original QA placement. See the corrected shoreline run below.

## What was compared

Anubis • RTX 3060 12 GB • Vulkan 1.4.357 device 0 • official 4.8 stable 6b1d9928d • Forward+ • Windows release template • 1920×1080 native • physics 60 Hz • seed 834726. No project or preset change. Occlusion, 170 m directional shadows, glow, SSAO, SSR, fog and existing lighting stayed in place. No editor, scaling or frame generation. Uncapped, vsync off, Dummy audio in both arms. This excludes endpoint latency and vsynced presentation. Each launch starts with disposable app data. OS and driver caches may be warm. Startup is game-ready elapsed time inside the probe.

The comparison tree combines #858 e1a62d32 with main a322c297 (tree bddfc2c4 before instrumentation). It is identical to the integration with 87f6855a used initially. This includes the new campaign reuse default. The older 23.79 / 30.24 / 35.85 ms run with 8,492 draws is historical. The comparator below is the new packaged run.

[Native driving pair, reference left and candidate right](exchange.mp4) • [Frame rows and diagnostic captures](frames.json.gz) • [All distributions and exact package hashes](metrics.json) • [JPEG differences](pixels.json) • [Smoke results](regressions.json)

![The same three frames from the rain drive](route.jpg)

### Central Exchange • rain at 18.5 h

127 m, normal driving input. Each row is one launch or lap, including its worst interval. FPS uses total frames / measured seconds. Intervals are wall time between frame-post-draw observations, not display presents. Percentiles use nearest rank. CPU and GPU are viewport p95 in ms. Over counts use strict 16.67 / 33.3 / 50 ms thresholds.

| Launch · lap | FPS | p50 | p95 | p99 | Max | CPU | GPU | Draws p50 | Visible objects p50 | Over / frames |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---|
| Reference · first |47.80|19.92|27.20|35.16|43.20|12.82|7.51|7917|2560|401/7/0 of 417|
| Default 1 · first |53.68|17.77|23.52|28.48|39.11|12.06|7.01|6976|2531|372/1/0 of 468|
| Default 2 · first |52.91|17.89|25.69|31.71|40.72|11.80|7.24|6952|2538|340/2/0 of 461|
| Default 3 · first |52.11|17.91|26.88|33.57|39.94|12.48|7.16|6943|2517|331/5/0 of 455|
| Reference · repeat |46.06|20.75|28.70|35.30|42.98|13.24|7.75|8187|2634|402/6/0 of 402|
| Fleet alone · repeat |48.30|19.67|27.07|32.61|39.35|12.51|7.38|7393|2611|421/3/0 of 421|
| Default 1 · repeat |47.27|20.07|28.03|33.90|39.56|13.01|7.59|7283|2633|410/6/0 of 411|
| Default 2 · repeat |49.84|19.25|25.86|28.29|32.51|11.76|7.45|7246|2614|431/0/0 of 435|
| Default 3 · repeat |50.59|18.86|24.92|27.96|37.39|11.95|7.12|7307|2612|434/1/0 of 441|
| Final 1 · first |53.01|18.00|24.21|29.23|33.96|11.92|6.83|6995|2526|365/1/0 of 461|
| Final 2 · first |53.00|18.06|23.86|31.61|34.33|12.21|6.99|7003|2527|377/1/0 of 461|
| Final 3 · first |52.70|18.12|24.66|28.17|35.83|12.04|7.05|7022|2565|386/1/0 of 459|
| Final 1 · repeat |49.53|18.89|26.59|29.72|45.80|12.30|7.50|7297|2638|430/1/0 of 431|
| Final 2 · repeat |47.58|19.32|28.66|34.76|42.95|13.10|8.02|7280|2613|413/9/0 of 414|
| Final 3 · repeat |49.48|19.47|25.82|28.37|32.21|12.10|7.38|7322|2604|427/0/0 of 430|
| Separate reference · repeat |61.93|15.56|23.89|29.25|32.44|13.04|6.21|8130|2620|259/0/0 of 537|
| Separate 1 · repeat |64.26|15.24|22.56|26.17|29.11|11.64|6.04|7313|2610|257/0/0 of 555|
| Separate 2 · repeat |61.85|15.84|23.64|26.84|32.84|12.26|6.18|7346|2610|254/0/0 of 535|
| Separate 3 · repeat |63.31|14.72|23.11|28.11|33.19|11.95|5.75|7382|2608|256/0/0 of 549|

Three independent launches per candidate mode before the service bake, alternating. One clean reference per mode, one fleet isolation run. Run-to-run noise limits attribution of small differences. Comparing medians across the three intermediate default repeat runs with the clean reference gives **904 fewer draws (11.0%), 1.51 ms lower median, 2.84 ms lower p95 and 7.01 ms lower p99**. Render CPU p95 fell 13.24 → 11.95 ms, GPU 7.75 → 7.45 ms. In 1,275 of 1,287 frames the target was still missed.

### Scope and costs

- [Frozen drive isolation before](owners0.json) and [after](owners1.json) uses a separate source build. Each row gives draw delta, visible delta, shadow delta, geometry node count and owner. Hide one owner only during attribution. Deltas overlap through occlusion and visibility. The whole frame went from 2140 + 5371 to 2142 + 4601 visible + shadow draws. Body/cabin shadow contribution fell 1118 → 630, wheels 171 → 117 and parked S6 312 → 84. Remaining priorities include parcel details (301 + 374), the mill (15 + 439), HQ (200 + 287), social venues (208 + 177), traffic (81 + 247), partitions (78 + 208) and flora (76 + 165).
- Fleet stage 39f6c139. A 4,328,111-byte bank replaces runtime extraction with shared depth-only vertex/index data. It comes exclusively from this project's existing fitted vehicle meshes and inherited material licenses. Regenerate with Godot headless and `--script res://tools/art/bake_fleet_depth.gd`. Keep the original visible surfaces, glazing, culling, wheel/door parents and deforming crash panels. Unknown layouts use original surfaces. The existing parked display mesh releases its role permanently before the first motion, steering, braking, occupancy or damage. No global batching across cars. Test coverage includes 119 attachments, 69 shared meshes, all near triangles and 216 LOD buffers, plus wake-up and crash paths. Changing a source while preserving counts and bounds still requires a rebake and topology check.
- Walker stage b2d4b135. Reject out-of-range candidates before schedule lookup. Avoid unchanged height/yaw writes. Eligibility, distances, ordering, physics, activation safety, lease cadence and collision calls remain unchanged. Pedestrian span p95 went from 2.50 to 2.40 ms in two diagnostic runs. The combined clean repeat p95 improved over the single fleet pilot by 1.21 ms, but this is insufficient to assign a standalone FPS gain to walkers.
- Default ready time was 25.48 s for the reference and 20.59–21.61 s across candidates. Peak sampled working set 4411 → 4147–4159 MiB and private bytes 6211 → 5975–5987 MiB. Caches vary. Godot repeat video allocation rose about 6.1 MiB and scene nodes rose 14928 → 15028. Repeat median shadow draws 6018 → 5156. Live visibility varies with tick and occlusion. No change to populations or simulation rates.
- Final service stage 5058b7ea. In the independent drive trace the first Helix lot stage took 8.37 ms at (0, −3). The existing shared plates and grinder were still constructing surfaces during play. `tools/art/bake_service_fit.gd` moves those builders and the companion bar taps into one 22,875-byte compressed resource. Geometry and metal finishes use the original in-project code. `service_fit_smoke` compares every surface array and finish to that code. Same poses, ownership, glass, contacts and existing appliance stand-ins. One additional resource is resident from startup. Across three runs, peak first-lap construction went from 8.99 / 7.17 / 6.04 ms to 3.80 / 3.37 / 3.51 ms. Median total construction fell from 30.07 to 23.86 ms. First-lap worst frames fell from 39–41 to 34–36 ms. Repeat work remained 20–24 ms in total, with a 5.86 ms stage in run two. Keep for first-use cost only. Repeat p95 was worse than the intermediate median by 0.73 ms.
- **Final vs reference** across the three final repeat runs, median draws 8187 → 7297, shadow draws 6018 → 5174, p50 20.75 → 19.32 ms, p95 28.70 → 26.59 ms and p99 35.30 → 29.72 ms. Median viewport CPU p95 13.24 → 12.30 ms, GPU p95 7.75 → 7.50 ms. Worst wall interval 45.80 ms vs 42.98. 1270 of 1275 intervals exceeded 16.67 ms, 10 exceeded 33.3 and none exceeded 50. 20.66–20.99 s ready, 4153–4155 MiB peak working set, 5986–5993 MiB private, 1492 MiB Godot peak video allocation.

## Where the frame goes

These are separate diagnostic launches. Engine phases overlap subsystem markers. Never sum independent percentiles. In the serial probe, physics-frame → process-frame includes repeated ticks. Idle → pre-draw includes activation. Pre-draw → post-draw includes CPU submission and possible waits, not pure GPU execution. The first marker crosses arming and is retained only in raw diagnostic rows. All clean interval samples are retained.

| Repeat probe, ms | Reference median / p95 | Fleet + walker median / p95 |
|---|---:|---:|
| Physics phase |4.22 / 9.68|4.11 / 9.52|
| Idle to draw |1.02 / 1.75|1.01 / 1.92|
| Draw phase |15.24 / 18.45|14.00 / 19.24|
| Post to next start |0.23 / 0.29|0.23 / 0.30|
| Pedestrians |1.02 / 2.50|0.96 / 2.40|
| Traffic control including headway |0.34 / 0.85|0.33 / 0.75|
| Traffic move and slide |0.25 / 0.66|0.25 / 0.56|
| Civic, combat and wanted |0.11 / 0.23|0.10 / 0.23|

The largest intermediate repeat trace interval (44.36 ms) included two ticks, 9.38 ms physics, 1.04 ms idle, 33.68 ms draw and 0.26 ms between phases. Draw pipeline compilation stayed at zero. The reference first-approach diagnostic recorded 51.65 ms including 24.23 ms idle, 18.97 ms draw and 8.06 ms physics. Of that idle span, 7.80 ms was block (1, −3) phase 1. The **historical** 52.165 ms event near z=80.99 in the original #858 lap had 12.819 ms viewport CPU, 6.873 ms GPU, stable node count and no corresponding build or draw compilation. No synchronized scheduler trace exists for that event. The new spikes cannot prove its cause.

Process GPU Engine counters during both timed laps put Graphics_1 median at 34.05% → 34.29%, Compute_0/1 at zero, Copy p95 below 0.21%. Adapter GPU median was 35 → 37%, P0, graphics clock 1462 → 1560 MHz, memory 7501 MHz, power 51.0 → 53.7 W. Memory activity 8 → 9% is not bandwidth. Dedicated/shared process allocations were 1710/351 → 1694/350 MiB. Peak active OS thread occupied 0.955 → 0.962 core, next thread under 0.03. These sampled windows support CPU submission pressure. Time outside the graphics engine counter cannot be classified as hardware idle or starvation. No queue-level timestamps, driver or swapchain waits, OS scheduling stacks, residency faults or bandwidth counters. No separate proof of GDScript self time, transform propagation, allocation, skeletal, visibility, audio or navigation cost. The intermediate repeat showed 57 median active bodies, 333 collision pairs and 56 islands. No reason here to relax 60 Hz simulation or change masks.

In the final package diagnostic the repeat draw phase was 13.80 / 17.87 ms median / p95, physics 4.02 / 8.67 and walkers 0.94 / 2.27. The 37.60 ms repeat outlier included two ticks, 15.94 ms physics including 7.80 ms in pedestrians, and 18.69 ms draw. The first approach peaked at 42.38 ms with 32.78 ms in draw. Sampled graphics median 32.79%, adapter 37%, top CPU thread 0.951 core and 1693 / 350 MiB dedicated / shared. Split the pedestrian timer into certification, motion and activation before changing the scheduler. Keep the 45.80 ms clean maximum separate from these instrumented outliers.

Godot GPU profiler repeat stage medians include shadows 1.91 → 1.85 ms, depth prepass 0.93 → 0.90, opaque 1.96 → 1.82, SSR 0.58 → 0.59 and SSAO 0.25 → 0.23. No shader, reflection, probe, lighting or post-processing cuts. Keep existing spatial MultiMeshes, occluders, LOD, bounded lights and staged activation. A new compute pass, indirect renderer, speculative worker queues, texture streaming change or light bake has no demonstrated benefit for these measured CPU spans. Offline immutable geometry avoids moving live scene objects across threads.

**Separate-thread A/B only.** Godot callback IDs verified a distinct rendering thread. Peak two OS threads consumed 0.888 and 0.335 core and board power median rose to 78.4 W. The engine warned of experimental instability. Some post-draw intervals shared a simulation and viewport sample. The fixed-rate film ended at 257 frames vs 261. It fails the matching gate. The experimental 63.31 FPS median launch and 23.11 ms p95 describe callback throughput, without proof of smooth presentation. Drop `-Thread separate` for the unchanged default. Do not ship that override.

## Other routes

Reference → candidate, ms. One matched launch per condition, with 120 samples per stationary view after 28 settling frames. These are local probes, not district-wide rates. Helix uses normal action input plus a jump at the raised entry sill after grounded walking caught there. No physics bypass. The raised sill remains a gameplay issue. HQ, Brickwater, Afterhours and Helix use the final sites run below. Rainy night, Ironhaven and regional driving compare the fleet and pedestrian change before the subsequent hospitality bake. The 98 m regional acceleration test peaked at 109.38 km/h. It cannot certify long-distance streaming.

| View | p50 | p95 | p99 | Draws p50 |
|---|---:|---:|---:|---:|
| Synaxis HQ |13.15 → 11.78|17.40 → 12.86|23.19 → 16.30|4253 → 4151|
| Brickwater alley |4.39 → 4.13|7.83 → 7.79|8.19 → 8.02|1417 → 1383|
| Afterhours alley |4.17 → 3.87|7.87 → 7.18|8.15 → 7.97|1147 → 1122|
| Helix entry |18.09 → 16.96|22.32 → 21.05|24.48 → 24.01|4859 → 4600|
| Helix exit |17.60 → 16.51|22.40 → 20.04|23.86 → 21.85|4873 → 4638|
| North Quay passage |13.90 → 13.65|15.49 → 15.47|16.06 → 16.62|5008 → 4759|
| Waterfront inland |22.27 → 19.54|28.65 → 24.17|31.12 → 25.58|5804 → 5740|
| Waterfront seaward |2.92 → 2.40|5.71 → 5.21|6.12 → 5.42|27 → 27|
| Static Room |5.68 → 5.46|9.12 → 8.72|10.04 → 9.11|1607 → 1539|
| Prism Club |10.23 → 10.47|11.34 → 11.53|12.14 → 12.62|2898 → 2855|
| Blue Hour |5.38 → 4.95|8.87 → 8.62|9.45 → 8.98|1279 → 1228|
| Vesper Market |11.47 → 10.13|14.63 → 12.04|16.39 → 13.37|3816 → 3205|
| Rain night repeat |16.27 → 15.74|21.49 → 20.66|25.20 → 25.03|5456 → 5095|
| Ironhaven |7.59 → 7.62|10.27 → 8.55|11.19 → 9.51|424 → 424|
| Fast regional repeat |13.56 → 9.83|19.75 → 12.55|22.25 → 13.39|1969 → 1688|

Some tails rose, including first-approach night p99 (25.10 → 30.72 ms), the North Quay passage and Prism Club. The night repeat maximum rose to 34.73 ms. Ironhaven has unchanged draws. Keep the regional timing gain provisional. Club checks exercise open frontages and confirm active patrons, without claiming full indoor crowds.

**Rejected recovery case.** The first inland setup placed the player below the offshore camera. Both launches logged a fall to y=−15.51 and respawn, producing 221.98 / 217.42 ms maxima. In the [rejected instrumented reproduction](inland.json), frame 206 took 218.59 ms and ran 86 synchronous chunk stages totaling 148.47 ms, followed by eight physics ticks. Do not double count nested events. The comparison retains the lens but puts the player on the North Slip recovery landing (42, 1.16, −259). Check floor contact and displacement and fail any logged respawn. Corrected maxima 31.56 → 25.65 ms. [Independent guarded trace](shoretrace.json) has no chunk stages during the inland view. This fixes the benchmark. Actual emergency recovery still has a synchronous rebuild risk. Earlier seaward shots are retained as diagnostics only. Use the paired shore runs for water.

### Visual checks

[HQ, Brickwater, Afterhours and crane](districts.jpg) • [Static Room, Blue Hour, Prism Club, North Quay passage, skyline and Vesper](lived.jpg) • [Ironhaven](ironhaven.jpg)

Reference left throughout. Original 1920×1080 JPEGs were compared before video encoding. The first candidate and the final fixed 30 Hz film match byte for byte. Against reference, 259 of 261 frames are identical. Frame 55 changes 26 pixels in one 8×8 block with maximum channel delta one. Frame 230 changes 57 pixels within another 8×8 block and one pixel exceeds eight levels. Both lie against the far left facade. No large silhouette, contact, glazing or lighting change observed in those crops. Fixed film is visual evidence only. Uncapped station shots have independent animations. Water, character poses and traffic vary between samples. Club facades are visibly repetitive, existing storefronts still have blank surfaces and the crane view is a poor load proxy. This review makes no art acceptance claim.

## Reproduce

1. Use the integrated main plus #858 and #859 for reference, then add this runtime patch. Keep existing imports and use separate empty output folders. The reference drive uses local aa9a71f4, stations fe6bd2f3, corrected coast 9212b3eb. Changes between them are QA-only. Fleet-only 39f6c139, combined b2d4b135 and 354a9e14, service 5058b7ea, final guarded stations 10ec133d. These are local integration IDs. The scoped review branches omit the unrelated main merge. See the per-run package SHA-256 values in metrics.json.
2. Export with Godot 4.8 stable `--headless --path . --export-release "Windows Desktop" <folder>/NightGrid-Afterhours.exe`. Put the source revision in revision.txt beside the EXE and PCK. For regional runs use the Cascadia Assembly preset with the verified regional concept map and relief following tools/qa/cascadia.ps1.
3. In PowerShell run `./tools/qa/pipeline_windows.ps1 -Package <folder> -Run trial1 -Route drive`. Repeat with new run names. Alternate with `-Thread separate` only for the experimental arm. Use `night`, `sites`, `busy`, `film` and Assembly `port`, `fast` as separate routes. Run `drive -Trace -Counters -GpuProfile` separately and `busy -Trace` for the inland reveal. Use the capture machine's time zone to join PDH and NVIDIA samples. The counters report the maximum per engine label and do not add concurrent engines.
4. Use `py -3.11 tools/qa/pipeline_metrics.py --out builds/phase/summary trial1 trial2 trial3` for timing runs only. Quantile arrays are p50, p95, p99, max. Stream pairs are total and max. Standalone sites use wall/cpu/gpu in ms. Trace spans use µs and include nested work. Process samples are roughly 500 ms apart. Static memory counters in release return zero, so use process and GPU measurements. Compare isolated film or still pairs with `py -3.11 tools/qa/pipeline_pixels.py --out pixels.json refFilm,newFilm` (Pillow).
5. Run the scripts listed in regressions.json using `--headless --fixed-fps 60 --audio-driver Dummy --script res://tests/<name>_smoke.gd` with isolated APPDATA. Strip the plus suffix and pass `-- --cascadia-assembly` for slip_field. The project preflight, overhead audit tests and 20 Godot checks passed. The last checks ran as the independent hospitality work was being prepared. Two further checks cover service_fit and anubis_hospitality. These do not certify every mission, save version, audio path, boat or pedestrian route.

## Remaining work

Instrument presentation and the renderer with a graphics queue and scheduler capture before changing the engine thread model. Target the 17.87 ms draw-phase p95, then narrow attribution within parcel/HQ submission and the mill's 439 shadow draws. Investigate staged recovery behind the existing collision gate. Do not count recovery as normal travel. Preserve all outliers and compare more clean reference launches before adopting a default. No Nsight, RenderDoc or present-level capture was available in this pass.

# Light on the service walls

**Default scope** — Vesper Market and Afterhours. North Quay is shown for review only. Its measured frame-time regression keeps it behind `--lining-quay`. Use `--lining-reference` to revert all three sites visually.

This follows the [Brickwater walk and lighting study](../night-shift/). The Vesper Market display, Afterhours parcel counter and North Quay shelter sit on the original campaign blocks. Each uses the existing doors, window banks, services, overhead assembly and lights. The wall below the Quay bench retains its exposed masonry. No change to the COIL alley.

The native pairs show the original on the left and the three-site experiment on the right. All views use the campaign scene with a fixed inspection camera. The source build ran at 1920 × 1080 on Anubis, Godot 4.8 stable, Vulkan Forward+, RTX 3060 12 GB, 60 Hz physics, Filmic and exposure 1.0. The plates are scaled from full-resolution JPEG captures. No offline rendering or grading is mixed into the pairs.

![Market supper, reverse, parcel counter and Quay shelter](evening.jpg)

![Daytime approach at all three passages](day.jpg)

![Menu, show bill, harbor notice and rain](hardware.jpg)

## What changed

The first trial used the existing photographic curb aggregate. Its coarse mineral chips competed with the menu and made both elevations read like pavement. The revised finish uses Rob Tuytel’s [CC0 plaster scan](../../../assets/pbr/synaxis_architecture/SOURCE.json) at one metre per repeat, with a second scale for uneven paint coverage. The painted skirt, expansion seams and cast substrate take the ambient and roughness maps independently. A salt band is restricted to the marine base. The rolled sign returns and washer heads are geometry. The atlas is original NightGrid artwork rasterized with Pillow and system Arial Bold. No font file is distributed.

![Rejected aggregate at left and selected plaster at right](trial.jpg)

The bake imports the accepted passage model, excludes transparent display faces from visibility rays and samples short-range hemisphere visibility, facing light from the actual pendant and strip positions, and an inclined rain ray. The diffuse term uses inverse square attenuation with a small residual in shadow. Night intensity comes from the original clock. The contact mask follows the sign return and the pair of condenser supports. These masks cannot track moving occluders or changing wind direction. The signs are fixed neighborhood prints with no new interactions.

Each streamed passage has one new opaque surface, one inherited range of 86 m with a 6 m margin, shared shader and texture bindings, and no new shadow pass, collision owner, light or processing callback. Hardware protrudes at most 43 mm. Existing mass geometry still casts the wall shadows. The new glTF and compressed print atlas are preloaded in the existing row library. The three meshes contain 13,720, 13,720 and 7,096 triangles before imported LOD. The higher grid density carries the baked vertex channels. The Blender export triangulates the screw caps to preserve glTF tangents. Headless passage regression checked all four blocks, the clear path, unload, shared resources, mask and tangent streams, weather and clock. It returned `PASSAGES rain=4 failures=0`.

## Native measurements

Each timed view has 120 consecutive draw callbacks after 28 settling draws. Readback follows timing. Columns give original → three-site experiment. Frame intervals are p50/p95/p99 in milliseconds, CPU and GPU are viewport p95 milliseconds, and draws and video allocation are medians. These include streamed scenery, shadows and moving actors. Whole-frame counters can vary by more than the added surface. CPU time here measures the viewport, not the full process. Frame intervals exclude presentation telemetry. The timed SSIL station is an isolated experiment.

| View | Intervals | GPU | CPU | Draws | Video MiB |
|---|---|---|---|---|---|
| coil | 4.79/8.62/10.34 → 4.67/8.36/9.21 | 3.83 → 3.84 | 2.54 → 2.50 | 1326 → 1326 | 1527.8 → 1531.1 |
| drain-rain | 5.06/8.93/9.91 → 5.43/10.09/13.21 | 3.71 → 3.68 | 2.68 → 3.48 | 1398 → 1394 | 1561.2 → 1564.5 |
| pickup | 4.01/7.89/8.56 → 3.66/7.74/8.26 | 3.49 → 3.37 | 2.13 → 1.80 | 832 → 828 | 1557.9 → 1561.2 |
| shelter | 14.59/15.91/16.96 → 14.66/16.65/17.62 | 5.00 → 5.10 | 7.63 → 8.09 | 4519 → 4520 | 1543.4 → 1546.7 |
| supper | 11.98/14.61/16.62 → 11.76/14.22/15.95 | 4.60 → 4.74 | 6.97 → 6.66 | 4295 → 4295 | 1528.5 → 1531.9 |
| supper-rain | 11.00/12.01/12.68 → 11.00/12.25/13.53 | 4.45 → 4.57 | 5.37 → 5.51 | 3640 → 3622 | 1560.0 → 1563.3 |
| supper-ssil | 11.65/12.74/13.11 → 11.84/13.61/14.67 | 5.44 → 5.62 | 6.07 → 6.39 | 4296 → 4298 | 1576.5 → 1579.8 |
| harbor-day | 13.75/15.45/17.28 → 13.77/15.28/16.77 | 4.78 → 4.58 | 7.66 → 7.69 | 3788 → 3788 | 1482.6 → 1483.7 |
| late-day | 3.36/7.15/7.54 → 3.59/7.08/7.46 | 3.13 → 3.27 | 1.64 → 1.78 | 484 → 485 | 1498.1 → 1499.2 |
| market-day | 5.45/9.05/9.93 → 5.60/9.38/10.56 | 3.76 → 3.91 | 3.40 → 3.62 | 1527 → 1528 | 1497.7 → 1498.8 |
| menu | 6.92/10.20/11.42 → 6.82/10.34/11.04 | 3.61 → 3.81 | 4.30 → 4.37 | 2927 → 2928 | 1497.7 → 1498.8 |
| show | 4.31/8.02/8.90 → 4.07/7.54/8.55 | 3.27 → 3.40 | 2.75 → 2.23 | 1244 → 1245 | 1498.1 → 1499.2 |
| wake | 14.23/15.79/16.54 → 14.55/20.01/30.10 | 4.82 → 5.11 | 7.32 → 9.61 | 4595 → 4596 | 1482.6 → 1483.7 |
| wake-rain | 14.62/16.16/17.73 → 14.70/16.16/18.16 | 4.92 → 5.27 | 7.82 → 7.81 | 4588 → 4589 | 1482.6 → 1483.7 |

One close view deserves separate treatment. The North Quay notice produced a burst around draw 40 in lin4. The peak of 36.291 ms coincided with 9.286 ms viewport CPU, 4.927 ms GPU and 4,596 draws. In lin5 draw 42 reached 95.984 ms with 7.354 ms viewport CPU, 4.133 ms GPU and 4,596 draws. There was no corresponding jump in video allocation. These measurements cannot attribute the delay. The test machine was shared with QA work and the isolated profiles were on the NAS. The peak remains in the results.

The following runs use three independent launches per setting. Controls are lin0, linref1 and linref2. Candidates are lin4, lin5 and lin6. Each half gives three p95 frame intervals followed by the medians of frame, viewport CPU and GPU p95, then the single worst interval. All times are in milliseconds.

| View | Control p95s | Median | CPU | GPU | Peak | Candidate p95s | Median | CPU | GPU | Peak |
|---|---|---|---|---|---|---|---|---|---|---|
| harbor-day | 15.448, 15.119, 14.608 | 15.119 | 7.3 | 4.493 | 18.44 | 15.28, 15.105, 15.479 | 15.28 | 7.694 | 4.582 | 18.549 |
| wake | 15.795, 15.705, 15.707 | 15.707 | 7.341 | 4.929 | 18.788 | 20.011, 19.731, 16.659 | 19.731 | 9.548 | 5.113 | 95.984 |
| wake-rain | 16.157, 15.489, 16.31 | 16.157 | 7.817 | 5.231 | 19.28 | 16.155, 18.579, 17.091 | 17.091 | 8.222 | 5.189 | 22.069 |
| show | 8.021, 7.835, 7.715 | 7.835 | 2.609 | 3.273 | 10.504 | 7.545, 8.355, 7.477 | 7.545 | 2.228 | 3.399 | 10.153 |
| menu | 10.198, 10.56, 9.931 | 10.198 | 4.242 | 3.611 | 11.588 | 10.338, 10.466, 11.679 | 10.466 | 4.522 | 3.818 | 14.338 |
| market-day | 9.047, 9.614, 8.72 | 9.047 | 3.403 | 3.784 | 13.407 | 9.376, 9.127, 9.369 | 9.369 | 3.668 | 3.908 | 19.96 |
| late-day | 7.152, 6.84, 6.706 | 6.84 | 1.622 | 3.359 | 8.208 | 7.075, 6.884, 6.944 | 6.944 | 1.785 | 3.44 | 8.463 |

The Quay dry median p95 rose by 4.024 ms and the rainy median by 0.934 ms. The repeated controls did not show the same excursion. Although near-field plaster costs only a fraction of a millisecond more on the viewport GPU, the complete view fails the frame pacing goal. The Quay instance is excluded by default. The preloaded glTF and shared atlas remain resident. There is no global quality change. At Vesper, the menu costs 0.268 ms more at median p95 and remains below the target. At Afterhours the close show bill stays under 8 ms at median p95. The camera facing the Quay bench still has a long empty stretch in the middle distance. The broad higher floors and distant skyline need further work.

## Default confirmation

All three smoke profiles passed. The proposed default enables Supper and Matinee alone. One further pair of runs measured the default. Compared with the original frames, the three Quay detail views match byte for byte. The shelter and wet shelter differ by at most seven and four code values per channel. Compared with the three-site experiment, the Vesper and Afterhours selected dry views match byte for byte. The largest rainy Vesper changes are on the moving elevated crossing at the far end of the lane. [Full-image error statistics](pixels.json) cover 15 comparisons. These two crops show the crossing in the experiment and the proposed default.

![Overhead crossing detail](crossing.jpg)

The following table repeats the earlier comparison with the **default** instead of the all-site trial. These are single runs and do not establish 60 FPS in traversal. The contextual video allocation rises by about 3.3 MiB.

| View | Intervals | GPU | CPU | Draws | Video MiB |
|---|---|---|---|---|---|
| coil | 4.79/8.62/10.34 → 4.44/8.00/8.43 | 3.83 → 3.80 | 2.54 → 2.30 | 1326 → 1326 | 1527.8 → 1531.1 |
| drain-rain | 5.06/8.93/9.91 → 5.14/8.80/9.21 | 3.71 → 3.68 | 2.68 → 2.60 | 1398 → 1394 | 1561.2 → 1564.5 |
| pickup | 4.01/7.89/8.56 → 3.69/7.54/7.90 | 3.49 → 3.56 | 2.13 → 1.86 | 832 → 828 | 1557.9 → 1561.2 |
| shelter | 14.59/15.91/16.96 → 14.66/15.90/16.64 | 5.00 → 5.14 | 7.63 → 7.61 | 4519 → 4519 | 1543.4 → 1546.7 |
| supper | 11.98/14.61/16.62 → 11.48/12.75/13.68 | 4.60 → 4.71 | 6.97 → 5.78 | 4295 → 4295 | 1528.5 → 1531.9 |
| supper-rain | 11.00/12.01/12.68 → 11.07/12.23/12.78 | 4.45 → 4.55 | 5.37 → 5.22 | 3640 → 3608 | 1560.0 → 1563.3 |
| supper-ssil | 11.65/12.74/13.11 → 11.65/12.50/13.16 | 5.44 → 5.43 | 6.07 → 6.17 | 4296 → 4299 | 1576.5 → 1579.8 |
| harbor-day | 13.75/15.45/17.28 → 13.71/15.21/16.35 | 4.78 → 4.51 | 7.66 → 7.92 | 3788 → 3788 | 1482.6 → 1483.7 |
| late-day | 3.36/7.15/7.54 → 3.30/6.74/7.37 | 3.13 → 3.47 | 1.64 → 1.58 | 484 → 485 | 1498.1 → 1499.2 |
| market-day | 5.45/9.05/9.93 → 5.43/9.17/9.72 | 3.76 → 3.84 | 3.40 → 3.62 | 1527 → 1527 | 1497.7 → 1498.8 |
| menu | 6.92/10.20/11.42 → 6.89/10.08/10.54 | 3.61 → 3.80 | 4.30 → 4.21 | 2927 → 2928 | 1497.7 → 1498.8 |
| show | 4.31/8.02/8.90 → 4.10/7.93/8.30 | 3.27 → 3.24 | 2.75 → 2.47 | 1244 → 1245 | 1498.1 → 1499.2 |
| wake | 14.23/15.79/16.54 → 14.32/16.25/16.71 | 4.82 → 4.66 | 7.32 → 8.82 | 4595 → 4595 | 1482.6 → 1483.7 |
| wake-rain | 14.62/16.16/17.73 → 14.48/16.09/17.30 | 4.92 → 5.11 | 7.82 → 8.51 | 4588 → 4588 | 1482.6 → 1483.7 |


[Street statistics](pass/stations.json) and [raw data](pass/stations.json.gz) • [Detail statistics](lin/stations.json) and [raw data](lin/stations.json.gz)

## Packaged Central Exchange control

[Distributions and package hashes](release/metrics.json) • [Raw drive data](release/frames.json.gz)

Three independent Windows Desktop release launches per revision using the [Phase 1 benchmark](../pipeline/README.md), rain at 18.5 h, 127 m, uncapped 1080p, isolated profiles and default render thread. The reference is the final Brickwater executable (shift2a through shift2c) built from 145f5f9e. The two-passage revision is 4a8a1155 (liningA through liningC). The candidate was exported to NAS storage, copied with SHA-256 verification and executed locally on C: like the reference. The earlier trial package b4ff2b43 could not launch from the network volume and contributed no samples. The two revisions differ in resource-prefix spelling after a project preflight fix. The resolved texture paths are identical.

| Repeat lap | FPS | p50 / p95 / p99 ms | Worst ms | Viewport CPU / GPU p95 ms | Median draws | Over 16.67 / 33.3 / 50 ms |
|---|---:|---|---:|---|---:|---|
| Brickwater A |49.38|18.860 / 27.005 / 30.114|37.365|12.745 / 7.694|7323|429 / 1 / 0|
| Brickwater B |50.00|18.956 / 25.337 / 29.846|31.138|12.357 / 7.518|7361|430 / 0 / 0|
| Brickwater C |49.50|19.179 / 25.681 / 29.281|35.352|12.204 / 7.447|7328|430 / 1 / 0|
| Passage A |49.12|19.496 / 25.923 / 28.966|33.858|12.607 / 7.592|7399|426 / 2 / 0|
| Passage B |49.32|19.145 / 26.017 / 33.406|35.380|12.464 / 7.312|7293|429 / 5 / 0|
| Passage C |49.13|19.313 / 26.031 / 28.895|35.970|12.104 / 7.496|7295|427 / 1 / 0|

Median repeat performance moved from 49.50 to 49.13 FPS and 25.681 to 26.017 ms p95. Video allocation rose from 1495.2 to 1498.5 MiB and median peak working set from 4225 to 4291 MiB. The worst first-approach interval moved from 49.800 to 41.413 ms. No repeat lap registered a draw pipeline compilation. Central Exchange measures regional overhead and does not frame the signs themselves. The p95 difference is within the spread of the three reference runs. The extra slow frames on the second candidate drive and the Quay outlier need investigation before broader adoption.

## Reproduction and provenance

Use the [isolated native capture protocol](../night-shift/README.md) with `res://tools/qa/surface_review.gd` as the script and `--urban-timing` after the separator. One run collects 18 contextual views. Add `--lining-detail` for seven daylight and hardware views. The optional `--lining-reference` skips placement. Pass `--lining-quay` for the three-site experiment. The contextual baseline predates the new resources. The close reference runs with placement off, so preload costs are present there. The same weather, camera, seed, exposure and engine settings are checked separately for each series.

Run `py -3.11 tools/qa/shift_metrics.py --passages --root <urban-folder> --out <report-folder> pass0 pass1 pass2 pass3 pass4 passdefault` and repeat with `lin0 lin1 lin2 lin3 lin4 lin5 lin6 linref1 linref2 lindefault` in a separate output folder. Index 0 is the reference, 1 aggregate, 2 plaster, 3 the first fasteners and 4 the corrected tangent export. Indices 5 and 6 repeat 4. The two ref runs repeat the unlined detail control. The default runs confirm the two-site configuration. The first aggregate wide capture had uncompressed prints without mips. Later captures use the mipmapped S3TC atlas. The pilot comparisons include those changes and normal run variance. No isolated timing claim is made for a single shader operation.

The artist sources are [passage_lining.py](../../../tools/art/passage_lining.py) and [passage_print.py](../../../tools/art/passage_print.py). Run the former in Blender 5.3 background factory mode and the latter with Python 3.11 and Pillow, then reimport with Godot 4.8. The original glTF remains untouched.

| File | Bytes | SHA-256 |
|---|---:|---|
| passages.glb input |11079716|811FBEA9243144E168B0AC5069E4B7A43741133A33EF730B5CAB28081DEE26B1|
| passage_lining.glb |1304016|3A02BA092272B0956C7C407E61FCEC42545C13B1CB21FE7AF78E1D7221EB8EC9|
| passage_print.png |310488|FD1504C3FF06097D697BFD809F8D5B804A583CD482BBD59CE9192D4350FA4864|

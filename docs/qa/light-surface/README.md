# Intimate urban density • Light, surface and atmosphere

**Review build** `d391f662` on top of #855 (`dba41a33`). See the [technique assessment](TECHNIQUES.md) for decisions, limitations and open work. The city’s layout, navigation, game clock, saves, missions and global lighting defaults are unchanged.

## Native review

Godot 4.8 stable Forward+ Vulkan, RTX 3060, native 1920 × 1080, filmic exposure 1.0, VSync off, SSAO, SSR, glow and atmospheric fog on, seed 834726. The left column shows the #855 baseline and the right column the candidate. Only the comparison with SSIL explicitly enables it. Original native frames were captured in the loaded campaign and Assembly using a staged inspection camera.

| Paired views | Top to bottom |
|---|---|
| [Passages](lanes.jpg) | Brickwater workshop, overhead pipe bridge, Vesper food display, Afterhours lockers and covered North Quay bench |
| [Exit and city](market.jpg) | Walk towards the street, the two-stall market exit, Horizon Commons garden court and Afterhours upper rooms |
| [Weather](weather.jpg) | Same Vesper street and clock in clear and rainy weather, wet quay shelter, industrial drain |
| [Unscaled crops](crops.jpg) | Meter, ceramic case, wet Vesper display and pavement. Crops are 740 × 404 pixels from the same area of each full-resolution JPEG. |
| [Regional streets](regional.jpg) | Ironhaven, Silica Valley, Redwood Heights, Ashford, Saltmere and Delta Junction |

![Paired passage views](lanes.jpg)

The Vesper glass previously put a hard white reflection over the shelf. The second case pass combines a wider specular response with a recessed tile backing and turned bowls. A highlight still moves across the tile. The angular planting, repeated rear bins, large featureless upper walls and identical merchandise across several towns remain visible. The public garden belongs to the residential district of Horizon Gardens. The residential review still needs an enclosed apartment courtyard.

The 35.27-second silent 1080p reel uses normal movement input in nine staged walks with an inspection lens ahead of the character. At 15.73–19.53 s the player walks out of Vesper toward the paired light pools. The later wet shots use a settled film of 0.74. The reel uses fixed 30 fps for readback. It is separate from the uncapped timing runs. SHA-256 of the MP4 is `88b6572400b7cea0f1e3da105b2cdaf9e201b8f41c3a087af2e695a6988012f9`.

## Native timings

Values run from baseline to candidate. Each pose uses 28 settling frames, then 120 consecutive uncapped intervals before image readback. Wall, render CPU and GPU times use ms. CPU and GPU overlap. Draws are whole-frame medians. No samples were dropped. These single runs include ordinary actor variation and do not isolate small changes from system noise.

| Campaign view | Draws | Wall p95 | Wall p99 | Render CPU p95 | GPU p95 |
|---|---:|---:|---:|---:|---:|
| Brickwater workshop | 1971 → 1967 | 9.27 → 8.50 | 11.33 → 9.90 | 2.86 → 2.70 | 3.63 → 3.91 |
| Brickwater drain | 2351 → 2350 | 12.43 → 11.56 | 13.06 → 12.07 | 4.47 → 4.23 | 3.49 → 5.56 |
| Afterhours lockers | 1272 → 1268 | 9.16 → 8.37 | 10.55 → 11.61 | 2.75 → 2.54 | 3.21 → 3.27 |
| Quay shelter | 7436 → 7430 | 27.17 → 28.12 | 30.15 → 29.32 | 14.03 → 14.00 | 7.87 → 7.64 |
| Vesper rain | 9607 → 9612 | 28.76 → 28.68 | 30.10 → 29.89 | 15.78 → 15.87 | 8.64 → 8.37 |
| Vesper with SSIL | 9902 → 9897 | 30.94 → 30.41 | 33.09 → 33.33 | 17.01 → 16.39 | 9.25 → 9.31 |
| Vesper Market | 9889 → 9885 | 33.07 → 29.65 | 36.67 → 31.39 | 17.03 → 16.79 | 8.63 → 8.27 |

| Regional storefront at night | Draws | Wall p95 | Wall p99 | Render CPU p95 | GPU p95 |
|---|---:|---:|---:|---:|---:|
| Ashford | 1122 → 1121 | 9.09 → 9.74 | 10.44 → 10.78 | 2.15 → 2.29 | 8.51 → 8.41 |
| Delta Junction | 1071 → 1071 | 9.83 → 10.21 | 10.51 → 11.84 | 2.16 → 2.23 | 6.33 → 6.64 |
| Ironhaven | 458 → 458 | 8.51 → 8.83 | 8.87 → 10.08 | 1.56 → 1.59 | 6.87 → 7.06 |
| Redwood Heights | 926 → 924 | 8.81 → 9.39 | 9.27 → 10.70 | 1.57 → 2.22 | 6.40 → 6.51 |
| Saltmere | 384 → 384 | 8.80 → 8.30 | 11.40 → 8.94 | 1.53 → 1.43 | 3.97 → 4.00 |
| Silica Valley | 301 → 301 | 7.88 → 9.00 | 8.14 → 10.01 | 1.26 → 2.01 | 4.76 → 5.06 |

**Controlled trials.** The campaign record includes the unchanged baseline, an in-progress receiver pilot, a broader intermediate build, its matching optional parcel culling trial and the pinned final run. The intermediate recordings were made before commit and carry their parent revision in the raw source metadata. The culling A/B uses the same intermediate code. At Vesper, culling reduced 9,882 draws to 9,237 and wall p95 from 26.83 to 24.96 ms. At North Quay it reduced 7,430 draws to 6,549 while wall p95 rose from 23.58 to 25.27 ms. Culling remains optional. The SSIL experiment increases GPU p95 at Vesper on both revisions. No default environment switch was changed.

**Memory.** Across campaign poses excluding the explicit SSIL sample, peak engine video allocation changed from 1528.74 to 1534.85 MiB, texture allocation from 1226.08 to 1228.09 MiB, and static memory from 434.22 to 439.12 MiB. This is Godot accounting. It excludes full system RAM usage and cannot establish physical VRAM residency. The largest regional video allocation changed from 1547.73 to 1548.49 MiB.

**Motion.** The original #855 daylight route and inspection lens measured the following p95 intervals. Brickwater 9.91 → 8.60 ms, Vesper 16.42 → 16.46 ms, Afterhours 8.31 → 8.04 ms and North Quay 23.98 → 24.65 ms. The last walk rose from 4,952 to 5,001 median draws. The routes were preloaded and no block construction ran inside their timed windows. This leaves first approach, sustained driving, the earlier Central Exchange bottleneck and 60 fps acceptance open.

Complete settings, poses, engine memory, p50/p95/p99/max wall samples and threshold counts are in [campaign.json](campaign.json), [regional.json](regional.json) and [walks.json](walks.json). Regional tests include a preliminary run before pinning. The final timings use the last entry in each run list.

## Asset provenance and reproduction

**Regression evidence.** Fifteen Godot smoke scripts passed in isolated profiles. Campaign coverage included passage, practical_lighting, central_exchange_shop_lighting, shop_row, walk_in_lot, anubis_horizon_garden, staged_city_streaming, physical_coherence, brickwater_alley, atomic_save, legacy_save_boot, world_audio and central_road_surface. Assembly covered service_lane and photo_road_network. The service test now classifies rear lots from their collision profiles, then independently checks one bounded spot at every public entry. It passed 32 entry checks, 20 rear foundation checks and 766 path probes. The Windows Desktop export included the field, label sheet and shader include, reached world readiness with Vulkan and shut down with code zero. The export used a disposable profile and silent audio driver. Captures came from the source game, with no claim of a complete exported playthrough.

**Remaining risks.** The wet Brickwater GPU p95 increased from 3.49 to 5.56 ms, although its median changed from 3.00 to 3.13 ms. The floor joints can become a broken line at a shallow view angle. The baked receiver cannot respond to moving occluders and the glass is still an approximation. The fixed street shot pairs daylight with the rain preset at the same hour, while the existing rainy sky selection is shared across several clock settings. Repeat the wet route and inspect oblique angles before accepting the effect for wider use.

Original NightGrid geometry and register artwork. The [Blender receipt](../../../assets/models/nightgrid/shop_row/passages.json) binds the GLB and packed field to the authoring scripts. Run Blender 5.3 in background with `--factory-startup --python-exit-code 1 --python tools/art/author_passages.py`. The companion [offline bake](../../../tools/art/passage_bake.py) traces the actual opaque triangles in Blender's BVH. Each of four strips in the 512 × 400 field covers 6.4 × 20 m at 5 cm per sample. R stores local visibility, G stores square-root encoded fixture irradiance, and B stores drainage. This is a static diffuse receiver approximation. It does not simulate secondary rays or bake the daylight sky. No high-poly or intermediate source scene ships.

The artwork reuses the existing [CC0 metal plate](../../../assets/models/nightgrid/crane_gear/SOURCE.json), [concrete](../../../assets/models/nightgrid/central_exchange_curb/SOURCE.json), [walnut and long white tile](../../../assets/pbr/synaxis_breakroom/SOURCE.json) sets and the original [High Street pendant](../../../tools/art/author_high_street.py). Existing controls, venue sound and environmental emitters remain in place. No new audio content or interaction was added.

Run the PowerShell harness `tools/qa/urban_review.ps1` with a fresh `-Run`, a Godot 4.8 console path and the following selections. Supply the same driver from the review branch when benchmarking an imported baseline. The two timed campaign drivers require different run names.

| Area | Mode | Driver under tools/qa | Purpose |
|---|---|---|---|
| campaign | timing | surface_review.gd | 18 fixed shots including the paired SSIL trial. Use -ParcelOcclusion for a separate optional run. |
| regional | timing | surface_towns.gd | 12 day and night frames across six settlement streets |
| campaign | timing | passage_walk.gd | Existing 21 m walking routes |
| campaign | film | surface_walk.gd | Nine continuous input-driven clips, including the reverse exit |

Compare the timing directories with `tools/qa/surface_metrics.py` and the walking pair with `tools/qa/passage_metrics.py`. Pose comparison checks camera transform, clock, exposure, weather, surface film, sky and driver digest. A missing capture or unmatched trace fails comparison.

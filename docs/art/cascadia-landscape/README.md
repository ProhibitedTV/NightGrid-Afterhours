# Cascadia landscape review

[Watch the continuous Morrow Bay to Ironhaven crossing](Morrow-to-Ironhaven.mp4) · [Matched camera positions](stations.json) · [Jump to the 28 pairs](#native-comparisons)

This is a landscape candidate for **Cascadia Assembly**. The pinned starting tree is `8787df3c90aaa5053390359771acb676aa640534`, the integration of the coastal work with Cinematic Drive. The regional graph is `cs1-34899accbbe6` on Windows. The campaign harbor has its own water level and gameplay boundaries. The statewide datum stays at **−1.15 m**. No new water route, swim volume, road centerline, building address or save ID was introduced.

## What the survey found

[Baseline grid and road measurements](before/terrain.json) · [Updated measurements](after/terrain.json) · [Road and placement checks](after/results.txt) · [Windows package audit](windows.txt)

The survey reads the live graph's projected polylines, shoreline polygons, hills and site anchors, then decodes the actual shipped height data. All coordinates use metres with +X east and +Z south. The comparison samples the shared 7.5 m lattice from (−1440, −4320) to (7920, 7440). The foundation figures describe the **terrain beneath pads**. Morrow's city foundation occupies a deliberate cutout in the relief. Road support is evaluated separately against collision.

| Reference grid | Baseline | Revised |
|---|---:|---:|
| Dry samples, km² | 54.050 | 50.974 |
| Highest grid point, m | 151.69 | 131.69 |
| Land tiles, 240 m | 1,067 | 1,031 |
| Tiles with 3.75 m near geometry | 0 | 70 |
| Land / sea grid edge crossings | 9,486 | 13,002 |
| p95 absolute intertidal shelf error at surveyed vertices, m | 0.432157 | 0.000469 |
| Dry cells reaching the sea by strict downhill flow | 4.61% | 6.90% |
| Largest contributing area, km² | 0.0500 | 0.0573 |
| Spatial stand batches | 5,504 | 6,588 |

The pre-pass edge survey found land cropped at the limits of the height raster. The last pass recesses exposed banks along weaker folded beds and brings the perimeter below sea level. This changes about 3.08 km² of dry grid coverage overall. The footprint change warrants design review for off-road play. The coarse grade, wet station counts and minimum bed separation on the eight deck paths are in the two JSON files. All 18 height pins remain covered. The shore statistic is sampled within 1.35 m vertically of the waterline. It does not measure wave height or guarantee pixel alignment of every foam crest.

The offline pass uses three cycles of contributing-area incision, downslope soil transfer, talus creep, bounded local pit filling and sediment deposition. It preserves steep rocky slopes and retains closed basins. D8 flow stops at flats and sinks. The low percentage reaching sea is a real remaining limitation of this compressed regional heightfield. Drainage here describes potential paths on the terrain alone. It excludes engineered pipe flow and does not establish perennial rivers.

| Settlement | Anchor X, Z | Terrain in 600 m square, m | Nearest wet / dry edge, m | Site interpretation |
|---|---|---:|---:|---|
| Morrow Bay | 0, 0 | −3.80 to 50.73 | 244 | City foundation, rocky approach islands and developed quay |
| Ironhaven | 3400, 300 | −0.83 to 40.79 | 516 | Freight grading, industrial apron and recessed eastern bank |
| Redwood Heights | −500, −3200 | −0.81 to 104.00 | 863 | Conifer ridges, fallen wood and fern pockets |
| Saltmere | 200, 3700 | −2.78 to 85.00 | 105 | Silt, sedge stands and the existing pair of tidal channels |
| Silica Valley | 2500, 6300 | −0.82 to 85.00 | 924 | Drier alluvial slopes and open oak clusters |
| Ashford | 4000, −1800 | −0.82 to 91.00 | 919 | Mixed woodland, foothills and wetter drainage folds |
| Delta Junction | 6800, −800 | −2.61 to 85.00 | 320 | Low freight terrace and eastern inlet. The survey has no river through the town |

## Asset and runtime decisions

- The [Blender source](../../../tools/art/author_cascadia_range.py) produces six original UV-mapped meshes. The [kit manifest](../../../assets/models/cascadia/range/SOURCE.json) records dimensions, finishes, triangle counts, coverage and normal bakes, and output hashes. Base mesh dimensions include 36.27 m and 22.27 m conifers, 1.75 m sedges, a 5.73 m windthrow, 14.14 m layered bedding and a 1.79 m drainage outlet. The 512 px needle coverage and 1024 px fracture normals are original offline bakes. Mesh simplification uses the committed Godot import settings.
- The [habitat manifest](../../../assets/models/cascadia/SOURCE.json) identifies the creators, source files and SHA-256 checksums. Four new [Poly Haven CC0](https://polyhaven.com/license) sets provide forest ground, mud, sand and brown bark. The existing grass, trail and rock materials remain in service. The fern comes from the repository's Poly Haven fern_02 asset. Oak uses the existing botanical bank. No runtime download or new audio event is required.
- Terrain uses slope-weighted triplanar rock, rotated near samples, mapped roughness and normals, litter, beach and sediment weights, moss tint, tidal wetting and the existing rain film. The weather and sky remain owned by the game. The statewide water shader samples four half-float bed elevations on the same diagonal as the terrain. Subdivision fades out near water and deck footprints. Shelf values outside the raster are optical fallback only.
- The MBR3 payload contains the bed and ecological fields, tile records and spatial batches. Height edges use the same snapped elevations and slope bytes. Fine edge midpoints are linear. The near geometry morphs toward the coarse triangles at 150–380 m with a coarse mesh index LOD. Contact geometry stays resident at its native resolution. Detail is concentrated near sites and selected corridor sections. Bounded visibility ranges run from 83 m for ferns to 505 m for cypress. The game makes no placement decisions per frame.
- The original bridge geometry, steelwork, towers and bank supports remain in use. The gravel shoulder material, roadside swales, fill, outlets and bed shaping are visual or terrain changes. There is no new engineered culvert network or bridge redesign. The visual kit adds no blockers on the drivable surface.

## Native measurements

Windows, Godot 4.8 stable, Forward+/Vulkan, RTX 3060, 1920 × 1080, internal scale 1.0, VSync disabled. Each trace uses a separate fresh profile, the same starter car, game camera, fixed 60 Hz physics, paused game clock and uninterrupted drive to the freight gate. No PNG readbacks during timing. CPU and GPU values are Godot viewport render durations. Intervals are measured between process frames, not physical display scanouts. RAM is sampled working set at approximately 500 ms intervals. Video memory is the Godot renderer's reported usage, excluding other applications. Ready time starts at script initialization and ends when Assembly is available.

| Drive | Frames | p50 / p95 / p99 / max interval, ms | CPU p95, ms | GPU p95, ms | Peak RAM / video, MiB | Ready, s |
|---|---:|---|---:|---:|---|---:|
| [Baseline](before/metrics.json) | 8,437 | 9.870 / 28.307 / 37.634 / 101.382 | 4.208 | 7.923 | 2205.70 / 1634.89 | 24.19 |
| [Material stage](material/metrics.json) | 11,620 | 5.260 / 13.530 / 45.815 / 135.910 | 3.057 | 6.972 | 2302.82 / 1670.89 | 24.65 |
| [Final landscape](after/metrics.json) | 13,103 | 5.243 / 13.065 / 15.633 / 42.404 | 3.174 | 7.424 | 2238.31 / 1724.74 | 21.55 |

There were **85 intervals above 16.67 ms**, one above 33.33 ms and none above 50 ms in the final trace. Ironhaven's last segment reached **18.196 ms at p99**. Final p95 draw calls rose from 1,363 to 1,378 and p95 rendered primitives rose from 1.029 M to 1.171 M. Morrow's arrival view reached 6,922 draws, considerably above the driving samples. The main draw pipeline counter did not increase during the timed crossing. Other pipeline stages and OS stalls are possible.

The material stage's worse tail and the difference between the two main runs preclude attributing a speedup to the art changes. The 16.67 ms budget remains a test target. This is one timed route on a shared workstation. Keep terrain and collision resident for this footprint. Predictive loading, impostors and bounded collision residency would require a separate travel and hitch test. A time series is included for each stage in `profile.csv` and `drive-ram.csv`. Percentile arrays use p50, p95, p99, maximum. Late counts use 60 Hz, 30 Hz and 50 ms thresholds.

The baseline and final audits both covered 42 ordered routes, 16 directed connections, 22,244 wheel rays, 11,122 car envelopes, 432 turn samples, three spans, four towers, 1,197 wet samples and 396 clearances. The final test compared 62,373 shared height and normal samples and checked 3,088 terrain ray hits with zero holes. The maximum terrain discrepancy was 0.85 mm. All 180,178 live instance bounds crossed the allowed anchor-height band. Bounds are conservative and cannot certify contact along every rock edge or branch. The 4,492 baked origins over a metre below the coarse reference include embedded rocks. The Vulkan check uses actual transformed mesh bounds at the fine bed.

The outbound car stayed supported for 5,392 of 5,392 ticks. A second process reloaded the isolated save and tested port exit and reentry. The return test steered a three-point turn and drove to Morrow with 6,711 supported ticks and 0.0241 m maximum measured lane deviation. Only this pair has a complete driven round trip. The other connections use geometry and routing audits. The packaged Windows road audit ran headlessly. A separate native Windows launch passed the existing 12-station habitat check on the RTX 3060. See [the packaged run log](windows.txt). The comparison images and video were taken from the native project renderer.

## Reproduction

Use a complete Windows checkout, PowerShell 7, Godot 4.8 stable, Python 3.11, NumPy 2.4.6, OpenCV 4.14.0 and Blender 5.3. Check free space for the import cache, separate profiles and frame sequence before starting. The baked game assets are committed. Run the source refresh only when reauthoring.

```powershell
Get-PSDrive C
$g = "$env:USERPROFILE\AppData\Local\Programs\Godot\4.8-stable\Godot_v4.8-stable_win64_console.exe"
New-Item -ItemType Directory -Force qa-output/cascadia
New-Item -ItemType File -Force qa-output/cascadia/.gdignore
& $g --headless --path . --import
& $g --headless --path . --script res://tools/qa/cascadia_survey.gd
python tools/asset_refinement/cascadia_plants.py --verify
python tools/asset_refinement/cascadia_survey.py qa-output/cascadia/terrain.json --atlas qa-output/cascadia/map.html
python tests/test_cascadia_landscape.py
& $g --headless --path . --script res://tools/qa/cascadia_revision.gd
./tools/qa/cascadia_landscape.ps1 -Run fresh -Cases views,drive,restore,audit,probe,return,film -Godot $g
python tools/qa/land_metrics.py qa-output/cascadia/fresh
ffmpeg -framerate 30 -i qa-output/cascadia/fresh/car%05d.jpg -c:v libx264 -pix_fmt yuv420p -crf 23 -an crossing.mp4
./tools/qa/cascadia.ps1 -Mode export -Run win -Godot $g
./tools/qa/cascadia.ps1 -Mode audit -Run win -Godot $g
```

The launcher expects the **console** Godot executable on Windows to capture logs. For a direct comparison, copy this directory's `stations.json` to `qa-output/cascadia/stations.json` before running the views. With an empty output tree the first run records the positions. Reuse that file across revisions and use a different run name for each drive. The local map file provides settlement jumps, zoom, coverage, drainage, grade and 60 m planting bins. The optional survey argument `--relief` accepts a saved MBR2 binary from the same graph. For a new baseline checkout, use the QA scripts and tests appropriate to that payload version. The MBR3 regression is intentionally strict. For a legacy measurement, use the same capture harness on the original Assembly checkout, omit the new instance-bound probe and leave the old road proof in place.

To rebuild the kit and relief, obtain the live survey as above and run the following in a clean authoring checkout. The source refresh uses the existing cache or downloads the four input sets and checks the pinned hashes. Reimport after changes and rerun the validation suite.

```powershell
python tools/asset_refinement/cascadia_plants.py --landscape
blender --background --factory-startup --threads 4 --python-exit-code 1 --python tools/art/author_cascadia_range.py
python tools/asset_refinement/cascadia_relief.py
& $g --headless --path . --import
```

## Native comparisons

These 1920 × 1080 JPEGs are encoded from the Godot viewport PNGs. The paired stills keep pose, clock, weather and lens fixed. The elevated survey uses an 83° lens and disables atmospheric extinction to reveal the outer edges. The other stations use 60° and the normal environment. Clouds, animated water and wind can shift phase. The [continuous gameplay clip](Morrow-to-Ironhaven.mp4) is a 720p review encode of 2,696 native 1080p frames at fixed 30 fps, silent, with standard HUD and automated controls. It is separate from the uncapped timing run.

The forest road now reads as a conifer corridor. Silica has a warmer, more open canopy and Saltmere's creek has a denser reed edge. Remaining visual issues include repeated tree crown silhouettes, bare foregrounds on some verges, angular outer boundaries in the high survey, several rounded pinned peaks, repetitive settlement approaches, the sparse west quay and a fog-heavy horizon on the bridge. Further work includes bespoke sea caves and retaining structures, more individual tree and floor species, high-poly hero sculpts, authored impostors and region-specific marine layers. The current game lighting remains in use. No claim of statewide 60 FPS or final photoreal quality is made.

| Station | Integrated baseline | Landscape candidate |
|---|---|---|
| 00 · Statewide survey | ![Baseline 00-state](before/00-state.jpg) | ![Candidate 00-state](after/00-state.jpg) |
| 01 · Morrow Bay • east approach | ![Baseline 01-morrow](before/01-morrow.jpg) | ![Candidate 01-morrow](after/01-morrow.jpg) |
| 02 · Ironhaven • freight gate | ![Baseline 02-ironhaven](before/02-ironhaven.jpg) | ![Candidate 02-ironhaven](after/02-ironhaven.jpg) |
| 03 · Redwood Heights | ![Baseline 03-redwood](before/03-redwood.jpg) | ![Candidate 03-redwood](after/03-redwood.jpg) |
| 04 · Saltmere | ![Baseline 04-saltmere](before/04-saltmere.jpg) | ![Candidate 04-saltmere](after/04-saltmere.jpg) |
| 05 · Silica Valley | ![Baseline 05-silica](before/05-silica.jpg) | ![Candidate 05-silica](after/05-silica.jpg) |
| 06 · Ashford | ![Baseline 06-ashford](before/06-ashford.jpg) | ![Candidate 06-ashford](after/06-ashford.jpg) |
| 07 · Delta Junction | ![Baseline 07-delta](before/07-delta.jpg) | ![Candidate 07-delta](after/07-delta.jpg) |
| 08 · Morrow headlands | ![Baseline 08-headland](before/08-headland.jpg) | ![Candidate 08-headland](after/08-headland.jpg) |
| 09 · Ironhaven bank | ![Baseline 09-port-bank](before/09-port-bank.jpg) | ![Candidate 09-port-bank](after/09-port-bank.jpg) |
| 10 · Redwood forest road | ![Baseline 10-forest](before/10-forest.jpg) | ![Candidate 10-forest](after/10-forest.jpg) |
| 11 · Saltmere • tidal creek | ![Baseline 11-marsh](before/11-marsh.jpg) | ![Candidate 11-marsh](after/11-marsh.jpg) |
| 12 · Silica • alluvial approach | ![Baseline 12-alluvial](before/12-alluvial.jpg) | ![Candidate 12-alluvial](after/12-alluvial.jpg) |
| 13 · Ashford foothills | ![Baseline 13-foothills](before/13-foothills.jpg) | ![Candidate 13-foothills](after/13-foothills.jpg) |
| 14 · Delta • freight approach | ![Baseline 14-freight](before/14-freight.jpg) | ![Candidate 14-freight](after/14-freight.jpg) |
| 15 · Main bay crossing | ![Baseline 15-bay-span](before/15-bay-span.jpg) | ![Candidate 15-bay-span](after/15-bay-span.jpg) |
| 16 · Northern crossing | ![Baseline 16-north-span](before/16-north-span.jpg) | ![Candidate 16-north-span](after/16-north-span.jpg) |
| 17 · Southern viaduct | ![Baseline 17-viaduct](before/17-viaduct.jpg) | ![Candidate 17-viaduct](after/17-viaduct.jpg) |
| 18 · Delta • hillside cutting | ![Baseline 18-cut](before/18-cut.jpg) | ![Candidate 18-cut](after/18-cut.jpg) |
| 19 · Redwood • morning rain | ![Baseline 19-fog](before/19-fog.jpg) | ![Candidate 19-fog](after/19-fog.jpg) |
| 20 · Ironhaven • night | ![Baseline 20-iron-night](before/20-iron-night.jpg) | ![Candidate 20-iron-night](after/20-iron-night.jpg) |
| 21 · Forest floor | ![Baseline 21-forest-floor](before/21-forest-floor.jpg) | ![Candidate 21-forest-floor](after/21-forest-floor.jpg) |
| 22 · Gravel verge | ![Baseline 22-shoulder](before/22-shoulder.jpg) | ![Candidate 22-shoulder](after/22-shoulder.jpg) |
| 23 · Saltmere • silt at eye level | ![Baseline 23-silt](before/23-silt.jpg) | ![Candidate 23-silt](after/23-silt.jpg) |
| 24 · East ridge • rock face | ![Baseline 24-face](before/24-face.jpg) | ![Candidate 24-face](after/24-face.jpg) |
| 25 · Delta • existing inlet | ![Baseline 25-estuary](before/25-estuary.jpg) | ![Candidate 25-estuary](after/25-estuary.jpg) |
| 26 · Morrow • west quay | ![Baseline 26-west-quay](before/26-west-quay.jpg) | ![Candidate 26-west-quay](after/26-west-quay.jpg) |
| 27 · East of the peninsula | ![Baseline 27-breakwater](before/27-breakwater.jpg) | ![Candidate 27-breakwater](after/27-breakwater.jpg) |

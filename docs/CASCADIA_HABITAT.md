# Cascadia • coastal habitat review

For the MBR3 terrain, current camera pairs, provenance, profiling and reproduction steps see [Cascadia landscape review](art/cascadia-landscape/README.md). The MBR2 survey and observations below are historical.

## Earlier habitat build

A local landscape pass on [Cascadia Assembly](CASCADIA_ASSEMBLY.md). Base `a3ee64de31b1dc0f761a7d03c91fdd0dfeead214`, Windows runtime `b9858b5647d3f8f2eec23923c1aa02f0161ee268`. In `qa-output/cascadia/build`, open Cascadia.exe with its PCK beside it. The eastbound start reveals the bay headlands. For timbered cuts, take the North Bridge from X −116 on the north edge. For the reed flats, head south from X 0. M opens the live atlas. Stop and press F5 to save in the car. This candidate shares the previous **Assembly** slot and restores it if present. It never selects the normal game slot.

## What changed

The city footprint, all eight road alignments, both crossings, physics controller, permanent addresses and settlement IDs remain intact. The regional projection remains provisional. Six coastal outcrops were added to the existing graph and atlas. Inland topography and tidal detail are sampled at finer resolution than the statewide map. The port yard and turning pads stay clear. Street trees reuse existing positions and trunk collision. The landscape beyond protected roadway edges is scenery. Distant vegetation and stones have no individual gameplay collision. The mesh and matching heightfield are solid ground. This is still a road test with blockout destinations, limited off-road detail and no new buildings, jobs or transit.

The relief baker uses the actual game road points, crest anchors and polygon boundaries. It grades the shoulders, cuts shallow Saltmere channels and preserves existing foundations. Terrain samples are 7.5 m apart, quantized to centimetres, shared across 240 m tile boundaries, with separate normal and coverage channels. Terrain, stone, understory and overstory are placed offline. An initial photo pass exposed a floating shelf. Each wide stone bed now checks 25 samples around its projected footprint and rejects steep or unsupported fits. The water shader reads the same seabed. No screen readback is needed for shoreline foam. The Assembly clock adjusts fog density outside town, retaining time and weather variation.

The final bake has 1,067 terrain tiles, 5,504 spatial MultiMesh groups and 170,211 instances including rocks and individual tufts. These totals describe the resident region. Godot culls groups by bounds and range. The arrays and collision stay resident. This avoids a new streaming dependency but increases launch cost and memory. The 11 fixed camera samples peaked at about 1,503 MiB reported renderer video memory against 1,408 MiB in the earlier project run. The final release photo pass spent 114 ms on decompression and material setup, 617 ms building terrain and 421 ms on models and stands in the same startup. Keep those costs separate from drive timing.

## Source and rights

[Asset manifest](../assets/models/cascadia/SOURCE.json) lists the official input files, creator credits, SHA-256 digests, derivative triangle counts and output digests. [Poly Haven publishes the downloaded assets under CC0](https://polyhaven.com/license). Texture pixels are the supplied 1K maps. Leaf coverage, material response and tint are applied in Godot. No external service is needed while playing.

| Input | Use |
| --- | --- |
| [Tree Small 02](https://polyhaven.com/a/tree_small_02), [Fir Sapling](https://polyhaven.com/a/fir_sapling) | Reduced trunk and branch geometry, crown cards sampled from source leaf positions and UV atlas, simplified needle ribbons |
| [Shrub 01](https://polyhaven.com/a/shrub_01), [Shrub 03](https://polyhaven.com/a/shrub_03), [Grass Medium 01](https://polyhaven.com/a/grass_medium_01) | Source clumps, UV-masked understory, shoulder planting and reeds |
| [Coast Land Rocks 04](https://polyhaven.com/a/coast_land_rocks_04), [Namaqualand Boulder 05](https://polyhaven.com/a/namaqualand_boulder_05) | Reduced stone beds and bank protection |
| [Aerial Grass Rock](https://polyhaven.com/a/aerial_grass_rock), [Rock Face 03](https://polyhaven.com/a/rock_face_03), [Rocky Trail](https://polyhaven.com/a/rocky_trail) | Blended albedo, OpenGL normals and packed AO/roughness/metal maps |
| [Existing project botanical bank](../assets/models/nightgrid/botanical/SOURCE.json) | Cypress, palm and city planting |

The fir is a scaled sapling and the broadleaf is a canopy proxy. The habitats are art-directed. They do not establish exact local species. Fine foliage and card transitions still need human review. Terrain may look coarse at close range. The bay span remains open water.

## Reproduce

The release build consumes the committed assets. Regeneration is optional. The tools use Python 3.11 with NumPy 2.4.6, the installed Godot 4.8 stable Windows console and release templates. Stage the asset cache in a new checkout with a private `qa-output/cascadia` directory containing a .gdignore. Run the commands in a fresh PowerShell. Give each drive and photo session an unused profile name. Review the source manifest before accepting any upstream change.

```powershell
$godot = "$env:LOCALAPPDATA\Programs\Godot\4.8-stable\Godot_v4.8-stable_win64_console.exe"
New-Item -ItemType Directory -Force qa-output/cascadia | Out-Null
New-Item -ItemType File -Force qa-output/cascadia/.gdignore | Out-Null
py -3.11 tools/asset_refinement/cascadia_plants.py --verify
# For optional model regeneration run the same script without --verify.
& $godot --headless --path . --import
& $godot --headless --path . --script res://tools/qa/cascadia_survey.gd
py -3.11 tools/asset_refinement/cascadia_relief.py
./tools/qa/cascadia.ps1 -Mode export -Godot $godot
./tools/qa/cascadia.ps1 -Mode audit -Run repeat
./tools/qa/cascadia.ps1 -Mode habitat -Run repeatphotos
./tools/qa/cascadia.ps1 -Mode time -Run repeat
./tools/qa/cascadia_stats.ps1 -File qa-output/cascadia/repeat/frames.csv
./tools/qa/cascadia.ps1 -Mode restore -Run repeat
```

The local review file is `qa-output/cascadia/review.html`. All 11 before/after pairs have exactly matching logged camera positions and time of day. The baseline ran the old game with the new camera harness via the synchronous intro bypass after the development build reported threaded preload errors. The updated images ran the actual Windows release build through the studio intro. The harness repositions the player for station photographs only. No screenshots or camera jumps enter the separate timed drive. Neither set of stills is a rendering benchmark.

The packaged physics audit checks 42 ordered intercity paths, 16 directed road links, 22,244 wheel rays, 11,122 clearance envelopes, 432 turning samples and all 18 summit probes. The headless contact probe independently passed all 16 directions with traffic scripts held still. It is distinct from driving the eastbound road in the native game.

## Final Windows checks

Local EXE and PCK, Godot 4.8 stable, Vulkan Forward+ on RTX 3060 at 1920 × 1080. No frame cap was requested. Vsync was disabled for QA. Renderer time and fixed 60 Hz gameplay remain separate. The game was launched from the released-format EXE in an isolated profile with the Dummy audio driver. Audio and manual gamepad use were not assessed.

| Frame interval in ms | Median | p95 | p99 | Max | >16.67 | >33.3 | >100 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Previous Assembly wall | 16.681 | 18.312 | 27.441 | 992.232 | 2635 | 37 | 12 |
| Habitat wall | 16.695 | 18.183 | 49.99 | 1007.245 | 2608 | 86 | 25 |
| Habitat engine | 16.666 | 16.667 | 45.783 | 146.945 | 186 | 89 | 25 |

5068 intervals in the new readback-free run. The wall trace measures differences between _process callbacks. Long stalls can exceed the delta reported by the engine. Both drives start at Horizon Gardens and stop at Ironhaven with the same clock, seed and control replay. The previous result comes from the earlier Assembly session. Single drives at different wall times, cache states and minute boundaries are not a controlled performance comparison. No 60 FPS or speedup claim. Full engine preflight, off-road navigation and sustained native drives on all other routes remain unverified.

The final drive took 94.467 seconds. The vehicle kept full condition and all 5,392 ticks were grounded. Relaunch restored the parked car at Ironhaven (3390.469, 0.839, 302.249), followed by a successful exit and re-entry. The two longest wall intervals were 1,007 ms near X 2,752 and 929 ms near X 701. The world logs recorded hitches around 02:24 and 02:25 UTC. This repeats the earlier minute-boundary pattern. The cause is unresolved and the higher p99 warrants profiling before broader rollout.

The native log, telemetry CSV and resume check are in qa-output/cascadia/release. The matching baseline and packaged photographs are in before and stills. The static road controller log is fit-lanes.log. The stock botanical bank, coastal perimeter, atomic save, Quay Shift default and optional canopy/culling checks passed.

EXE SHA-256 `582330ed96d4981bc408e6db5cf2c46033c5e46c43254f229a6ab1ee1711f9eb`

PCK SHA-256 `8f529eda422c68f4341f98379f5e5c2f99e8b4d15e4226a7b8caa2aa4095356e`

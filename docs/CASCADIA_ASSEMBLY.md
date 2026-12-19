# Cascadia Assembly • local drive test

## Unified Windows playtest

Extract the entire ZIP and run **NightGrid-Afterhours.exe** beside its matching PCK. Choose **New Game** and **Begin Chapter One**. Follow the Synaxis opening into Morrow Bay. North Slip, city activities, the street fleet and all eight intercity roads share this campaign. Drive east for Ironhaven, north for Redwood Heights or south for Saltmere. **M** opens the live atlas. **Shift+M** opens the local map. **F1** locates the seven street fleet models. Regional arrivals are early playtest areas with limited local services.

Save at Lantern Court in town. Outside Morrow Bay, stop on solid pavement with no police attention or active vehicle job and press **F5** while driving. **Continue** and **F9** use the same `%APPDATA%\NightGrid\CascadiaWorld\saves\afterhours_slot_1.json`. Earlier standalone profiles stay untouched. Old Assembly drives are separate developer snapshots and cannot supply campaign progress.

To build from a clean Godot 4.8 checkout, import resources, then run `./tools/qa/cascadia.ps1 -Mode export -BuildFolder unified -Godot <godot-console>`. The Windows workflow uses the same Cascadia World preset and raw graph input. From source, use `-- --connected-campaign`. The earlier Assembly harness remains available for isolated developer comparisons. Run the unified package with `-Mode audit`, then `-Mode story` with a fresh run name. Use `-Mode capture` and `-Mode restore` with the same new run name to verify the crossing and campaign persistence. The route test sets up a post-opening fixture in an isolated QA profile. Normal gameplay uses the original prologue.

## Standalone regional preview

Open **Cascadia.exe** with **Cascadia.pck** in the same folder. This Windows x86-64 export boots through the studio ident, then seats you in a car in Horizon Gardens, Morrow Bay. Allow time on first boot for shaders and the world to load. Drive east across the junction onto the signed Bay Crossing. Follow the gentle right then left curve to Ironhaven. Slow down after the last tower. At the freight yard, turn left for Ashford, right for Silica Valley, or head straight for Delta Junction.

- W/S accelerate and reverse, A/D steer, Space brakes. Use the right trigger, left trigger, left stick and B on controller. E exits or enters when stopped.
- M or controller View toggles the live statewide atlas. Left/right arrow keys select a destination. The road highlight starts at the nearest town and uses corridor length, excluding travel inside towns. Distances in the list are direct. Brake first, as simulation continues. Shift+M opens the existing local map when the atlas is closed.
- Stop on pavement and press F5 **in the vehicle**. Wait for the confirmation. The next launch restores that drive. F9 reloads. Use F6 and confirm a new game to return to Morrow Bay. Saving again replaces only the Assembly slot.

The standalone preset has its own user directory under `%APPDATA%\NightGrid\CascadiaAssembly` and a revision-checked `saves/cascadia_assembly_01.json`. Retail slot paths, title and campaign remain available in the stock preset. This is a local test. No release, migration or G3 sign-off is implied.

## One geography

The available [live V3 survey](https://github.com/ProhibitedTV/NightGrid-Afterhours/tree/city/v3-live-anchor-survey) covers Morrow Bay. I found no independent statewide V3 survey with engine coordinates in the checkout or accessible branch list. [Regional concept](../tools/asset_refinement/regional_concept.json) is the existing seven-place regional source, explicitly schematic. This experiment uses its names, positions, modes, and eight bidirectional roads. One schematic kilometre becomes 1,000 metres, +X east and +Z south. This calibration, the new shore outlines, control tangents, elevations, and the landing geometry are provisional. No additional region or alternate city plan has been introduced.

The exporter copies that single source out of the ignored tool directory into the PCK. [Graph](../scripts/cascadia_graph.gd) derives site anchors, shoreline polygons, Dijkstra costs and five-metre nominal stationing from it. Increment the cs1 prefix if projection or road geometry changes. The route mesh, collision, radar, drive atlas and tests share the point arrays. The legacy city graph handles local routing. Regional path selection ends at each city approach. It does not compute turn-by-turn instructions inside Morrow Bay or track temporary street closures.

The three city mouths are X +245 at Z 0, Z −245 at X −116 and Z +245 at X 0. The city collider sits at −0.080 m below its photographic overlay. The first station starts at −0.081 m to avoid trapping a moving car on an exposed lip. Recessed joint strips back the station seams. New landings have 52 m square paved aprons and 11.6 m deck mouths. Signed crossings, paired cable stays, guardrails, expansion strips and lights share the quay kit. Collision is built from rendered triangles. Keep Tideway optional with `--tideway-pilot`, `--quay-cull` and `--quay-canopy`. Its two north mouths remain separate.

| Two-way road | Length between apron edges | Role |
| --- | ---: | --- |
| Morrow Bay ↔ Ironhaven | 3.148 km | Bay Crossing, port showcase |
| Morrow Bay ↔ Redwood Heights | 2.960 km | North Bridge |
| Morrow Bay ↔ Saltmere | 3.436 km | Peninsula |
| Saltmere ↔ Silica Valley | 3.652 km | South peninsula |
| Ironhaven ↔ Ashford | 2.152 km | East shore |
| Ironhaven ↔ Silica Valley | 6.030 km | East shore |
| Ashford ↔ Delta Junction | 2.961 km | Inland road |
| Ironhaven ↔ Delta Junction | 3.880 km | Freight road |

All eight road links have physical geometry. Six destinations are signed blockouts with turnaround space. Ironhaven adds the port arrival, industrial frontage and crane decks. Other hubs have sparse landmark treatments. Ferries, intercity rail, regional traffic, delivery jobs, interiors and full settlement street networks are planned. The road batches are spatially separated, but the whole collision network and its scenery are resident. This small test does not qualify regional streaming or a memory plateau. Port props beyond closed parapets are scenic. Hills and coastline are coarse. No off-road, marine, pedestrian, accessibility or full campaign qualification.

Original source geometry uses the existing Tideway strips, harbor water shader, project botanical bank, harbor crane, Crane & Gear glTF with its existing scanned CC0 materials, and city asphalt. No third-party downloads. The normal Windows export and stock saves do not opt into the assembly.

## Reproduce

Run from the repository root in a new PowerShell process, with Godot 4.8 stable and its Windows templates. Use a fresh Run name for each timed or photo pass. Restore must reuse its completed run. The EXE harness redirects its own profile to the private QA directory. Godot editor import and export use the installed editor templates. Close the shell after running these commands to drop its temporary environment.

```powershell
$godot = "$env:LOCALAPPDATA\Programs\Godot\4.8-stable\Godot_v4.8-stable_win64_console.exe"
& $godot --headless --path . --import
./tools/qa/cascadia.ps1 -Mode export -Godot $godot
./tools/qa/cascadia.ps1 -Mode audit -Run newdrive
./tools/qa/cascadia.ps1 -Mode time -Run newdrive
./tools/qa/cascadia_stats.ps1 -File qa-output/cascadia/newdrive/frames.csv
./tools/qa/cascadia.ps1 -Mode restore -Run newdrive
./tools/qa/cascadia.ps1 -Mode capture -Run newphotos
```

The QA environment requires both a private profile path and an explicit environment marker. The release EXE needs no player switches. The harness drives from the public entry scene using steering, throttle and handbrake actions. M and F5 use key events. Timings begin after 45 physics ticks at the starting car and stop before save. Timing uses --disable-vsync and no synthetic frame cap, readbacks or screenshot work. A cluster near 16.67 ms in the trace does not establish that the display driver was uncapped. The photo pass separately saves viewport PNGs. The harness uses the Dummy audio driver and leaves system mute alone. It does not validate sound. Standalone controller interaction still needs human review.

The route test below runs independently of the Windows export. Use a new shell and keep it separate from native timing.

```powershell
$godot = "$env:LOCALAPPDATA\Programs\Godot\4.8-stable\Godot_v4.8-stable_win64_console.exe"
$env:APPDATA = Join-Path (Get-Location) 'qa-output/cascadia/lanes'
$env:LOCALAPPDATA = Join-Path (Get-Location) 'qa-output/cascadia/lanes-local'
New-Item -ItemType Directory -Force -Path $env:APPDATA,$env:LOCALAPPDATA | Out-Null
& $godot --headless --fixed-fps 60 --path . --script res://tools/qa/cascadia_lanes.gd -- --cascadia-assembly
```

## Test boundaries and findings

- Fetched base `98a29b1196475b23f4d9b39f65429db403ffd774`. Warehouse `31fec479` was replayed as `ffbc451e`. The port through `eea79dd0` has an identical tree to `0c94415f`. Work stayed local on `codex/cascadia-assembly`.
- Assembly implementation `885d0c2f`. Intermediate contact experiment `f40ff54a`. Final runtime and export `76d1cd13f575dcd496cc7457907450a7f0e5ef50`. Content key `cs1-34899accbbe6`. The baked-in generic development banner does not identify the local revision. Use the executable and pack hashes in the build folder. Default Godot 4.8 import output and automatically extracted textures remain local.
- The packaged audit found 42 ordered intercity paths and 16 direct road directions. It samples 22,244 support rays across four wheel paths, 11,122 oriented clearance volumes of 2.35 × 2.10 × 5.8 m, six 12 m radius turning circles with 72 samples each, and 12 terrain crests. Zero misses. Maximum sampled grade 4.87%, largest support-height discrepancy 23.03 mm at a recessed joint. The tests do not certify every point between samples, all vehicle types or complex maneuvers.
- The moving test caught a real crest/joint problem that stationary rays missed. On the original 1 mm recovery margin only 6/16 directions passed and some deck contacts produced implausible horizontal normals. Convex and overlapping slab experiments also failed. Retained triangle collision, including the solid rails. The 18 mm recovery experiment passed the 16 lane starts but a full native replay from X 211 hit a seam and lost 18 condition. That candidate was rejected. The final Assembly car factory gives the chassis 16 cm sill clearance, uses four rounded contact patches within its footprint and a 6 mm recovery margin. The probes approximate tire contact without modeling suspension travel. The exterior envelope above the sill, impact response, steering and speed logic are unchanged. The controller probe passed 16/16 with 100 condition, no off-floor samples after the settling period and worst lateral deviation under 0.066 m. A second headless run from the actual player spawn passed in 5,392 fixed steps, then saved, restored, exited and re-entered.
- The lane probe starts each direction separately 7 m before the modeled run, holds other scripts including traffic still, and calls the actual car controller in groups of 32 fixed steps between scene updates. It checks through 6 m past each mouth. This isolates chassis contact. It supplies no live gameplay timing and does not drive between the three different Morrow Bay exits. Only Morrow Bay eastbound to Ironhaven has an end-to-end native drive here.
- Focused regression passes included the unmodified stock 36 road closures and two water surfaces, atomic and canonical v2 save boot, Tideway fleet reuse and stock/opt-in Quay Shift. The Crane & Gear test saw 6,228 vertices, six material surfaces, three photo PBR surfaces, no extra collider or light and retained the West Docks placement through streaming. These are focused checks only. Shipping qualification and the full regression suite remain open.

## Windows evidence • 17 December 2026

The local evidence root is `qa-output/cascadia/`. Open `review.html` for the full-size stills, timeline, and links. The build lives in `build/` with SHA256SUMS. Runtime metadata in the log is the engine's generic development label.

| File | SHA-256 |
| --- | --- |
| Cascadia.exe | `582330ed96d4981bc408e6db5cf2c46033c5e46c43254f229a6ab1ee1711f9eb` |
| Cascadia.pck | `911bdfdb050a399652d06e0c10fe4f4e01b9c15461bfe101a85607d08a616120` |

Windows Godot 4.8 stable 6b1d9928d, Forward+ Vulkan 1.4.357 on Anubis RTX 3060 at 1920 × 1080. Fixed 60 Hz physics. The timed drive started at (211, 0.745, 2.25), traveled at up to 130 km/h, then braked to (3390.462, 0.839, 302.249). In 92.285 seconds all 5,392 simulation ticks reported ground contact. Condition stayed at 100. Maximum sampled lane offset error was 0.014 m. The statewide marker's sampled projection/inverse error was below 0.001 m. This verifies coordinate math, without implying subpixel display precision. Relaunch loaded the same occupied car and coordinates. Exit and re-entry passed. Inputs are scripted through normal driving actions. No steering or engine speed override, actor repositioning during travel, or direct teleport to the destination.

| Interval, ms | Median | p95 | p99 | Worst | >16.67 | >33.3 | >50 | >100 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Wall | 16.681 | 18.312 | 27.441 | 992.232 | 2635 | 37 | 22 | 12 |
| Engine | 16.666 | 16.667 | 26.190 | 147.712 | 129 | 33 | 21 | 12 |

All 5,237 intervals are retained, using nearest-rank percentiles. Wall time comes from consecutive Time.get_ticks_usec readings in _process. Engine time is the callback delta. Both are CPU-side observations. No GPU duration or present latency attribution. This is one drive in a fresh profile with OS and driver caches uncontrolled. No repeated warm performance guarantee. The 60 FPS gate remains open.

The first build stage in the playtest logger peaked at 807 ms during startup. That work precedes the timed drive. The later severe hitch windows coincide with 23:46:00–06 UTC and 23:47:00 UTC at different locations. The worst interval ended near X 704. In the earlier 885d0c2f drive the second group was near X 2710, with a 946 ms interval. A zero synchronous chunk-build delta at sampled hitches cannot rule out queued uploads, rendering, system contention or driver stalls. Next isolate with a time-shifted drive and simultaneous CPU scheduling and GPU submission traces. No minute-boundary fix is claimed.

- `road/audit.log`, `wheel.log` and `wheel-drive.log` cover packaged queries, static independent lane probes and the headless start-to-port drive.
- `road/time.log`, `road/frames.csv` and `road/timing.json` cover the exported drive. `road/restore.log` covers the second process. Its two PNGs show the restored car and the player on foot.
- `stills/` contains the independent fresh-profile chase-camera and atlas captures with positions in `capture.log`. Screenshots are raw viewport outputs. The atlas is live, so crossing and midspan frames show different positions. The stock gallery was left alone.

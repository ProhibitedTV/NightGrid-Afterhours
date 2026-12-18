# Cascadia motor pool

This page covers the earlier Assembly review. For the current Windows campaign, see [Morrow Bay street fleet](CAMPAIGN_FLEET.md). The campaign directory routes to parked cars. The exchange mechanic described below remains exclusive to Assembly.

The Assembly build opens in the usual Morrow Bay starter. Stop on clear pavement and press **F1** or click the **right stick**. Use up/down to choose and left/right to turn the preview. **Enter / A** exchanges cars, **Esc / B** cancels, **G / X** recalls the starter. Exit and enter on foot with **E / Y**. F5 saves while stopped.

The loaners are physical cars parked along the north edge of the Ironhaven apron. Each exchange leaves the current car in the selected vehicle’s former spot. A swap requires support and clearance at both ends, stopped vehicles in working condition, no heat and no active vehicle job. The showroom pauses the simulation. Its separately lit viewport only exists while browsing.

| Loaner | Character | Mass in kg | Speed limit in km/h | Speed after two seconds in km/h |
| --- | --- | ---: | ---: | ---: |
| Kite RS | Short-wheelbase urban hatch | 1035 | 169 | 41 |
| Vesper V2 | Open two-seater | 1320 | 216 | 58 |
| Cinder R9 | Low, wide supercar | 1460 | 284 | 96 |
| Regent LX | Long executive saloon | 1890 | 230 | 48 |
| Kestrel S6 | Upright service wagon | 1740 | 173 | 38 |
| Tor T4 | Pickup with open load bed | 2240 | 184 | 36 |
| Relay C8 | High-roof delivery van | 2450 | 140 | 26 |

Speed limits are model parameters. The last column comes from a standing start at full throttle for 120 fixed ticks at 60 Hz on the Morrow Bay departure lane. No claims about real-world specifications. Brake measurements in the log start from different speeds.

## Driver series 03

The Windows review lives in `qa-output/cascadia/driver/`. Run **Play Motor Pool.cmd** to keep the new profile beside that build. Select a loaner with **F1 → Up/Down → Enter**, then use **V** or **D-pad left** to switch between chase and driver views. Look with the mouse or right stick. The starter keeps its own camera. In rain, the wipers start automatically.

### What changes on the road

- Seven original cabin kits use individual eye, header and windscreen stations. The Vesper keeps the open cockpit, the Cinder has a low eyeline and 300 km/h scale, and the Kestrel keeps a high service body and its own driving position. The van has a raised forward mirror arm. The steering wheel follows the actual front knuckles. In first person the rider mesh is hidden to keep the lens clear. It returns in chase and on exit.
- Dual instruments and a console screen read vehicle speed, simulated RPM, forward gear, neutral or reverse, time, braking, lights and surface film. Static dial art and number glyphs come from two shared atlases. The needles and digits use shader parameters, without per-frame texture uploads. The steering wheel switches, vents and console buttons are physical trim. They have no independent input actions.
- The driver-side mirror uses one 320 × 164 viewport, capped at 15 refresh requests per second and 126 m of rear visibility. It is released outside the driver view. The passenger mirror uses environment reflections. This is a bounded rear camera with a fixed aim. It can lag or miss an object, especially at the edge of the glass. The paired blades respond to the existing road film. A local windshield mask attenuates the rain normal in the swept arcs.
- The Kite has a honeycomb intake, the Regent has individually formed grille vanes, and the two commercial bodies have louvres and fitted inner door returns. The S6 nose and tail now meet the flank stations. The front housings have twin projector barrels and separate light guides. The change preserves existing light and indicator control paths.
- Original authoring in `tools/art/author_driver_cabins.py` uses Python 3.11, Pillow and the repository's DejaVu Sans Condensed Bold under `assets/art/synaxis/DejaVu-LICENSE.txt`. GLBs, texture hashes, units and source are in `assets/models/nightgrid/driver/source.json`. The validator checks imports, hashes, named driver sockets, mipmaps and a 19,000 triangle limit per kit. Actual kits total 12,324–18,332 triangles before the second blade instance. The visible driver meshes use Godot import LODs. The existing Blender Vesper body stays intact.

### Windows evidence

Runtime `1791fad4090efc592d8c4edc8e3668431cadb6d2` on `codex/cascadia-motorpool`, based on `65b94dc0889507e3136cfe153c50d4b18e6069aa`. Godot 4.8 stable 6b1d9928d on RTX 3060, Forward+ / Vulkan. The double-click launcher passed a bounded QA boot in a 1920 × 1061 window. Captures and timed runs used 1920 × 1080 fullscreen, vsync disabled, 60 Hz physics, a separate profile per scenario and Dummy audio. The launcher leaves system audio settings alone.

- `qa-output/cascadia/driver-final/index.html` is a local viewer with 51 new viewport PNGs. The old exterior comparisons are from `coach-gallery`. Older interior images in `cabin-baseline` are **diagnostic probes** into revision 02 geometry at the same departure position and time, FOV 67°, pitch −0.224 rad, seat offset (0, 2.26, −0.19) m. The new views use the playable eye positions, FOV 67°, pitch −0.25 rad. These do not have identical offsets. The exterior views use the same review cameras as revision 02. The extra moving van capture shows the gauges and rain response under acceleration. Capture uses viewport readback after four post-draw signals, exclusively outside timing runs.
- Project preflight, Godot import, geometry validation, 32 Python vehicle tests and four focused Godot smoke cases passed. The exported proving run exercised all seven loaners, camera switch, rider restoration on foot, grounded exit, re-entry, two-second acceleration, readout tolerance of 2 km/h, braking, reverse indication and loan save. Recall restored the Relay and returned the starter. The network audit reported zero failures across 42 directed settlement pairs, 22,244 road rays, 11,122 clearance samples and 432 apron samples. These are sampled tests. The QA harness injects key and controller events. Physical controller testing, the full unrelated regression suite and all possible door and camera collisions remain open.
- The new captures still show shared dashboard architecture, especially across the service models. Hand placement, unique door cards, more natural glass shading and richer bumper transitions need further work. First-person arms are absent. These are local Assembly loaners and do not change the campaign or traffic roster.

### Driver and chase replay

Both runs use the Kite RS in the exported Windows game on the Morrow Bay to Ironhaven road. The harness sends steering, throttle and brake actions with a cruise request of 32 m/s. The driver view runs first. The camera, frustum and rear viewport change together, so the difference cannot isolate mirror cost. Timing uses wall intervals between consecutive game process callbacks with nearest-rank percentiles. It excludes startup, the first callback, captures and save work. No lag samples are trimmed.

| Wall intervals in ms | Samples | Median | p95 | p99 | Max | >16.67 | >33.3 | >50 | >100 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Driver 03 | 5,983 | 16.697 | 19.328 | 42.703 | 1,054.840 | 3,063 | 84 | 50 | 24 |
| Chase 03 | 6,106 | 16.677 | 19.222 | 33.095 | 887.622 | 3,068 | 61 | 28 | 12 |
| Chase 02 | 6,140 | 16.671 | 17.966 | 25.199 | 1,065.374 | 3,075 | 45 | 28 | 12 |

Driver and chase reached the same endpoint with all 6,299 ticks grounded, 100 condition and 0.0692 m or less lateral error. Both saved the Kite. Wall durations were 110.737 and 107.529 seconds respectively. The driver run logged 1,263 rear update requests including staging. Engine deltas were 16.667 / 16.667 / 40.000 / 150.000 ms in driver view and 16.667 / 16.667 / 32.803 / 145.357 ms in chase, in median / p95 / p99 / worst order. The engine delta understates the longest wall intervals. Still-frame exterior video memory counters ranged from 1,614,052,544 to 1,614,767,136 bytes. Peak GPU memory and per-car allocation remain unmeasured.

The 60 FPS target is unmet. Chase p95 and p99 rose from revision 02 in this sample. Driver view had 39 intervals over 33.3 ms near departure and 45 on the span. Chase had 10 and 51. Neither had any in the final port section. The two biggest driver intervals occurred 59.824 seconds apart near X 348 and 2,156. The chase maximum fell near X 1,839. A periodic cause is plausible. These samples do not establish GPU, process or streaming attribution. Next compare the same eye camera with the rear viewport disabled and enabled in alternating order, with process and GPU timing. The local gallery links a chart of five-metre peak intervals and the raw CSVs.

Run names under `qa-output/cascadia/` are `driver-verify` for proving and recall, `driver-audit` for sampled clearance, `driver-final` for fleet captures, and `driver-cockpit` and `driver-road` for CSV, log and timing JSON. Local reports and images are kept separately from the game ZIP.

## Coachwork revision 02 · earlier review

This pass revises the original motor pool in local commit bd6e9759. The first pass timings further below are retained as a baseline. The separate Windows output under qa-output/cascadia/coachwork preserves the earlier playtest. Run **Play Motor Pool.cmd** from that folder. Stop in the starter, press F1, then choose a car using up/down and Enter.

### Bodywork and material changes

- The Kite, Regent, Relay and Tor share a function that wraps the front and rear surfaces, lenses and trim around their own station profiles. It bends the normals with the inverse transpose of the local deformation. The workshop now rejects folded panels. Revised side sections, wheel opening returns and lower sills give the fenders more depth. The doors carry their window trim and side graphic.
- The Vesper's Blender source now presses the front and rear returns, recesses the undertray and forms a pair of rear fairings. The angular turbine spokes and smaller brake rotors replace the old straight beams. Batch joining takes place after saving the editable master so the louver, wheel and running light pieces stay editable. The roof remains stowed.
- The S6 has a liftgate surround, a wiper, arch trim, load basket and Grid Service signwriting. Its clearance envelope increases by 80 mm for the rack. The Cinder keeps its separate scissor-door geometry, with low splitter, hood details, wing endplates and lit running guides. Each model has its own fitted registration carrier and plate.
- Paint adds angle-dependent tint, grime along the sills and local-space ink. The thin graphics and registrations use mipmapped BPTC textures. The printed markings use the repository's DejaVu Sans Condensed Bold with its existing license at assets/art/synaxis/DejaVu-LICENSE.txt. All graphics and trim are original NightGrid work. No third-party vehicle models, commercial logos, audio changes or new gameplay IDs were added.
- The imported cars now use existing suspension hits to place a soft underbody contact patch, with support checks and parked pose reuse. Headlights retain two road lights per occupied car. The lamps in the Vesper are recessed, so the road light cones start past the front skin. Wet views wait for the normal rain ramp and check the 0.74 film and both beams. This verifies light state and wetness, without certifying physically measured photometry.
- The four lofted bodies went from 153,608 to 135,568 triangles together. The Vesper changed from 29,950 to 31,774 triangles. The separate shared file contains 13,000 triangles of hardware across all seven cars. These are file counts, independent of visibility, LODs and repeated instances.

### Reproduction

Run the source generation steps below with Python 3.11, Pillow and Blender 5.3. The finish generator writes the trim and livery manifest. Preserve the included .import settings. Run the importer and validate_motor_pool.py again. The final validator also checks trim nodes, artwork hashes and mipmap settings. The local Vesper master is in qa-output/cascadia/vesper2.

Use the same PowerShell replay commands below with `-BuildFolder coachwork` and unused run names. Copy Play Motor Pool.cmd to coachwork after export. On this machine the evidence folders under qa-output/cascadia are coach-gallery for the 29 images and native log, coach-verify for proving and recall, coach-audit for road clearance and coach-drive for frame data. The front and dusk rear views match the previous camera settings. Raising the S6 clearance moves the camera aim point by 38 mm. The additional night and wet views have no baseline. These are real in-game QA views with a separate review camera.

### Open art work

The cars still share dashboard and cabin conventions. Close inspection shows simplified glass edges, lighting housings and lower bumpers, particularly on the service vehicles. The supplemental hardware is attached to the sprung shell and does not independently crumple. The fixed cameras cannot rule out clipping in motion or every door sweep. This remains a playable art review with the normal campaign and traffic roster unchanged.

### Matched driving check

Both release builds used the fixed Kite RS input harness, the same Morrow Bay to Ironhaven route, Windows Forward+ Vulkan on the RTX 3060 at 1920 × 1080, and 60 Hz physics. The capture runs are separate. Each timed drive arrived on tick 6,299 with condition 100 and all ticks grounded.

| Wall intervals (ms) | Samples | Median | p95 | p99 | Max | >16.67 | >33.3 | >100 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Original | 5,974 | 16.678 | 19.275 | 44.679 | 1,007.461 | 3,009 | 87 | 26 |
| Coachwork | 6,140 | 16.671 | 17.966 | 25.199 | 1,065.374 | 3,075 | 45 | 12 |

The revised drive took 107.65 s. Its engine deltas were 16.667 / 16.667 / 25.000 / 147.651 ms for median / p95 / p99 / max. The worst wall interval was at 52.747 s near x=1738 m on the span. All 45 intervals over 33.3 ms occurred on the span. A single pair cannot separate GPU cost from run-to-run variation, cache state or external stalls. The longest stall was worse and sustained 60 FPS is unverified.

## Integration

- The campaign retains its twelve indexed cars and title/parking definitions. Assembly extends that list with seven separate loan IDs. Its optional motor_pool dictionary stores transforms, condition and damage by family. A loan puts -1 in occupied_car and carries its identity in driving_loan. Old Assembly snapshots without either field still work. Staging all restored transforms before collision recovery prevents a parked car from being ejected by another member of a saved permutation.
- Loaners use a speed-sensitive single-track steering model, tire grip limits, power taper, condition, surface film, brake demand, rack motion and mass-dependent yaw response. They retain CharacterBody3D and the existing contact/damage path. Wheel phase follows real displacement. Cosmetic ray springs and load transfer leave physics and camera transforms independent. The R9 keeps its own scissor-door rig, instruments, ground lights and suspension.
- This is a player loan fleet. Traffic, progression, the base starter, garages, freight eligibility and other campaign systems are unchanged. There is no purchase flow for test cars. All seven Assembly loans support driver view. The regular Cinder keeps its existing camera. The roadster roof stays down. Handling is assisted, without a full tire-force model or independently simulated wheel bodies. No mechanical gearboxes, unique engine recordings or soft-body collision simulation are implied.
- Further work includes richer upholstery, reflected-ground integration, door sweep on uneven curbs, lamp spill, closer steering hand placement, panel seams, more differentiated glass, city traffic LODs and visual validation on tight turns. Driver head height is checked at rest. It does not guarantee clearance throughout every animation.

## Source and rebuild

Original NightGrid designs. No third-party car body, reference-game assets or new audio imports. The utility shell and initial articulation source were recovered from the earlier local vehicle pass and adapted here. The Vesper uses the existing Blender master generator with revised bumper returns, inlet, mirrors and door internals. The other four bodies and two new rim designs are editable Python lofts with fitted sockets, generated UVs and named material channels. All use the project's paint, glazing, wetness, audio layers and wheel/brake library. Individual cars tune the shared motor layers. Godot generates mesh LODs on import.

From the repository root with Python 3.11, Blender 5.3 and Godot 4.8 Windows templates available, use the following PowerShell commands. Place a .gdignore in qa-output before generating editable masters.

```powershell
New-Item -Type Directory -Force qa-output/cascadia/vesper
New-Item -Type File -Force qa-output/.gdignore
py -3.11 tools/art/author_cascadia_fleet.py
py -3.11 tools/art/author_kestrel_utility.py
py -3.11 tools/art/author_driver_cabins.py
py -3.11 tools/art/author_fleet_finish.py
blender --background --factory-startup --python-exit-code 1 --python tools/vehicles/author_vesper_v2_blender.py -- --output-dir qa-output/cascadia/vesper --skip-preview
Copy-Item qa-output/cascadia/vesper/vesper_v2_lod0.glb assets/models/nightgrid/vesper_v2/
godot --headless --path . --import
py -3.11 tools/vehicles/validate_motor_pool.py
godot --headless --path . --script res://tools/qa/cascadia_survey.gd
py -3.11 tools/check_project.py
./tools/qa/cascadia.ps1 -BuildFolder driver -Mode export -Godot godot
Copy-Item 'tools/qa/Play Motor Pool.cmd' qa-output/cascadia/driver/
```

The Vesper source manifest pins this delivery. Verify geometry and update that digest deliberately if a Blender rebuild changes the GLB bytes. The .blend and optional LOD1 stay in the output directory. The game uses the validated LOD0 with engine import LODs.

## Replaying the build

Double-click **Play Motor Pool.cmd** beside Cascadia.exe and Cascadia.pck in a writable folder to use a local Profile. The EXE alone uses the existing Assembly profile. For unattended checks use fresh run names and reuse the proving profile only for recall.

```powershell
./tools/qa/cascadia.ps1 -BuildFolder driver -Mode proving -Run carchecks
./tools/qa/cascadia.ps1 -BuildFolder driver -Mode recall -Run carchecks
./tools/qa/cascadia.ps1 -BuildFolder driver -Mode audit -Run network
./tools/qa/cascadia.ps1 -BuildFolder driver -Mode fleet -Run newgallery
./tools/qa/cascadia.ps1 -BuildFolder driver -Mode cockpit -Run driver-seat
./tools/qa/cascadia.ps1 -BuildFolder driver -Mode road -Run hatch
./tools/qa/cascadia_stats.ps1 -File qa-output/cascadia/driver-seat/frames.csv
./tools/qa/cascadia_stats.ps1 -File qa-output/cascadia/hatch/frames.csv
```

Proving, recall and audit use the exported Windows executable headlessly with isolated saves. The first two use synthetic fixed frames for repeatability. Gallery, cockpit and road use separate native runs. Gallery uses a QA camera at the Morrow Bay departure station with the running world and HUD, 39° FOV, distances scaled by model length and clock fixed at 15.30 / 19.52 decimal hours. The showroom image is the actual in-game selector. No Blender or generated promotional images are used. Road uses the standard chase camera. Cockpit uses the driver's eye. Both use simulated ordinary inputs with a cruise request of 32 m/s, vsync disabled and no readbacks. Frame intervals exclude loading, preview, save and the first callback. No audio quality conclusion follows from tests with the Dummy driver.

## Original Windows review run at bd6e9759

Godot 4.8 stable 6b1d9928d, Windows release export, Vulkan Forward+, RTX 3060, 1920 × 1080. Runtime base 7a68378a242e5892758d3a3a3859cfcca63d5905. The new launch profile sits beside the executable. All automated runs used separate QA profiles. No driver or controller hardware was operated manually.

The 3.15 km Morrow Bay–Ironhaven link plus approaches passed with the Kite RS. From a standing start the controller requested 32 m/s cruise, braked at the port and saved. All 6,299 physics ticks had support, max route lateral error was 0.070 m rounded up, and condition remained 100. Elapsed drive time was 110.10 s. The separate network survey reported zero failures across 11,122 envelopes and 432 apron samples.

| Interval ms | Samples | p50 | p95 | p99 | Worst | >16.67 | >33.3 | >100 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Wall | 5,974 | 16.678 | 19.275 | 44.679 | 1,007.461 | 3,009 | 87 | 26 |
| Engine delta | 5,974 | 16.667 | 16.667 | 42.857 | 149.832 | 215 | 91 | 27 |

The 60 FPS gate is open. The two largest wall intervals occurred near x=626 m and x=2450 m, 60.019 s apart. The timing alone cannot attribute them to any process, driver, scene or vehicle. All 87 wall intervals above 33.3 ms were on the span. No matched pre-change performance comparison was made.

Local evidence in qa-output/cascadia includes nightdrive/frames.csv, nightdrive/timing.json, nightdrive/road.log, acceptance/proving.log, acceptance/recall.log, roadcheck/audit.log and gallery/. Project preflight, 32 Python vehicle tests, GLB verification and focused Godot hero vehicle, Cinder, legacy load and atomic save checks passed. The full unrelated regression suite and physical gamepad play remain unverified.

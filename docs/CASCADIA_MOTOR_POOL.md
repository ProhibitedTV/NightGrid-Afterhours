# Cascadia motor pool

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

## Integration

- The campaign retains its twelve indexed cars and title/parking definitions. Assembly extends that list with seven separate loan IDs. Its optional motor_pool dictionary stores transforms, condition and damage by family. A loan puts -1 in occupied_car and carries its identity in driving_loan. Old Assembly snapshots without either field still work. Staging all restored transforms before collision recovery prevents a parked car from being ejected by another member of a saved permutation.
- Loaners use a speed-sensitive single-track steering model, tire grip limits, power taper, condition, surface film, brake demand, rack motion and mass-dependent yaw response. They retain CharacterBody3D and the existing contact/damage path. Wheel phase follows real displacement. Cosmetic ray springs and load transfer leave physics and camera transforms independent. The R9 keeps its own scissor-door rig, instruments, ground lights and suspension.
- This is a player loan fleet. Traffic, progression, the base starter, garages, freight eligibility and other campaign systems are unchanged. There is no purchase flow for test cars. The Cinder retains the only detailed driver-camera mode. The roadster roof stays down. Handling is assisted, without a full tire-force model or independently simulated wheel bodies. No mechanical gearboxes, unique engine recordings or soft-body collision simulation are implied.
- Further work includes richer upholstery, reflected-ground integration, door sweep on uneven curbs, lamp spill, closer steering hand placement, panel seams, more differentiated glass, city traffic LODs and visual validation on tight turns. Driver head height is checked at rest. It does not guarantee clearance throughout every animation.

## Source and rebuild

Original NightGrid designs. No third-party car body, reference-game assets or new audio imports. The utility shell and initial articulation source were recovered from the earlier local vehicle pass and adapted here. The Vesper uses the existing Blender master generator with revised bumper returns, inlet, mirrors and door internals. The other four bodies and two new rim designs are editable Python lofts with fitted sockets, generated UVs and named material channels. All use the project's paint, glazing, wetness, audio layers and wheel/brake library. Individual cars tune the shared motor layers. Godot generates mesh LODs on import.

From the repository root with Python 3.11, Blender 5.3 and Godot 4.8 Windows templates available, use the following PowerShell commands. Place a .gdignore in qa-output before generating editable masters.

```powershell
New-Item -Type Directory -Force qa-output/cascadia/vesper
New-Item -Type File -Force qa-output/.gdignore
py -3.11 tools/art/author_cascadia_fleet.py
py -3.11 tools/art/author_kestrel_utility.py
blender --background --factory-startup --python-exit-code 1 --python tools/vehicles/author_vesper_v2_blender.py -- --output-dir qa-output/cascadia/vesper --skip-preview
Copy-Item qa-output/cascadia/vesper/vesper_v2_lod0.glb assets/models/nightgrid/vesper_v2/
godot --headless --path . --import
py -3.11 tools/vehicles/validate_motor_pool.py
godot --headless --path . --script res://tools/qa/cascadia_survey.gd
py -3.11 tools/check_project.py
./tools/qa/cascadia.ps1 -Mode export -Godot godot
Copy-Item 'tools/qa/Play Motor Pool.cmd' qa-output/cascadia/build/
```

The Vesper source manifest pins this delivery. Verify geometry and update that digest deliberately if a Blender rebuild changes the GLB bytes. The .blend and optional LOD1 stay in the output directory. The game uses the validated LOD0 with engine import LODs.

## Replaying the build

Double-click **Play Motor Pool.cmd** beside Cascadia.exe and Cascadia.pck in a writable folder to use a local Profile. The EXE alone uses the existing Assembly profile. For unattended checks use fresh run names and reuse the proving profile only for recall.

```powershell
./tools/qa/cascadia.ps1 -Mode proving -Run carchecks
./tools/qa/cascadia.ps1 -Mode recall -Run carchecks
./tools/qa/cascadia.ps1 -Mode audit -Run network
./tools/qa/cascadia.ps1 -Mode fleet -Run gallery
./tools/qa/cascadia.ps1 -Mode road -Run hatch
./tools/qa/cascadia_stats.ps1 -File qa-output/cascadia/hatch/frames.csv
```

Proving, recall and audit use the exported Windows executable headlessly with isolated saves. The first two use synthetic fixed frames for repeatability. Gallery and road use separate native runs. Gallery uses a QA camera at the Morrow Bay departure station with the running world and HUD, 39° FOV, distances scaled by model length and clock fixed at 15.30 / 19.52 decimal hours. The showroom image is the actual in-game selector. No Blender or generated promotional images are used. Road uses the standard chase camera and simulated ordinary driving inputs, a cruise request of 32 m/s, vsync disabled and no readbacks. Frame intervals exclude loading, preview, save and the first callback. No audio quality conclusion follows from tests with the Dummy driver.

## Windows review run

Godot 4.8 stable 6b1d9928d, Windows release export, Vulkan Forward+, RTX 3060, 1920 × 1080. Runtime base 7a68378a242e5892758d3a3a3859cfcca63d5905. The new launch profile sits beside the executable. All automated runs used separate QA profiles. No driver or controller hardware was operated manually.

The 3.15 km Morrow Bay–Ironhaven link plus approaches passed with the Kite RS. From a standing start the controller requested 32 m/s cruise, braked at the port and saved. All 6,299 physics ticks had support, max route lateral error was 0.070 m rounded up, and condition remained 100. Elapsed drive time was 110.10 s. The separate network survey reported zero failures across 11,122 envelopes and 432 apron samples.

| Interval ms | Samples | p50 | p95 | p99 | Worst | >16.67 | >33.3 | >100 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Wall | 5,974 | 16.678 | 19.275 | 44.679 | 1,007.461 | 3,009 | 87 | 26 |
| Engine delta | 5,974 | 16.667 | 16.667 | 42.857 | 149.832 | 215 | 91 | 27 |

The 60 FPS gate is open. The two largest wall intervals occurred near x=626 m and x=2450 m, 60.019 s apart. The timing alone cannot attribute them to any process, driver, scene or vehicle. All 87 wall intervals above 33.3 ms were on the span. No matched pre-change performance comparison was made.

Local evidence in qa-output/cascadia includes nightdrive/frames.csv, nightdrive/timing.json, nightdrive/road.log, acceptance/proving.log, acceptance/recall.log, roadcheck/audit.log and gallery/. Project preflight, 32 Python vehicle tests, GLB verification and focused Godot hero vehicle, Cinder, legacy load and atomic save checks passed. The full unrelated regression suite and physical gamepad play remain unverified.

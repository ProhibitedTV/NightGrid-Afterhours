# City shores and public rooms

Local Windows review, 18 December 2026. Runtime **a7d990717fb92729a399ad57c596a52cf58662ed** on the campaign fleet **f6b3d843**. Main ancestor **c4611947**. Godot 4.8 stable 6b1d9928d. The regional revision remains **cs1-34899accbbe6**.

## What to play

Extract both folders to a writable location. Each CMD launcher uses a separate Profile directory beside its own executable. Starting an EXE directly can use the standard settings and saves.

* Start **Cascadia/Play Cascadia.cmd** for the regional test. The starter points east toward Ironhaven. Follow the paired red pylons, watch the parapet change to steel rail at the shore, and stop short of the freight exchange. Press **E** or **Y** to step out. Walk toward Port Dispatch on the south side. Keep the north apron clear for the motor pool. The southbound highway leads to Silica Valley and its low viaduct. **M** opens the regional atlas. Park first because the atlas does not pause driving.
* From Morrow Bay, use the north road to Redwood Heights for timber balconies and trail businesses, or take the south road to Saltmere for the awnings and market. The two streets at each of the five smaller squares vary their rooflines, businesses, tree spacing and seating. The original world coordinates, routes and vehicle exchange points are retained.
* Start **Campaign/Play NightGrid.cmd** for the regular opening and street fleet. Visit Copper Cup, the clinic, a grocery or a workshop. Use **H** at a regular interior entrance. Inspect the counter height, overhead services, furniture clearances, host and return to the sidewalk. Check the separate continuous walk-in buildings and Helix Espresso for hinged glass leaves and furnished upper floors. The hero Lantern Cup and arcade retain their specialty sets.

## How the crossings work

Road type used to repeat towers by station number. Sampling the old stations against relief.bin found seven of 23 tower locations over dry terrain, two on the east road and five on the north road. Each retained terrain tile now supplies the same triangle interpolation as the visible mesh. The water datum is −1.15 m. Short shoals within a crossing are bridged, and a single wet threshold at the Saltmere departure has a retaining abutment. The atlas uses the physical spans.

| Road | Deck stations including landings | Cable towers |
| --- | --- | --- |
| Morrow Bay to Ironhaven | 0–514 | 241 and 273 |
| Morrow Bay to Redwood Heights | 0–351 | 159 and 191 |
| Ironhaven to Silica Valley | 424–757 | Pier-supported viaduct |
| Other five links | Graded edges, including the southern quay return | None |

A pair requires open water at 65 stations across the center and both outer margins. The stays follow the curved roadway. Ordinary bents stop outside the navigation opening. These are game geometry checks only. They do not certify structural loads or navigation clearances.

## Street and room kit

The 20 named meshes in [street.glb](../assets/models/nightgrid/high_street/street.glb) total 53,990 triangles across the library. Geometry and UVs are original NightGrid work authored in [author_high_street.py](../tools/art/author_high_street.py). The [manifest](../assets/models/nightgrid/high_street/source.json) lists per-part counts and hash. No new third-party downloads. The kit reuses the [Crane and Gear CC0 surfaces](../assets/models/nightgrid/crane_gear/SOURCE.json), the existing photographic concrete, the [regional tree and maps](../assets/models/cascadia/SOURCE.json) and the [pedestrian rigs](../assets/models/nightgrid/pedestrians/SOURCE.md) under their existing terms. Runtime finishes and collision shapes are shared by profile. The walk-in lots batch by model, finish and floor. Service room furniture leaves with the active room.

Only the nearest regional frontage activates the two pooled walkers. They walk, pause and turn around on measured pavement routes. They are local background actors without persistent identities, trade, traffic simulation or witness roles. The six arrival areas remain small playable centers. Their glazed displays, stalls and named shops are exterior scenery. They do not add new enterable businesses. Regular campaign interiors still use the existing room transition outside the seamless lots. Streets beyond the core, bespoke upper-floor layouts and a full resident simulation remain future work.

## Verification

* Both Windows presets exported. The campaign executable passed its isolated driving check and public PCK exclusions audit. Assembly passed the seven-loaner proving run and recall after relaunch.
* Eight links, 42 reachable ordered town pairs, 16 directed connections, 22,244 wheel rays, 11,122 vehicle envelopes, 432 turning samples and 18 terrain probes passed. Highest sampled grade 4.87%, maximum vertical deviation 23.03 mm. All 1,197 wet samples were accounted for. Twelve sidewalk routes passed 396 floor and body queries. Two residents moved and deactivated on departure.
* The exported starter ran the Morrow Bay to Ironhaven route using steering, accelerator and brake inputs at fixed 60 Hz. It reached 130 km/h and remained grounded 5,392 of 5,392 ticks. Peak lateral error 1.38 cm. Final condition 100. Save, relaunch, restore, supported exit and re-entry passed. The Kite RS also reached Ironhaven at full condition with 6,299 grounded ticks of 6,299, approximately 115 km/h cruising speed and 6.92 cm peak lateral error.
* Project preflight, Godot import, glTF validation, 32 Python vehicle tests, motor pool mesh validation and 11 focused Godot regressions passed. The café test checks 23 samples on the route from entrance to counter and releases its second room before shutdown. The moving door test compares visible bounds and hinge-relative collision. A full project-wide Godot regression sweep remains outstanding.
* The Windows EXEs ran **headless**. Fixed-step wall times are unsuitable for FPS claims. A separate active Cascadia session occupied the RTX 3060 throughout validation. Native Forward+/Vulkan appearance, player-operated controller traversal, repeated draw cost, frame pacing, GPU memory use and pop-in remain unverified. The gallery contains only offline CPU modeling studies. No README gameplay image was replaced.

## Reproduce

Use a working copy with the existing project assets, Godot 4.8 export templates and an isolated QA environment. Run commands from the repository root. Give each independent drive a fresh Run name. Reuse that name for restore or recall.

```powershell
py -3.11 tools/art/author_high_street.py
py -3.11 tools/vehicles/validate_gltf.py assets/models/nightgrid/high_street/street.glb --max-triangles 70000 --require-node Market
py -3.11 tools/check_project.py
godot --headless --path . --import
./tools/qa/campaign_fleet.ps1 -City -Mode export
./tools/qa/campaign_fleet.ps1 -City -Mode verify -Run street-fleet
./tools/qa/campaign_fleet.ps1 -City -Mode audit -Run street-pck
./tools/qa/cascadia.ps1 -BuildFolder city -Mode export
./tools/qa/cascadia.ps1 -BuildFolder city -Mode audit -Run street-check
./tools/qa/cascadia.ps1 -BuildFolder city -Mode time -SimulationOnly -Run street-drive
./tools/qa/cascadia.ps1 -BuildFolder city -Mode restore -SimulationOnly -Run street-drive
./tools/qa/cascadia.ps1 -BuildFolder city -Mode road -SimulationOnly -Run street-kite
./tools/qa/cascadia.ps1 -BuildFolder city -Mode proving -Run street-loans
./tools/qa/cascadia.ps1 -BuildFolder city -Mode recall -Run street-loans
```

For the room regressions and offline review, start a separate PowerShell with the following isolated profile. The modeling scripts use Blender 5.3 CPU Cycles. They use simplified materials, lighting and background. The lounge shows the imported fit-out without runtime signage, counter props or actors. The site study uses extracted road buffers and placements, a reference water plane, and omits surrounding terrain, distant vegetation, warehouses and moving actors.

```powershell
$env:APPDATA = "$PWD/qa-output/city/roaming"
$env:LOCALAPPDATA = "$PWD/qa-output/city/local"
New-Item -ItemType Directory -Force $env:APPDATA,$env:LOCALAPPDATA | Out-Null
$cases = 'walk_in_lot','physical_coherence','campaign_fleet','staged_city_streaming','streaming_interiors','venues','arcade_room','playtest_geometry','anubis_hospitality','anubis_service_equipment','lantern_cup_hero'
foreach ($case in $cases) {
    godot --headless --path . --fixed-fps 60 --quit-after 14000 --script "res://tests/${case}_smoke.gd"
    if ($LASTEXITCODE) { throw $case }
}
godot --headless --path . --script res://tools/qa/review_city.gd -- --cascadia-assembly
blender --background --factory-startup --threads 4 --python-exit-code 1 --python tools/art/review_high_street.py
blender --background --factory-startup --threads 4 --python-exit-code 1 --python tools/art/review_city.py
```

For the deferred GPU check use a quiet RTX 3060. Run the following separately. Habitat captures fixed landscape views including the new viaduct. The second command records the real drive without capture readbacks. Compare against the previous campaign fleet revision on identical hardware and settings.

```powershell
./tools/qa/cascadia.ps1 -BuildFolder city -Mode habitat -Run native-views
./tools/qa/cascadia.ps1 -BuildFolder city -Mode time -Run native-drive
```

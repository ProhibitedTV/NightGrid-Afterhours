# Public human population

The campaign and Cascadia Assembly share [one resident cast](../scripts/resident_cast.gd). Normal launches now start Living Streets. The old `--living-streets` flag remains harmless. The private `--creator-character-bank` option still gets first choice for its approved roles when staged. Missing private assets fall back to public rigs. See the [Blender recipe, license ledger and donor hashes](../assets/models/nightgrid/residents/SOURCE.md).

## Coverage

| Owner | Live visual path |
| --- | --- |
| Player, equipment, seated driver, chapter outfit | Original MakeHuman Morrow Courier, including garment swaps and all 28 authored clips. There is no separate body creator at launch. |
| PedestrianDirector and PedestrianPool | 128 logical Morrow Bay residents across eight district profiles, 12 physical slots, two per style. Existing route IDs, seeded random draws, collision capsules, parcel guards, Cal reservation, witness and dialogue rules stay in place. A warm world reload releases the old street and drops fractional time before reading saved phases. |
| Cascadia FrontageWalkers | Two existing bodies and twelve surveyed strips. Only the nearest town runs. Each pair changes on admission, with the existing 176 m activation and 216 m retention distances. No extra traffic or mission agents. |
| VenueSystem | 29 exterior patrons including RC and Boon at 13 addresses, plus the scheduled Static Room, Lantern Cup and Blue Hour performers and Daddy Stanky. The rigs animate near open venues within 24 m. The witness origins stay put and visual feet use the .235 m pad. |
| InteriorSystem, ArcadeDressing, WalkInLot | Shared service hosts, dispatch pairs, four arcade regulars and six clothing-store clerks. Only rendered people are counted. Some counters, including physical Helix service, are interaction points without a separate interior actor. |
| TaxiWaitingRider | All six public models support wait, fitted passenger pose and departure. Boarding and alighting remain caption transitions. Traffic coaches, AI cars, rail and the arcade racing simulation have no separate visible human drivers or passenger cast in these paths. |
| Synaxis | Original Mika, Eli, Owen and Nina rigs retained. All 32 department workers, seven supporting executives, Arthur, Imani and Marcus use resident rigs. Desk poses reuse the passenger leg solver and adapt hand and head controls. Only the occupied floor runs. |

| Settlement | First strip | Second strip |
| --- | --- | --- |
| Ironhaven | Rigger | Dispatcher |
| Saltmere | Clerk | Rigger |
| Redwood Heights | Surveyor | Technician |
| Ashford | Technician | Clerk |
| Delta Junction | Dispatcher | Agent |
| Silica Valley | Agent | Surveyor |

## Remaining authored stand-ins

Twelve distinct people still use specialized procedural visuals in a clean public checkout. These are **not MakeHuman**. Their identities, animations and interactions remain in place.

* Lantern Cup has Mara's service and expression rig and five seated regulars, Rin, Ivo, Tamsin, Len and Aya. Their booth anchors, animated eyelids, cup, phone, reading and conversation choreography need compatible skinned performances.
* Synaxis opening actors Jetson Wang, Dana Mercer, Dev Rao and Rina Vale retain their fallback performances. Their four private cinematic candidates and the separate 24-person creator bank are excluded from this change. Public redistribution clearance is missing.
* Lin Xue retains the speakerphone rig. Cal Mercer's office keyboard sequence depends on the original seated-to-standing prop rig. The street quest still uses the normal resident pool.
* The dormant legacy PLAYER path in HumanoidVisual and failed-import alternatives for the original four staff remain fallback code. The robotics lab demonstrators are intentionally nonhuman. The original pedestrian GLBs remain source inputs for gesture retargeting and legacy tests.

The roster shares a short haircut and a narrow adult age range, with obvious repetition possible. Occupation-specific uniforms, especially medical, security and fire gear, are not complete. Generic supporting actors retain gameplay identities and motion controls but do not reproduce every former hairstyle, glasses, badge, facial detail or accessory. The seated hand approximation does not guarantee key or prop contact.

## Repeatable Windows checks

Use an isolated process shell from the checkout root. Set `$godot` to the Godot 4.8 stable console executable and `$python` to Python 3.11. The route harness refuses profiles outside its QA tree. Launching with no user flags starts the campaign. Adding `-- --cascadia-assembly` starts the statewide slot.

```powershell
$qa = Join-Path $PWD 'qa-output/cascadia/people'
$env:APPDATA = Join-Path $qa 'roaming'
$env:LOCALAPPDATA = Join-Path $qa 'local'
New-Item -ItemType Directory -Force $env:APPDATA,$env:LOCALAPPDATA | Out-Null
& $python tests/test_resident_assets.py
& $godot --headless --path . --import
foreach ($test in 'resident_cast','living_streets','pedestrian_rig','street_route','street_exchange','menus_gamepad','walk_in_lot','venues','playtest_geometry') {
    & $godot --headless --path . --script "res://tests/${test}_smoke.gd"
    if ($LASTEXITCODE) { throw $test }
}
$view = @('--path','.','--rendering-method','forward_plus','--rendering-driver','vulkan','--audio-driver','Dummy','--disable-vsync','--fullscreen','--resolution','1920x1080','--script','res://tools/qa/population_route.gd','--','--skip-studio-intro')
$env:POPULATION_OUT = Join-Path $qa 'campaign'
New-Item -ItemType Directory -Force $env:POPULATION_OUT | Out-Null
& $godot @view
$env:POPULATION_OUT = Join-Path $qa 'region'
New-Item -ItemType Directory -Force $env:POPULATION_OUT | Out-Null
& $godot @view --cascadia-assembly
$env:APPDATA = Join-Path $qa ([guid]::NewGuid().ToString())
New-Item -ItemType Directory -Force $env:APPDATA | Out-Null
$env:CASCADIA_QA = 'isolated'
$env:CASCADIA_OUT = $qa
foreach ($mode in 'drive','restore') {
    $env:CASCADIA_MODE = $mode
    & $godot --headless --path . --fixed-fps 60 -- --cascadia-assembly
    if ($LASTEXITCODE) { throw $mode }
}
```

## Windows observations

Godot 4.8 stable, RTX 3060 driver 621.47, Windows Forward+ Vulkan at 1920×1080, High, seed 834726. The control used main `bb780da6` with `--living-streets` for comparable traffic. The final pair used normal population defaults in the same QA profile. The command requests uncapped presentation, but the game settings include VSync. The numbers are observed wall intervals, not isolated GPU execution times.

| Anchor | Control p50 / p95 / p99 (ms) | New cast p50 / p95 / p99 (ms) |
| --- | --- | --- |
| Campaign | 16.683 / 17.980 / 19.772 | 16.643 / 18.868 / 21.035 |
| Assembly | 16.649 / 18.215 / 19.036 | 16.688 / 18.588 / 19.918 |

The 16.67 ms target was exceeded at p95 in both runs. Earlier iterations showed p99 spikes of 106–119 ms. The final short windows do not establish sustained 60 FPS or identify the source of those spikes. A campaign QA process hung after recording its results during intermediate testing. It was stopped after verifying its PID and QA arguments. The harness now finishes the office sequence and frees the world before quitting. Both final processes exited normally.

The city sample had five active street leases. All six settlements showed two different grounded rigs moving on their own strips. Native daylight stills covered the Helix frontage, a retargeted wave, department workstations and the Ironhaven, Saltmere and Redwood Heights walks. No missing texture or obvious collapsed limbs appeared in those samples. Repeated hair and suit silhouettes, stiff fingers and approximate keyboard contact remain visible. Full wardrobe clipping, every camera angle, private casting and packaged Windows play remain unqualified.

## Measurement protocol

The native harness starts the configured studio intro scene, skips its animation, dismisses the title and lets the normal world initialize. It holds noon, waits 75 render frames and records 180 wall intervals at the city anchor (-18.5, 1.18, -37) or Assembly departure (211, 1, 2.25). These are stationary samples. The town checks move the camera to each live strip while the car remains at departure, so HUD distance still refers to the car. The gesture still explicitly samples two clips halfway through. The separate fixed-step drive uses normal vehicle inputs, saves at Ironhaven and relaunches to verify exit and re-entry. It is not a GPU benchmark.

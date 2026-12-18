# Morrow Bay street fleet

## Playing in the campaign

The **Windows Desktop** preset launches the regular intro, title screen, campaign, Morrow Bay street layout and save rules. The Assembly preview remains separate. Extract the complete Windows ZIP into a writable folder and run **Play NightGrid.cmd** for a separate profile under `Profile` beside the EXE. Starting **NightGrid-Afterhours.exe** directly uses your standard NightGrid settings and save directory. Back up your normal save before saving with a review build.

Once the opening chapter has released you into Morrow Bay, choose **Pause → Find a car**. **F1** also opens the directory during street play. Pick a car with Up/Down, rotate it with Left/Right, and press Enter or A to route to its current location. Esc or B cancels. The listing sets a map waypoint. It leaves the car where you last parked it. Finish active driving, taxi or freight work before setting another route.

Approach a front door on foot. **E / Y** enters or exits, **G / X** opens or closes a door when there is room, and **V / D-pad left** switches between the chase camera and the driver seat. Ordinary theft, witness, police, damage and repair rules apply. These seven vehicles add no free titles or special garage privileges. Return on foot to Lantern Court to save under the regular rules.

## New parking locations

The table gives the initial road coordinates in metres on an empty save. Use the directory after a move or when an older save already occupied a bay.

| Vehicle | Role | X | Z | Speed after 80 ticks | Distance through stop |
| --- | --- | ---: | ---: | ---: | ---: |
| Kite RS | Hatchback | 5 | 34 | 27.5 km/h | 8.41 m |
| Vesper V2 | Open roadster | 5 | −18 | 39.4 km/h | 12.98 m |
| Cinder R9 | Supercar | −5 | 18 | 65.2 km/h | 22.07 m |
| Regent LX | Saloon | −53 | −35 | 32.3 km/h | 10.20 m |
| Kestrel S6 | Service wagon | −5 | −27 | 25.4 km/h | 7.48 m |
| Tor T4 | Pickup | 63 | −27 | 24.0 km/h | 7.21 m |
| Relay C8 | Panel van | −63 | 26 | 17.7 km/h | 4.99 m |

The QA driver holds full acceleration for 80 fixed physics ticks and brakes to a stop. Speed is sampled after the acceleration input. Distance includes the whole maneuver from the bay to rest. These short straight runs check responsiveness and collision readiness. They do not establish top speed or long-distance performance.

## What changed

- The normal city has seven additional physically drivable cars. The previous twelve parking slots, IDs, purchase prices, title candidates, garage recovery, campaign starter and police variants keep their meanings. New vehicles are separate street variants, including the Cinder and Kestrel. Civilian AI traffic has its existing roster.
- The campaign's optional `city_fleet` record stores seven transforms, condition, claim flags and optional damage, indexed by model. A seated snapshot uses `city_driver` and `occupied_car = -1`. Ordinary on-foot saves retain the hotel gate. Missing fleet data in an old save triggers deterministic placement after the original cars and walker are restored. The Assembly-specific loan format is excluded. No layout version or save version change.
- The directory uses the existing 3D viewer. Campaign confirmation sets an exact waypoint. Reaching the selected car clears that pin if it is still active. The separate Assembly exchange continues to check both parking locations. The street variants use the same steering, calibrated cameras, working instruments, live left mirror, wipers and motion system. Close approach, a clear line to the sill and room for the door swing are required.
- Each rear assembly has a segmented stop lamp tied to the brake and damage state. The four lofted bodies use the new profiled rear return in place of the older bumper. The Tor and Relay have load steps and recovery eyes. The Kite and Regent have vented returns. The service wagon, roadster and R9 use tailored mounting surfaces. The new GLB has 11,306 triangles across all seven variants. The validator caps the set at 12,000.
- The new rotating tire surface uses two original relief patterns, road and work, stored in one 2048 × 1024 mipmapped texture. Radial mapping follows local wheel rotation, including the offset Vesper mesh. The shader fades fine relief between 8 and 19 metres and changes surface response with wetness. The texture adds no wheel geometry.

## Rebuild and verify

The runtime is `3dc34ea7ed522978dead2670d9a7a4d1514437b8` on `codex/campaign-fleet`, based on `c46119477791f9d53d39dfde84220303d967b865`. Earlier local coachwork and cockpit changes were reapplied on that base. All new bodywork, brake optics, tire art and code are original NightGrid work. The tire lettering uses the bundled DejaVu Sans Condensed Bold and its license in `assets/art/synaxis/DejaVu-LICENSE.txt`. Hashes and source paths are in `assets/models/nightgrid/motor_pool/rear_hardware.json`, `rubber.json` and `source.json`. See [the Assembly history](CASCADIA_MOTOR_POOL.md) for the earlier Vesper, cabin and finish sources. Blender 5.3 is used for the offline rear review.

Run with Python 3.11, Pillow, PowerShell and Godot 4.8 stable with Windows templates. The repository includes the generated models.

```powershell
py -3.11 tools/art/author_cascadia_fleet.py
py -3.11 tools/art/author_rear_hardware.py
py -3.11 tools/art/author_tire_relief.py
godot --headless --import --path .
py -3.11 tools/vehicles/validate_motor_pool.py
py -3.11 tools/check_project.py
py -3.11 -m unittest discover -s tests -p 'test_vehicle*.py'
godot --headless --path . --fixed-fps 60 --script res://tests/campaign_fleet_smoke.gd --quit-after 4800
./tools/qa/campaign_fleet.ps1 -Mode export -Godot godot
./tools/qa/campaign_fleet.ps1 -Mode audit -Run final
./tools/qa/campaign_fleet.ps1 -Mode verify -Run final
./tools/qa/campaign_fleet.ps1 -Mode capture -Run street-stills
```

The final export passed the package audit and campaign replay. Source validation passed project preflight, the model validator, 32 vehicle unit tests and focused Godot tests for the hero vehicle, Cinder, older saves, atomic saves, gamepad menus, garage, Kestrel rear closure, crashes, wanted reactions and audio actions. The wanted test reported one leaked ObjectDB instance on shutdown. Assembly proving and recall also passed during development. The full unrelated regression suite was not run.

The packaged replay uses the ordinary studio intro and is gated by an explicit diagnostic argument and a QA-only user data path. It places the test walker at each parked vehicle and injects gameplay actions. The first car exercises the claim path. Subsequent cars are marked claimed during testing to isolate the driving checks. Reload tests use a temporary QA save. The input tests include simulated controller events. They skip playing the story itself. Capture is separate and uses the native player cameras with HUD. It is guarded against other running games or renders.

## Review limits

The local `qa-output/campaign/review` pairs are neutral Blender Cycles CPU studies with the brake surfaces lit for inspection. They use matched cameras, studio materials, and the same wheel fixtures across both images. They exclude Godot's custom shaders. To reproduce, put the previous Kite and Tor body GLBs from `8646238c` in `qa-output/campaign/review/before/` and run `blender --background --factory-startup --python tools/art/review_rear_hardware.py -- kite_rs` or substitute `tor_t4`.

The previous Cascadia game was active on the only RTX 3060 during the test window. New gameplay captures, 1080p frame times, physical gamepad verification and a full story run are pending. The earlier Assembly measurements include large hitches and do not benchmark this city integration. Shared dashboard layouts, missing first-person hands, simplified light housings, arch transitions and close-range fit during extreme turns still need review.

# Relay / campaign EV playtest

Use **tools/qa/Play Relay.cmd** from this checkout with the local Godot 4.8 stable Windows installation in LocalAppData/Programs/Godot/4.8-stable. It starts the normal game, including the opening. It redirects the child's AppData folders into `qa-output/ev-cycle/Play`. The verify argument runs a separate headless Replay profile. Neither uses the normal campaign slot.

## Finding a station

Take any campaign car. A full car needs about 402–483 metres of actual driving before a top-up is offered. Drive a loop first. **J / R3** in a car routes to the nearest station. The atlas and radar use mint lightning pins. You can pin either one on the map. Approach from the street on the north side of each block and follow the chevron up the curb cut toward increasing Z.

| Station | Approach X, Z in metres | Bay centre X, Z |
| --- | --- | --- |
| Pier Nine | −203, 0 | −203, 19 |
| Southworks | 29, 174 | 29, 193 |

Stop between the white stripes in either longitudinal direction. **J / R3** shows the battery, rated range, arrival, duration and ready time. **Esc / B** cancels the quote. **Enter / A** confirms, then skips if pressed again. During the shot **Esc / Start** pauses. The car stays in its bay. Reverse back to the street when ready. No fee applies.

At 10% the HUD warns of low range. At zero, throttle cuts out and braking remains available. Stop on solid ground and use J / R3 to request a two-mile emergency reserve if regular charging is unavailable. This recovery leaves the clock and any job route alone. Wrecks still need repair. A full charge requires no heat or active delivery, trial, taxi, freight, story or venue/civic job.

## Range and time

| Car | Miles |
| --- | ---: |
| Cinder R9 | 250 |
| Tor T4 | 260 |
| Vesper V2 | 265 |
| Relay C8 | 270 |
| Kestrel S6 | 275 |
| Kite RS | 285 |
| Regent LX | 300 |

The 12 original parked cars and seven city cars opt in through the campaign roster. For each physics slide, subtract the absolute grounded longitudinal wheel travel in metres, limited to speed × tick duration, divided by rated miles × 1609.344. Reverse counts. Idling, garage placement, loading and position changes outside that slide do not. Ambient traffic, police, Cascadia Assembly and its loaner exchange retain their rules. The optional `ev_charges` field stores finite fractions from 0 to 1 by stable vehicle ID. Missing entries default to full. No title, parking index or slot migration is needed.

A deficit under 0.1% is refused. Otherwise time added is **480 minutes × missing fraction**, rounded up to whole minutes with a floating-point tolerance, maximum 480. At 75%, 25% and empty, the quotes are 2, 6 and 8 hours. A rollover beyond the supported date limit is refused.

The shot runs for 4.5 seconds including the final full indication. The scene tree pauses normal movement and clock ticking. Only the projected sun, sky, practical lighting, bay lamps and progress display advance. Completion and skip share a synchronous settlement that rechecks the car, pose, occupancy, time, battery, jobs and bay, then sets full, advances the date and clock and ages road restrictions and civic calls. Saves are disabled in the modal. An interrupted preview restores lighting without committing. There is no accelerated traffic or character simulation.

## Reproduction and evidence

From PowerShell in this checkout, with Godot imports present, run

```powershell
& '.\tools\qa\Play Relay.cmd' verify
py -3.11 tools/check_project.py
py -3.11 tools/art/author_relay_charge.py
py -3.11 tools/vehicles/validate_gltf.py assets/models/nightgrid/relay_charge/relay_charge.glb --require-node Relay --require-node Paint
```

The original [generator](../tools/art/author_relay_charge.py) uses the existing High Street and Cinder mesh writers. [Manifest](../assets/models/nightgrid/relay_charge/source.json) includes the output hash. The shared model has 7,592 structural and 316 paint triangles. Collision uses the structure and swept apron only. The finish reuses [Crane & Gear steel](../assets/models/nightgrid/crane_gear/SOURCE.json) (Poly Haven blue_metal_plate, CC0 1.0) and the existing concrete library. Cables remain on their holsters. There are two distance-faded, shadowless lamps per site. No new audio or external asset dependency.

Windows Godot 4.8 stable, headless, base `bb780da6263f82f1a8b49a17276e112fc135a97a`. The stock main scene also booted headlessly for 120 frames without a test script. The replay stages the vehicle and pedestrian on each approach and sets battery and time fixtures in its disposable profile. It enters through gameplay input, accelerates, brakes and exits. Local logs are in `qa-output/ev-cycle/Replay/{campaign,restore}.log`.

- Pier Nine S6 metered 16.854 m. The 25% quote at 20:30 settled once at 02:30 the next day after pause and skip. A separate 75% preview was interrupted.
- Southworks Kite RS metered 17.436 m. Empty at 02:30 finished naturally at 10:30. The sun moved, lamp energy fell from 2.85 to 0.21, Copper Cup opened, cockpit view returned, reverse drove the car and consumed energy.
- Both shot origins had clear physics sightlines to car and console. Checks cover invalid IDs/levels, missing save field, occupied bay, moving, alignment, active job, heat, full, low warning, reserve, map snapping, rejected mid-shot save and road closure expiry. A hotel save restored full, 35% and 67% vehicles in a fresh process.
- Focused regressions covered atomic and legacy saves, street cred, menus/gamepad, garage, streaming interiors, walk-in lot, campaign fleet, playtest geometry, physical coherence, clock atmosphere, skybox cycle, road restrictions, ambient civic, venue lighting curve and practical lighting. Foundry campaign and restore passed independently.

Headless input events and physics rays cannot establish visual quality, controller hardware feel, audio mix or GPU frame pacing. Native rendered review is pending while another Cascadia session is active. Check both approaches in daylight and at night, including glass, foreground occlusion and overlay clearance. No export or 60 FPS claim.

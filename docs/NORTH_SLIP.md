# North Slip • campaign playtest

The local water commit depends on the Foundry changes. Origin/main was verified at 8dd4ea08bf44275eabb8e608c2698b16234cda1c. Its tree matched 3cee9b82. The separate local prerequisite 8887c9ed carries exactly the tree of 7d1a8725 (#845) on that verified main. The original Foundry branch is unchanged. Apply only the water commit once the equivalent Foundry changes are integrated.

## Finding the launch

Use **tools/qa/Play North Slip.cmd** on Windows in the water checkout. The source launcher uses the existing Godot 4.8 stable install under LocalAppData and its own qa-output/north-slip/Play profile. Leave the previous playtest closed when using the GPU. No city export or separate install is needed on Anubis.

After the campaign opening, select **Pause → North Slip**. Follow the pin to X 41, Z −232. Walk north over the seawall footbridge. Turn right for the concrete swim ramp, or continue along the pier to borrow a craft from the east side. From south to north the berths hold the Riptide surfboard, Koi jet ski, Utility skiff and Lumen cabin cruiser. Alternate Assembly and Tideway geography keep their own waterfronts.

| Action | Keyboard | Controller |
| --- | --- | --- |
| Walk, wade or swim relative to camera | WASD | Left stick |
| Board from pier or water, step off when slow | E | Y |
| Climb a yellow ladder or recall at empty berth | G | X |
| Paddle or steer the surfboard | W, A/D | Left stick |
| Stand when CATCH NOW appears, bail while riding | Space | A |
| Powered thrust, reverse, steer, brake | W/S, A/D, Space | RT/LT, left stick, B |
| Request recovery to the pier | H | LB |

Paddle out to the right, then turn north about ten metres off the pier. Hold a straight line while the break overtakes the board. The white crest travels north at 5 m/s on a 16-second cycle. Stand up on the face, then use short steering inputs. Leaving the face, turning across the wave or hitting an obstacle returns you to swimming. Reboard nearby or use recovery and call the board back at the berth.

A stopped craft stays anchored when you step off. Save normally at Lantern Court. The optional north_slip field stores only changed craft positions and yaw by stable ID. Restore checks the envelope and draft before placing each craft. Invalid placements fall back to a home berth. Older saves start with all four rentals in place. No ownership, purchase, skate reward or car-title changes.

## Construction

The campaign previously drew an opaque sea at Y −0.56 with decorative pier decks and no measured seabed. [Basin dimensions](../scripts/slip_basin.gd) now supply that water level to the original harbor, the new 4 m pilot bed and launch apron, the draft check and [the break](../shaders/north_slip_break.gdshader). The 6 m wide ramp descends from the existing pier top at +0.16 to −4.56 over 20 m. The crest mesh and physics sample use the same center, dimensions, amplitude and smoothstep profile. The mesh has a 6 mm rendering offset. This is a bounded harbor activity, with no claim about depth elsewhere.

The [original Python model source](../tools/art/author_north_slip.py) uses NightGrid's existing glTF and high-street authoring helpers. The distinct hulls, keels, helms, seats, board, rails and cabin contain 8,484 triangles across the four models. No outside assets were downloaded. The dock uses the existing quay kit, concrete and metal finishes, and existing crane pier locations. Audio uses the game's Cinder load effect with hull-specific pitch and throttle, plus a short seeded procedural spray loop. The powered models share that engine recording. One movement controller drives the occupied craft. Four fixed moorings and a 24-ring reusable wake pool bound runtime state.

```powershell
py -3.11 tools/art/author_north_slip.py
py -3.11 tools/vehicles/validate_gltf.py assets/models/nightgrid/north_slip/north_slip.glb --require-node Cruiser
godot --headless --path . --import
py -3.11 tools/check_project.py
& '.\tools\qa\Play North Slip.cmd' verify
```

## Local proof

The verification launcher starts the regular campaign intro under Windows Godot 4.8 in four headless processes with a disposable Replay profile. It stages the initial street and separate dock approaches. Crossing the bridge, entering and leaving the water, the ladder, catching and losing the wave, acceleration, steering, stopping, exits, reboarding and hotel save use live game actions. Boundary tests place the jet at known approach headings. They check the actual ramp draft, gangway support, pier and seaward boom. The last process restores the hotel save, verifies each powered craft's position and yaw, reboards all three, and recalls the jet. Logs live in qa-output/north-slip/Replay.

| Craft | Speed after 82 thrust ticks | Turn at tick 53 | Displacement to stop* |
| --- | ---: | ---: | ---: |
| Koi S2 | 11.91 m/s | 68.4° | 3.59 m |
| Utility 51 | 6.43 m/s | 22.3° | 2.20 m |
| Lumen 84 | 3.12 m/s | 9.6° | 1.15 m |

\* Stop column measures three-dimensional displacement from throttle release, including the attempted moving exit and then 96 brake ticks. These measurements describe the scripted maneuver. They exclude top-speed testing and standardized braking measurements.

Project preflight, asset validation and 12 focused regressions covered atomic and legacy saves, street cred, gamepad menus, starter garage, streamed interiors, two-floor walk-ins, campaign fleet, perimeter, physical coherence and two audio tests. The Foundry course and its separate restored ride also passed. The ordinary player profile and system mute were left alone.

There was an existing active Cascadia session. No additional GPU playtest, gameplay captures, live listening or native frame-time measurement was attempted. Human controller feel, waterline and seating appearance, shader output and 1080p/60 performance remain open. The fixed-step tests provide simulation evidence only. Hull collision uses conservative envelopes and the lift model is an approximation. The open ocean, additional ports, boat ownership and an economy are outside this slice.

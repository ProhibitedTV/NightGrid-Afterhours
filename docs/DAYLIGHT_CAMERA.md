# Daylight camera • We Make Our Own Daylight

Open **Pause → Photo / Video Mode** in the regular campaign, or press **O**.
The Shortcut row cycles O, I and U. **Save path + key** applies that selection.
The Synaxis introduction, Assembly, transit, lifts and open interaction panels
keep their usual controls. F10 remains the separate playtest evidence command.

| Action | Keyboard and mouse | Controller |
| --- | --- | --- |
| Fly or orbit around the active subject | WASD and mouse | Left and right sticks |
| Lower / raise | Q / E | LB / RB |
| Precision | Hold Shift | Hold left stick click |
| Select / adjust a row | Up, down / left, right | D-pad |
| Apply or trigger | Enter | A |
| Hide panel, retain guides | Tab | Y |
| Take PNG with panel hidden | Enter | A |
| Stop preview in editor | Enter | A |
| Exit at any time | Esc or assigned shortcut | Start |
| Exit during composition or preview | Esc | B |

The initial view comes from the current campaign camera. The inspector freezes
simulation. Orbit aims at the courier or occupied car. Framing lock stops flight,
pan and roll while adjusting optics. Focus zero turns off the temporary DOF.
Use Forward+ for depth of field. Grid, 16:9, 2.39:1 and 9:16 are guides only.

Shutter hides the panel and guides, waits for a clean rendered frame, then saves
the entire viewport as `user://Daylight-*.png`. The result reports pixel dimensions.
Readback requires a working renderer, at most 33,554,432 pixels and at least
512 MiB free plus eight bytes per pixel. No burst mode or background capture.

## Foundry • 12 seconds

The Foundry preset and editable marks are also available while driving. For
automatic coverage of an occupied car, use the separate Cinematic Drive row.

1. At Foundry Commons, start at the west end of the skate strip and face east.
   For a ride, mount first. Open the camera. Select the 2.39:1 guide.
2. Choose **Foundry preset** to replace the working marks. Select **Save path + key**
   to keep them. The move uses smooth easing and follows the rider in world axes.
3. Choose **Go to mark** and select **Cross** for the still. Use **Shutter**.
   Choose **Preview** to check the move against the frozen scene.
4. Return to composition and choose **Live take**. Release Enter or A to start.
   Use the normal steering, pedals, brake and jump controls. Start or Esc ends
   the take early. B remains the handbrake while driving. At completion the
   previous Pause screen or gameplay view returns.

| Time | Mark | Camera offset in metres (east, up, south) | FOV | Intent |
| --- | --- | --- | --- | --- |
| 0 s | Push | −2.8, 0.12, 1.65 | 50° | Low rear three-quarter view along the strip |
| 6 s | Cross | −2.0, 0.95, 2.9 | 57° | Lift and widen across the rider's shoulder |
| 12 s | Daylight | −1.2, 1.78, 4.15 | 64° | Reveal the east end and street beyond |

The camera follows the actual subject. Timing repeats, while rider speed,
weather, traffic and stunt outcomes depend on gameplay. The street reveal
needs native framing review. The Foundry test uses the source PumpStrip mesh
and a synthetic subject traversing 26 metres. It cannot certify street clearance.

## Reuse and capture

### Cinematic Drive

Board a campaign car. Press **O** or choose **Pause → Photo / Video Mode**.
Move down one row to **Cinematic Drive**, press Enter / A and release to
resume the simulation. Steer, accelerate, reverse and brake as usual.

| During the drive | Keyboard | Controller |
| --- | --- | --- |
| Hold the composition, or release it back to the director | [ | LB |
| Cut to the next eligible composition | ] | RB |
| End the take and return to the entry view | O (or assigned shortcut), Esc | Start |
| Leave the car when stopped and a door is clear | E | Y |

The opening shot looks back across the nose. The wheel-height side shot
shows the car in profile. Steering into a turn can bring the rear
three-quarter shot forward in the sequence. On a straight at 5–16 m/s,
the director can plant a camera on the verge and aim at a point ahead of
the car. Both position and aim stay fixed as the car crosses the frame.
Holding a shot keeps it until skipped, released or unsafe. Slowing,
turning away or travelling beyond the roadside camera's range ends a pass.

The director takes body dimensions from the occupied car's collision box.
It samples the car after the fixed step and interpolates its camera on render
frames. A sphere sweep checks the view from the car to the lens. When a
view is obstructed, a centerline chase can shorten behind the roof. If no
tested position clears the collision geometry, the take ends. All checks
stay active even if manual drone collision was disabled in the inspector.

### West Docks waterfront replay

Use an imported Godot 4.8 checkout. Set `APPDATA` and `LOCALAPPDATA` to
disposable directories inside `qa-output/cinematic/`. Run from the project
root. Each command starts the project launch scene in a fresh process.

```powershell
godot --fullscreen --resolution 1920x1080 --rendering-method forward_plus --rendering-driver vulkan --audio-driver Dummy --script res://tests/cinematic_drive_route.gd -- --chase
godot --fullscreen --resolution 1920x1080 --rendering-method forward_plus --rendering-driver vulkan --audio-driver Dummy --script res://tests/cinematic_drive_route.gd
```

At 16:00 the replay places the walker beside the parked stock Cinder at
XZ (−237, −202). It boards with E and opens Daylight with O. The car pulls
north, turns right onto the northern perimeter road, tracks east along
Z −229.2 and brakes near X −198. The same steering and pedal inputs follow
the waypoints in both runs. A horizontal slide contact fails the replay,
including during braking. Adding `--frames` after the argument separator
writes small silent viewport samples into a private per-process directory.
Frame-time measurement uses a separate run without image readback.

Run `tests/cinematic_drive_smoke.gd` headless with `--fixed-fps 60` for the
deterministic selection, interpolation, obstruction and restore checks.
The campaign fleet regression also enters via Pause in a Relay C8 cockpit,
holds and skips, blocks the held lens with a stationary fixture, checks
the chase fallback, and returns to the paused cockpit.

#### Windows review, December 18, 2026

Godot 4.8 stable, Forward+ Vulkan, 1920×1080, RTX 3060, driver 621.47.
The stock Cinder completed the right turn and stopped at XZ (−198.01,
−229.20) in both runs with full condition and zero lateral slide contacts.
The private 13.9-second viewport sample shows the low front angle through
4.5 s, the wheel-height profile to 6.5 s, the rear view through the turn,
and a stationary roadside pass at about 9.1–12.4 s. The car enters from
the right and clears the left edge before the cut back to the front angle.
The driver sits beneath the roof in the profile. The 10 fps reference
supports composition and cut review. Sub-frame shake and full-rate motion
quality need a higher-rate recording.

| Frame intervals during driving, image readback off | Frames | p95 | p99 |
| --- | ---: | ---: | ---: |
| Standard chase | 666 | 21.0 ms | 97.3 ms |
| Cinematic Drive | 509 | 76.8 ms | 130.7 ms |

Both launches reused the local shader cache. Other Godot workloads were
active on the workstation. Cinematic Drive missed the 16.67 ms target in
this comparison. Isolating camera cost requires another run with exclusive
GPU access. Windows editor playback and headless regressions were exercised.
Packaged Windows performance and citywide camera clearance remain open.

### Manual paths

Use **Add mark** with left/right to choose an unused name and Enter/A to append.
**Undo last** removes the tail. **Go to mark** recalls a selected pose. Choose
2–8 marks, 2–30 seconds, linear or smooth global easing, and a fixed or following
origin. Both start at the subject's current position. Positions and FOV interpolate
linearly between marks and orientation uses quaternion slerp. A fixed shot ends
if the subject moves more than 16 m from the camera. Swept camera collision is
on by default. Disabling it keeps the 16 m limit and leaves actor collision and
streaming unchanged. A blocked move ends early.

One versioned working path and shortcut live in `user://daylight.json`. **Reload
path** discards unsaved changes. Lens focus, exposure and guide choices last for
the session only. Each mode instance takes a Node3D subject. Foundry uses the
rider capsule. A future watercraft can supply its own body through the same
entry point once campaign ownership and streaming support it.

Live take provides a clean game viewport for a manually controlled external
recorder. It never starts OBS, captures audio or writes video frames. Use game
capture and application audio only, with microphone and desktop capture disabled.
Existing game mix controls remain independent. The mode adds no soundtrack,
speech, cues, time-lapse or input replay. Charging and North Slip shots remain
future integration work.

## Verification

Run `godot --headless --fixed-fps 60 --script res://tests/daylight_smoke.gd`
from the project root. The PNG test uses a small solid-color codec fixture.
On a fully imported checkout, run the menu/gamepad, Foundry skate and campaign
fleet regressions with their isolated profiles. For native acceptance compare
the regular and occupied views before and after cancel, lose focus mid-take,
verify a clean PNG against its reported resolution, and inspect a manually
recorded live pass for HUD leakage, clearance, frame pacing and game audio.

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

# Native Chapter One storyboard

Use the current consolidated opening revision only after its CI passes. This is an optical review of the actual nine authored shots and the initial playable cubicle objective, not an independent recreation of the office or a performance trace. The actual world, production opening setup, cast, wardrobe, gate, camera, caption canvas and final gameplay camera are used. Fixed 30 Hz timeline steps select each shot midpoint; actor animation may depend on render cadence. No save is written and default menu preferences are applied in memory.

In the existing native checkout (PowerShell, from repository root), after normal Godot imports:

```powershell
$env:NIGHTGRID_SOURCE_REVISION = (git rev-parse HEAD).Trim()
$env:NIGHTGRID_OPENING_CAPTURE_DIR = "Z:\NightGrid-Afterhours\Visual\OpeningReview\$($env:NIGHTGRID_SOURCE_REVISION.Substring(0,12))"
& $godot --path . --fullscreen --resolution 1920x1080 --rendering-method forward_plus --rendering-driver vulkan --script res://tools/capture_opening_gallery.gd
```

Set `$godot` to the existing 4.7.2 console executable. Use a new output directory; do not overwrite evidence. Expect ten PNGs and capture.json. Review the actor, skyline/entrance scale, gate and guard, imported equipment, visible wall/ceiling intersections, typography, exposure and final objective readability. Confirm the surveillance state is present only for shot 3, gate is closed at handoff, and input is restored. Check the captured frame hashes and source revision. These stills do not prove motion, sound, performance or native visual acceptance. A real-time playthrough and the existing lobby route profiler are separate acceptance gates. Do not publish private cast images or claim a review branch is the public release.

Verify the evidence before distributing it:

```powershell
python tools/check_opening_capture.py $env:NIGHTGRID_OPENING_CAPTURE_DIR --revision $env:NIGHTGRID_SOURCE_REVISION --integrated
python -m unittest discover -s tools -p test_check_opening_capture.py
```

Use `--integrated` only for the integrated checkpoint/gait build or later; legacy captures omit physical gate fraction and walk-speed fields. The verifier checks metadata consistency, frame headers, distinct hashes and the authored route; it does not authenticate a GPU screenshot or grade visual quality. Synthetic test fixtures are never native evidence.

# Retained campus bake input staging

Run from the existing source checkout after generating a fresh scratch campus candidate:

```cmd
python tools\lighting\automation\prepare_campus.py --campus "%NIGHTGRID_CAMPUS_REVIEW_DIR%" --out "Z:\NightGrid-Afterhours\Models\SynaxisCampusBake-%RANDOM%"
```

This stages the fixed 970 m² shell, source-matched stone finish, 15 runtime fixture poses (including rotation), original core fixture and seven new witness locations in an isolated project. The original production scene and atlas remain untouched. Import the isolated project at 5 cm static lightmap spacing; the existing native editor plugin can bake the staged ground-envelope scene. The existing guarded native runner now dispatches this profile to independent campus validation before and after the bake and a campus-specific capture. Receiver expectation 89 and probe count 14 are staging contracts subject to actual native imported assignment verification. Breakroom furniture and its distinct fixtures are not yet included; this is fixed-envelope indirect lighting input preparation, not a complete production bake or promotion.

## Independent input gate

CI now generates the actual campus GLB, stages the isolated editor project, disables its native bake plugin and imports the real static UV2 receivers. The independent `validate_synaxis_campus.gd` witness verifies receiver inventory, probe count, shell material overrides and authored emission. Run it on an imported isolated project before native baking; add `-- --baked` afterward to require unique directional atlas assignments. A passing headless input gate is not a native bake or a luminance acceptance result.

## Native fixed-shell witness run

From the existing checkout in CMD, with GODOT pointing to the 4.7.2 console executable and CAMPUS_BAKE pointing to the fresh staged project:

```cmd
powershell -NoProfile -File tools\lighting\automation\run_pilot.ps1 -Godot "%GODOT%" -Project "%CAMPUS_BAKE%"
```

All fourteen probes receive matched 1080p Vulkan views with the directional data on/off and an unshaded visibility control. Every lower witness must gain strictly more than 1/255 luminance; center samples are diagnostic only. Occlusion or inadequate gain retains diagnostics and exits 42. Fixed-shell acceptance is not production lighting, gameplay performance or human review. Native execution pending.

### Resume after a capture-only failure

If the native bake result exists but the capture failed, retain the atlas and original inputs. Copy the corrected capture script from the exact reviewed checkout into the isolated project, then use `run_pilot.ps1 -ResumeCapture` with the original Godot and project paths. This skips baking and import, rechecks script parsing and independent baked receiver assignments, and keeps any prior evidence directory. The capture records its own script and baked-scene hashes. Native image acceptance is still required.

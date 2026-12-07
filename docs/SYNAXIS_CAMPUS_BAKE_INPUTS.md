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

### Native baseline and targeted fixture experiment (2026-11-29 MT)

Native RTX 3060 / Forward+ bake 6614451-22089: 89 static assignments, 14 probes, all visibility controls passed, 10 lower-surface gains exceeded 1/255. Rejected Security, LiftLanding, ReceptionReturn and Breakroom (all zero lower gain). Shell SHA256 194345a9499e351cadcdbbb36860118f979d28e90869f3a62579fdaeaf7221f8. Preserve this evidence. `--experiment targeted-fixtures` stages five additional authored fixtures (security, lift, return and two breakroom), 114 receivers, the same 14 probes, same emission settings and shell. This is an isolated hypothesis only; the breakroom fit-out and runtime fixture reconciliation are separate production work. Do not promote based on structural or headless validation alone.

### Native targeted result and offset-only follow-up

Anubis run SynaxisCampusBake-targeted-27573, revision acd77d54e1fcdeb89bd0f2d5e698f35a0f8659f7, RTX 3060 Vulkan, same shell SHA256 194345a9499e351cadcdbbb36860118f979d28e90869f3a62579fdaeaf7221f8. Staged scene SHA256 7037d2ee115435482d665095f11b24c327d279ad09d2596a390451d1caedffa1. 114 assignments and all 14 visibility controls passed. Lower gains: Security 0.065886, ReceptionReturn 0.170112, LiftLanding 0, Breakroom 0.000919. Lift and breakroom center gains 0.085031 and 0.136581; all ten other witnesses still pass. Result: 12/14, rejected, not production.

`--experiment offset-fixtures` changes only the lift fixture z from 4.85 to 6.75 and the west breakroom fixture z from 20.5 to 21.95, retaining the other 19 fixtures, the 114 receiver inventory, material/energy, camera, probes, and threshold. This tests whether a shifted floor-bounce distribution addresses the two remaining lower-hemisphere failures. It is not evidence that the hypothesis is correct. The furnished-room production bake remains separate.

### Accepted fixed-shell result and authored breakroom trial

Native offset-7051, d293408cfa0c96333f529f658843fe6278c9eeb9: 14/14 passed; 114 directional assignments, all 42 1080p PNG hashes and 84 samples independently verified. Evidence: #766 comment 7270540685. Archive SHA256 6d75d10af41fa38328b85dd671471a06aa60f4c09d2729da9586e27c38312842. The atlas is not promoted. The new breakroom-fitout trial keeps the accepted fixture layout except the east breakroom fixture which intersects the authored ceiling grid, and adds the actual authored room at its exact rigid relocation, with runtime-matched PBR and four original emissive panels. No realtime spotlights enter the bake. Receiver count derives from real GLB inventory, validated against actual static UV2, material slots and directional atlas assignments. This is not a full furnished HQ: meeting furniture, office equipment, characters and production render/mission tests remain separate. The original fixed-shell trial is reproducible unchanged.

### Baked runtime review bridge (candidate only)

The fitout-13172 native archive passed 14/14 with 124 receivers and 42 exact PNG checksums; see #767 comment 7279643521. Preserve the original isolated source. The bundle exporter verifies the exact accepted scene/atlas/shell bytes and requests a self-contained PackedScene resource. It rejects any surviving external dependencies or invalid receiver paths. The experiment is opt-in via both --synaxis-campus-preview and --synaxis-campus-baked; set NIGHTGRID_CAMPUS_BAKED_SCENE and NIGHTGRID_CAMPUS_BAKED_SHA256, and retain the original campus GLB/layout directory. No production save access. The full matching receiver hierarchy replaces only the ground envelope and duplicated breakroom meshes; collision, signage, encounters and existing bounded direct lights remain. The visible recessed lens is toned down to the existing runtime .85, as before. No production atlas is overwritten. Bundle serialization, independent process load, native gameplay capture and frame timing remain acceptance gates; do not treat CI alone as evidence.

## Native occupied department gallery

Use the save-isolated retained campus preview and the exact integrated Git revision. The new tools/qa/capture_synaxis_department_review.gd visits all seven authored zones through actual lift transfers, preserves occupied-floor ownership, and records actual framebuffer images, camera datums, hashes and 180 wall-clock frame intervals per stationary view after warmup. World movement processing is intentionally disabled and the camera is staged for QA; these timings are **not** full gameplay performance measurements or a traversal claim. Keep separate from opening storyboard and indirect-only bake context images. Set NIGHTGRID_HQ_CAPTURE_DIR to a fresh external directory and NIGHTGRID_SOURCE_REVISION to the full checked-out revision; use the existing native RTX 3060 Forward+ Vulkan launcher with --script res://tools/qa/capture_synaxis_department_review.gd -- --synaxis-campus-preview (and the already validated baked review flags only if the exact bundle is available). No native acceptance claimed until Anubis runs.

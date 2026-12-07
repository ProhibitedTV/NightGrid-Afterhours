# Quay Coffee: Glassline street-level pilot

Use `-- --glassline-quay-pilot` to enable the first authored storefront at existing Glassline block (2, -2), lot 0, northeast of Synaxis. The art replaces this parcel's generic fascia, awnings and the visible placeholder on its working door. Upper floors, street and sidewalk meshes, the gameplay door, physical interior, collision and save IDs remain owned by their existing systems. It is not a shop menu or a new story destination. Native visual review caught venue props covering the first proposed lot; Quay therefore uses a separate ordinary parcel, leaving Afterimage Lounge and The Glass Invoice untouched. Without the flag the legacy frontage still runs.

The Quay module is extracted from the original Blender street study using `tools/export_glassline_quay.py`. The 5,566-triangle, 11-material GLB excludes the studio's proxy door, road, trees and furniture. The short awning is raised above the existing 3.05 m opening. The editable studio file is retained in the project art archive. All shop art is original.

The door's original Blender model is reproducible with `tools/export_glassline_quay_door.py`. The mesh combines smoked glazing, green enamel kick panels, beveled bronze and double-sided brass pulls in four material surfaces. It rides on the existing inward-swinging hinge, inside the original leaf envelope except for the pulls. The original collider, interaction target, save behavior and solid fallback are unchanged. No other storefront uses this asset. This is the first entrance on the planned [Glassline walking corridor](MORROW_BAY_GLASSLINE_CORRIDOR.md), not a replacement for the whole street wall.


## Verification

From an imported project, run the real city tests with the flag off and on:

```powershell
godot --headless --path . --script res://tests/glassline_quay_game_smoke.gd
godot --headless --path . --script res://tests/glassline_quay_game_smoke.gd -- --glassline-quay-pilot
```

The test looks up the actual streamed lot, checks the original door blocks the threshold when closed, commands its existing hinge, verifies the threshold clears, and checks storefront art bounds. For a native matched image, set `NIGHTGRID_QUAY_SHOT` to an absolute writable PNG path and run the test without `--headless`, using Forward+ / Vulkan and 1920 x 1080. Use two output names. Use a disposable profile for these test launches. This pilot is not evidence of 60 FPS; native walking/driving and frame pacing remain release gates.

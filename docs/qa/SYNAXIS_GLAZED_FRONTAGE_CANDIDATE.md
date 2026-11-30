# Synaxis transparent street frontage — candidate generation

Build on the public visitor program (#742) and shelter (#741). Two 3.2 × 1.8 m actual openings centered at x ±4.9 in the front wall, sill .9 m and head 2.7 m; keep the center 2.6 m employee door, gate, columns, ceiling, reception witnesses, and public bench below sill. Opaque front wall is split around the apertures. This is not a glass material over a solid wall.

Scratch-only generator (use installed Blender, existing checkout):
```powershell
& $blender --background --python tools/asset_refinement/gen2_synaxis_ground.py -- --glazed-candidate-out "Z:\NightGrid-Afterhours\Models\SynaxisGlazedCandidate"
python tools/asset_refinement/test_synaxis_frontage_layout.py
```
Set $blender to the existing Blender executable. The output directory must be new and outside the checkout. Produces a separate GLB and machine-readable opaque wall/pane datums. Running without the option retains production geometry. The candidate shell is **not** a deployable scene: transparent panes, mullions, physical barriers and a new lightmap still need staging. Do not copy it over the live GLB or reuse the original .lmbake on changed topology. Scratch bake must preserve witnesses and original threshold; compare native lobby views, desk handoff, day/night exposure, collision and renderer budget. In the final integration remove the opaque decorative entry bays where they overlap real apertures, and synchronize radar/exterior walls. The existing public lobby candidate remains independently usable; double-height lobby requires a separate slab/upper-floor relocation study.

## Scratch bake staging

The generated manifest now records the exact shell SHA-256. Stage a new isolated **opaque-shell** trial using the existing lighting automation:

```powershell
python tools/lighting/automation/prepare_pilot.py --profile synaxis-ground --glazed-candidate "Z:\NightGrid-Afterhours\Models\SynaxisGlazedCandidate" --out "Z:\NightGrid-Afterhours\Models\SynaxisGlazedBakeTrial"
```

The scratch scene uses a distinct shell resource path and regenerates lightmap UV imports; all seven original probes and the 11 receiver names remain. The candidate is hash-checked against its generated manifest and exact dimensional data. This trial measures the revised **opaque envelope**, without production transparent panes or mullions. It is not final lighting acceptance. Run the existing guarded bake runner only after GPU availability and inspect the existing unchanged witness gate; do not overwrite live scene or production lightmap. Native glass/physical collision integration and a matched final bake still follow.

## Native glazing preview

The scratch preparation also writes `scenes/synaxis/glazed_frontage_preview.tscn`. Open it in the isolated Godot editor after import (and again after the opaque bake), not in the production project. It instances the scratch envelope and adds two actual transparent panes, matching pane collision shapes, eight opaque wall collider segments, and five satin-metal frame members per window. The preview is separate from the validated 11-receiver lighting scene; the transparent mesh and frames do not enter that bake. Inspect both sides, confirm the central employee opening remains clear, and check window framing. This is not a full playable scene or a native quality pass. Final live integration must carry the datums into the production collision, replace the opaque decorative façade bays and validate lighting with final geometry.

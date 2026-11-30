# Synaxis transparent street frontage — candidate generation

Build on the public visitor program (#742) and shelter (#741). Two 3.2 × 1.8 m actual openings centered at x ±4.9 in the front wall, sill .9 m and head 2.7 m; keep the center 2.6 m employee door, gate, columns, ceiling, reception witnesses, and public bench below sill. Opaque front wall is split around the apertures. This is not a glass material over a solid wall.

Scratch-only generator (use installed Blender, existing checkout):
```powershell
& $blender --background --python tools/asset_refinement/gen2_synaxis_ground.py -- --glazed-candidate-out "Z:\NightGrid-Afterhours\Models\SynaxisGlazedCandidate"
python tools/asset_refinement/test_synaxis_frontage_layout.py
```
Set $blender to the existing Blender executable. The output directory must be new and outside the checkout. Produces a separate GLB and machine-readable opaque wall/pane datums. Running without the option retains production geometry. The candidate shell is **not** a deployable scene: transparent panes, mullions, physical barriers and a new lightmap still need staging. Do not copy it over the live GLB or reuse the original .lmbake on changed topology. Scratch bake must preserve witnesses and original threshold; compare native lobby views, desk handoff, day/night exposure, collision and renderer budget. In the final integration remove the opaque decorative entry bays where they overlap real apertures, and synchronize radar/exterior walls. The existing public lobby candidate remains independently usable; double-height lobby requires a separate slab/upper-floor relocation study.

# First baked-prop integration — Brickwater

Stage six existing candidates (five subjects, two carton variants) from completed Night 2/3 production into the actual game. No model generation or new bake. Provisional variant 1 selection is solely for a private fitting pass, not visual or legal approval. Uses existing Godot structural report, refinement/source hash and LOD budgets. Reuses carton collision sites with uniform bounded fit and updated box collision, adds non-solid litter and elevated pipe plus two workshop fixtures. No additional per-frame processing. Imported mesh/materials cached after first use; cold load and fit appearance still require measurement.

From the existing Factory checkout after all jobs stop, mount Z: and run WSL Python:
```
python3 tools/asset_refinement/stage_creator_props.py --library /mnt/z/NightGrid-Afterhours/Visual --execute
```
Ignored local .bin files and manifest are included in a local export; do NOT publish that export or force-add files to Git. Launch source or local package with `-- --creator-props --creator-qa-save`. Without flag or verified complete manifest the normal authored art remains. Run native import and `godot --headless --path . --script res://tests/anubis_creator_props_smoke.gd -- --creator-props`; require six placements. Normal clean checkout test expects zero. F10 actual alley/workshop views and F8 cold/warm frame traces; check mounting/orientation, actual scale, clearance, bench overlap, collision and material quality. No claim of native visual acceptance or public rights. Do not upload raw binaries or private package to public GitHub until rights reviewed and selected assets accepted.

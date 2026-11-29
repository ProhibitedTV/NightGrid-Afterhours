# First baked-prop integration — Brickwater

Creator direction (Nov 28): generated assets from commercially permitted pipelines should be committed to Git and exercised in integrated development builds; visual approval is a separate milestone. Only specific rights exceptions, malformed payloads and failed technical gates are quarantined. Do not commit raw concepts, model weights, caches or unrelated imports.

The nine existing baked candidates (eight subjects, two carton variants) retain their source/refinement/import hashes and use fixed alley/workshop locations, bounded fit and existing collision sites. Their manifest's private-candidate-not-approved status is a legacy schema value describing provisional visual acceptance, not a claim that the selected bytes must remain local. No claim of final visual approval.

From the existing Factory checkout, run staging only only if the selected payloads are not already present:

    python3 tools/asset_refinement/stage_creator_props.py --library /mnt/z/NightGrid-Afterhours/Visual --execute

With this branch checked out, stage exactly the ten allowlisted files in assets/creator_playtest_props (nine .bin GLBs and manifest.json), review git diff --cached --stat, commit and push to the PR branch. No force-add, no regenerated meshes and no unrelated .import changes. The Windows export preset already includes these paths.

The assets load by default whenever the complete verified manifest exists; missing payloads retain authored fallback. Use --no-anubis-props for baseline comparison; --creator-props requests strict native smoke with ten placements even if the manifest is missing. QA save isolation remains independent via --creator-qa-save.

Run native import and tests/anubis_creator_props_smoke.gd both normally and with --no-anubis-props. Require ten placements for the normal asset-inclusive build and zero for the baseline. Capture F10 and F8 in actual Brickwater gameplay. Keep the public release decision separate from development integration.

Wave 2: delivered Git library commit 33e6665dd57f24aa8e24a075c5d0905036d7088c; three existing baked models copied by exact Git blob SHA, without NAS or rebaking. Drill press uses LOD1 and a fitted collider above the existing bench; tie plate uses LOD2 at two masonry sites; hose station uses LOD1 above the east alley walking lane. Wall mounts fit the actual masonry plane. Native appearance, orientation and performance still require playtest. Existing alley and storefront regression tests now check the new placements and transformed carton bounds.

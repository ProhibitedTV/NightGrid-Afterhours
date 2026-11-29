# First baked-prop integration — Brickwater

Creator direction (Nov 28): generated assets from commercially permitted pipelines should be committed to Git and exercised in integrated development builds; visual approval is a separate milestone. Only specific rights exceptions, malformed payloads and failed technical gates are quarantined. Do not commit raw concepts, model weights, caches or unrelated imports.

The six existing baked candidates (five subjects, two carton variants) retain their source/refinement/import hashes and use fixed alley/workshop locations, bounded fit and existing collision sites. Their manifest's private-candidate-not-approved status is a legacy schema value describing provisional visual acceptance, not a claim that the selected bytes must remain local. No claim of final visual approval.

From the existing Factory checkout, run staging only if the six payloads are not already present:

    python3 tools/asset_refinement/stage_creator_props.py --library /mnt/z/NightGrid-Afterhours/Visual --execute

With this branch checked out, stage exactly the seven allowlisted files in assets/creator_playtest_props (six .bin GLBs and manifest.json), review git diff --cached --stat, commit and push to the PR branch. No force-add, no regenerated meshes and no unrelated .import changes. The Windows export preset already includes these paths.

The assets load by default whenever the complete verified manifest exists; missing payloads retain authored fallback. Use --no-anubis-props for baseline comparison; --creator-props requests strict native smoke with six placements even if the manifest is missing. QA save isolation remains independent via --creator-qa-save.

Run native import and tests/anubis_creator_props_smoke.gd both normally and with --no-anubis-props. Require six placements for the normal asset-inclusive build and zero for the baseline. Capture F10 and F8 in actual Brickwater gameplay. Keep the public release decision separate from development integration.

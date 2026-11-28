# Night 2 — Morrow Bay Art Department requisition

This is a work order, not finished art, runtime assets or a permission to start while Night 1 is active. The Art Department owns design, reference research, real-scale modeling, material authoring and sound generation. These lists describe what is needed, not the final visual design.

## Deliverables
Five independent district catalogs, each 20 prop subjects + 4 material subjects, two variants: 240 concepts, 200 raw prop meshes, 40 material candidates across all districts. The other work orders request 60 modular architectural components, 20 building assemblies, 12 room programs, 12 botanical variants, 80 SFX and 24 original music cues. Reuse before generating. Counts are requested maximum new neural candidates, not a promise that all will be accepted or all specialist jobs need new production.

## Before execution
Finish existing coastal recovery and queued Synaxis native trial. Use the existing checkout and verified cached models. Inventory NAS and current authored assets for semantic duplicates; catalog ID uniqueness is not evidence of no overlap. Record exact reused source and derivative hashes; if the neural catalog needs omissions, create a new reviewed batch ID/catalog before sealing it (never edit a sealed catalog). Specialist briefs require measured placement dimensions and existing anchor survey (#592); no unreviewed world replacement. Use original art and sounds, no third-party logos or uncleared samples. No new downloads or unqualified workers.

## Executable neural lane
The five catalogs and queue use the existing Factory schema. After all earlier work finishes, review the pinned revision, verify existing environment and guards and use the existing Ubuntu root operator:
```bash
export ANUBIS_PROJECT_NORMALS=1 ANUBIS_BAKE_AO=1 ANUBIS_PREVIEWS=1
# Set ANUBIS_GODOT to the existing verified Linux Godot 4.7.2 binary.
bash tools/asset_refinement/run_queue.sh tools/visual_studio/catalogs/night2/queue-reuse-001.json
```
The current queue stops on a failed batch; do not bypass or mark it complete. Recover individual failures using existing guards/cache and reviewed exception evidence, then resume the same queue. No new scheduler behavior in this PR. Material profiles are provisional artistic estimates, not measured PBR. Run offline tokenizer audit for each selected catalog before launching; fix truncation in a reviewed new revision before sealing. Do not regenerate already-verified outputs merely to change prompts.

## Specialist lane
Read specialist-work-orders.json. The architectural, vegetation, audio and interior leads must translate briefs into their own local production plans and exact recipes. The current visual queue does NOT execute those work orders. Match footprint, circulation, scale, structural plausibility, portal/clearance and existing missions before authoring. Prefer exact Blender geometry for functional modular architecture and animated objects; neural props are candidate static geometry, not door/lift mechanisms. Reuse existing botanical bank, current original music and sound assets when they fit; request new takes only for missing functions. Provide approved rights and source metadata.

## Return package
For each job return status (reused, generated, quarantined, blocked), exact source revision, settings/model rights, raw and derivative hashes, measured bounds, LOD budgets, material assumptions, review views and explicit omissions; preserve original artifacts and ledger. Never conflate completion with approval. Candidate-only NAS; human selects, then native import/visual/collision/performance acceptance on RTX 3060 1080p Forward+; separate integration PR carries only accepted runtime derivatives. No public release.

## Operator handoff
One short instruction to Codex: Execute the reviewed Night 2 work order at its pinned revision using existing environments, reuse verified assets, respect the production locks and guards, and return the evidence. Do not begin until Night 1 is finished and the package is accepted.

## Operator reuse decision, November 28
The original 120-subject request remains recorded. The dispatch queue is now `queue-reuse-001.json` (118 subjects, 236 concepts, 196 meshes and 40 material candidates). Retain existing authored visitor kiosk; defer new industrial window fan until the two existing variants have been checked for mounting/function/scale. Record exact private hashes and source paths locally. This is not runtime acceptance. The two filtered catalogs have distinct batch IDs. Do not launch the original queue or both queues. Fresh CI and quiescent preflight required; prior tokenizer audit covered the original 120 subjects and the remaining prompts are unchanged.

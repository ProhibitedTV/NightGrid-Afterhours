# Orientation replacement work order 001

Eleven rejected runtime derivatives from the 33-model review. Six single-subject neural orders (one candidate each), five exact-dimension specialist Blender orders. Reuse a verified equivalent from the delivered warehouse before new generation. Do not change sealed catalogs, overwrite rejected sources or run alongside existing production. The specialist lane is a requisition, not executed by the neural queue. See orders.json for exact failed blob identities, envelopes, expected axes and failure reasons. Delivery-carton envelope is provisional: match the existing delivery collider before authoring. All assets must meet the single-object, floor contact, signed axis, dimensional fit and in-game/native criteria; a technically valid GLB is insufficient.

When Anubis is idle, review the existing cache and run the offline SDXL tokenizer audit for this new catalog (set ANUBIS_VISUAL_CATALOG and an explicit ANUBIS_VISUAL_OUT ending in visual-reorder-orientation-001). Reject truncation. Review the concept image BEFORE reconstruction; reject multi-view sheets, multiple variants, floating objects, misleading camera tilt, and cropped support surfaces. If no equivalent exists and the new catalog has passed review, use the existing guarded queue:

```bash
export ANUBIS_PROJECT_NORMALS=1 ANUBIS_BAKE_AO=1 ANUBIS_PREVIEWS=1
bash tools/asset_refinement/run_queue.sh tools/visual_studio/catalogs/reorder-orientation-001/queue.json
```

Use existing verified Godot executable and model caches; no new downloads. Return source and derivative SHA256, signed orthogonal views, exact real dimensions, physical contact and native validation. Local operator execution is required; this commit does not start the Anubis workstation.

## Enforced concept review pause
The new catalog opts in to a hash-bound human approval before the mesh worker loads TripoSR. First queue run generates concept images and deliberately stops at reconstruction until all six exact concepts are reviewed. This is an expected pause, not a completed batch. Inspect each concept locally, then run for each accepted candidate using its exact reviewed digest:

```bash
python3 tools/visual_studio/concept_review.py /actual/candidate/folder --sha256 REVIEWED_SHA256 --reviewer YOUR_REVIEWER_ID --confirm-single-object
```

Do not approve a failed concept. Reorder it under a new catalog identity after review, without overwriting the sealed catalog. Rerun the same queue only for approved concepts. Use the existing generation checkout at a revision containing this worker change (see ANUBIS_GENERATION_REPO in the factory script); an older worker cannot enforce this gate. The approval authorizes reconstruction, never runtime promotion.

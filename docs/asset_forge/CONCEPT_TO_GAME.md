# From concept to playable asset

The creator chooses the design and later judges the implemented game. These decisions are independent. A generated image supplies direction only. Authored geometry, textures, rigs and native captures each need their own evidence.

1. **Idea.** Identify an existing address, gameplay purpose and limitations. Open an issue with the [brief template](CREATIVE_BRIEF_TEMPLATE.md).
2. **Concept alternatives.** Explore original designs with the creator in ChatGPT. Label generated references and store each available image under `docs/art/concepts/<id>/rNN/`. Record its original filename, SHA-256, origin and rights. Keep rejected options. Never overwrite an earlier revision.
3. **Creator selection.** Record the exact selected image and feedback. An unavailable image blocks selection. Do not infer consent from a general style target.
4. **Approved brief.** Commit the dimensions, views, collision, budget and acceptance cameras. Obtain explicit approval of this revision before modeling the selected design.
5. **Source modeling and assembly.** Codex reads the approved revision and checks each referenced file and hash. Stop the affected asset on missing evidence. Keep editable sources separate and report the issue, revision, export options, output hashes, measurements, blockers and decisions needed. A preview from Blender must be labeled accordingly.
6. **Godot integration.** Verify sockets, collision, navigation, lighting, material response, lifecycle and Windows export on a dedicated branch. Record the integration commit in the review.
7. **Native captures.** Store unedited in-game images and camera metadata in a separate `docs/screenshots/<id>/rNN/` review set. Compare matched day, night and reflection-disabled views. Include F8 traces and interaction results. Keep failed comparisons.
8. **Creator decision.** The creator approves the exact implementation, requests changes or rejects it. Record the decision with the tested revision and evidence. For revisions copy the brief forward and link back to the prior captures. Design changes return to selection. CI cannot issue native approval.

## Brickwater example, BW-REPAIR-01 r01

Status is blocked at concept review. The November 22 original alley image and generated alternative have no verified committed reference paths or hashes for this brief. Request both originals and a selection before using them. [Existing gameplay comparisons](../art/brickwater-consolidated/README.md) document an earlier implementation independently.

The proposed study concerns the industrial service frontage at Night Shift Repairs, parcel (-2, 1), local origin (-87, 0, 87) in Morrow Bay. Preserve the repair counter approach and overhead clearances. Survey the doorway, drainage and shop bay before specifying dimensions. Match the existing camera manifest at noon and night, walk through the entrance and return, then repeat with reflections disabled. Decisions on the reference, dimensions and final native result are pending.

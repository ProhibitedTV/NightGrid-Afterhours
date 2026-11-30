# Seated motion reuse inventory

Use the existing read-only character reuse auditor to identify source paths and hashes. Then inspect explicitly selected existing GLBs (including exact private payloads when available) with:

    python tools/asset_refinement/audit_seated_motion.py <existing-model.glb> <another-existing-model.glb>

The command reads only; it does not generate, stage, publish, change model pins or invoke Godot. It deduplicates exact payload hashes and reports clip name hints, actual animation duration and nonconstant joint-key evidence, bilateral arm coverage, and a conservative rest-hierarchy fingerprint. Quaternion sign flips alone do not count as motion. Unsupported cubic tracks are not counted. A matching rest hierarchy is not proof of equal inverse bind matrices, skinning, or retarget compatibility. A typing name and moving arm joints are not proof of seated posture, contact, or identity. Review actual native motion against the measured chair and keyboard targets before promoting any animation. Reading, device interaction, drinking and conversation use the same evidence format. No private files are needed in CI; synthetic fixtures exercise actual accessor bytes.

Run only in a separately approved maintenance window after the frozen campaign. Existing asset-refinement unit discovery includes the new tests. No runtime geometry, accepted lighting, or campaign changes.

# Selective HQ matched-candidate delivery

After a reviewed campaign completes, choose one validated job explicitly. Do not copy its EXR alone, or bind a lightmap to the live MultiMesh hierarchy.

```
python tools/lighting/automation/deliver_hq_candidate.py --campaign <campaign-dir> --job floor-1 --revision <40-character-campaign-revision> --godot <existing-engine-exe> --out <fresh-review-dir>
```

The tool checks the ledger, selected attempt, evidence, archive, original input manifest, engine and checkout pins. It copies the matched baked scene, atlas binding, textures, imported source geometry, dependency scenes and original independent validator to a new isolated project. It excludes the bake plugin, performs a fresh headless import and baked receiver validation, and records delivery hashes. Godot may rewrite importer metadata during import; changed presets are recorded and independent reload is required, not asserted identical to original staged metadata. This is a review-only handoff, not runtime promotion or a new bake. No automatically uploaded Git assets. Failure preserves the output for diagnosis. Run only tonight after native evidence exists.

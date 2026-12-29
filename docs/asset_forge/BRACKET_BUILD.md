# Rebuild the service bracket

This is a development proof of tooling for #177. It has no live placement or design approval. The recipe models a flanged service bracket with a 96 mm open bore and rolled shoulders. The wall mount is at the local origin and the pipe socket is 90 mm in front of it. Blender uses Z up. The export uses Godot metres, Y up, +Z forward. The outer envelope is 380 × 240 × 90 mm. The 64-section profile connects each of twelve rings including the inner bore. UV strips follow the bands. The seed varies the alloy roughness.

Run these commands from the repository root.

```text
python tools/asset_forge/build.py --check
python -m unittest discover -s tools/asset_forge -v
python tools/asset_forge/build.py --blender blender
```

Supply an absolute executable path when Blender is outside PATH. The workstation recipe requires 5.3.0. The alternate LTS command adds `--pin 4.5.0`. Each pin is compared against itself. The runner records the effective recipe, requires the exact version, starts two independent factory sessions with script auto-execution disabled and compares their exported bytes before recording a candidate. It uses only the checked-in recipe and fixed entry point. Authoring needs no network, local image library or credential.

Check the saved GLB and receipt under `qa-output/asset-forge/<receipt digest>/`. A matching prior receipt is reused. A conflicting output fails verification. Keep development work in that ignored directory. A Blender preview belongs in a review artifact under its own label. A candidate is eligible for review after its build checks pass. Follow the [brief workflow](CONCEPT_TO_GAME.md) before changing the game.

## Workstation result

Two exports on Windows using Blender 5.3.0, build 02f0899d78e3, produced the same 153,272 bytes and SHA-256 `361d657e8b602de49c2a1335d7a72115abf33a53360b4affe306b187143e47c9`. The structural check found 1,536 triangles, 2,970 vertices, one material, the expected wall and pipe sockets and matching bounds. The runner also checks the exported alloy roughness and metallic factors against the recipe. See [the receipt](service-bracket-receipt.json). These observations cover the workstation pin. They leave artistic selection, deployment and native approval open.

# Morrow Bay public residents

These six game meshes derive from the five shipped MakeHuman characters exported with Ara 0.13.0 at revision `9d3b9f9933cbeb9529630a270ffc7fe01bd05511`. [The manifest](manifest.json) pairs each original and derivative by SHA-256. The unchanged hero GLBs remain the source of the original UVs, materials, weights and locomotion. Each resident uses Blender 4.5.17 LTS and MPFB 2.0.18 facial targets, garment and hair changes and a simplified body. These are variants of existing adult templates. They still share the short04 hair family and two main cuts of jacket.

| Export | Template and age parameter | Clothes and associated texture sets |
| --- | --- | --- |
| rigger | Morrow Courier, 33 | Techwear jacket, cargo trousers, fingerless gloves, scarf, boots. Pack and dispatch patch removed |
| technician | Eli Brooks, 34 | Techwear jacket, cargo trousers, leather sneakers, laces and soles |
| clerk | Nina Bell, 37 | Suit jacket and trousers, shirt and tie, oxfords |
| agent | Nina Bell, 37 | Same outfit, second face, silhouette and dyes |
| dispatcher | Mika Torres, 39 | Suit jacket and trousers, shirt and tie, oxfords |
| surveyor | Owen Pike, 46 | Suit jacket and trousers, shirt and tie, oxfords, grey hair |

## Rights and asset boundaries

* [MakeHuman and MPFB core assets](https://static.makehumancommunity.org/about/license.html) use CC0 1.0. This includes hm08 geometry and UV lookup, chin width, bilateral cheek volume, nose width, skin and roughness, brown eyes, eyebrow001, eyelashes01, short04 hair and their maps. The asset authors are Data Collection AB, Joel Palmius and Jonas Hauquier. MPFB code stays in the local extension.
* The garments in the table include their fasteners, trims, soles, straps, normal and albedo maps. Ara output includes generated `gen_*` fabric and footwear sets and `look_*` skin details. See the [export terms](https://ara3dgen.com/terms/), [upstream notices](https://github.com/olatunde85/3d-gen/blob/9d3b9f9933cbeb9529630a270ffc7fe01bd05511/scripts/ASSETS_LICENSE.txt) and [shipped source ledger](../courier/SOURCE.md). Use these character derivatives in the game, including commercial builds. No separate grant for reselling source packs is asserted. The Blender dyes and actor controls are NightGrid work.
* Idle and Walk retain the donor motion. The other two clips retarget the head, neck and waving arm rotation deltas from [tevy Casual Walker v1 LOD1](../pedestrians/SOURCE.md), CC0 1.0. No tevy geometry is used. Ara's [retargeted gait](https://ara3dgen.com/docs/animations/) uses [CMU motion capture](https://mocap.cs.cmu.edu/). Keep these motions in the game and do not resell motion data separately. The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.
* No third-party wardrobe downloads, voice assets, private bank files or private cinematic cast files are used. Every embedded image, primitive and animation is covered by its GLB digest. The four named Synaxis profiles and export receipts are in [synaxis_staff](../synaxis_staff/).

## Rebuild from repository root

Pass the installed MPFB extension directory containing `blender_manifest.toml` and `data`. The authoring job reads its core data directly without enabling add-ons or changing preferences. It checks the source hashes, recovers hm08 indices from unambiguous UV corners, projects signed target deltas before decimation, and keeps the four strongest normalized influences. Godot 4.8 generates mesh LODs and tangents from the committed GLBs. Ignore extracted texture copies during staging.

```powershell
& $blender -b -t 4 --factory-startup --python-exit-code 1 -P tools/art/author_residents.py -- $mpfb
& $python tests/test_resident_assets.py
& $godot --headless --path . --import
& $godot --headless --path . --script res://tests/resident_cast_smoke.gd
```

Run the smoke in an isolated profile as described in [population QA](../../../../docs/RESIDENT_POPULATION.md). Check new hashes and review faces, clothing, stride, hand contacts and seated positions before replacing the approved game files.

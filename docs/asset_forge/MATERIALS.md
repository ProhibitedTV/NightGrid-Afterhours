# Brickwater material preparation

## Repeat the offline build

Use Godot 4.8 and Python 3.11+ at the repository root. The checker verifies registered files and hashes against the CC0 records. No network, editor import of the derived maps, model downloads or third-party Python packages are needed.

```text
python tools/asset_forge/catalog.py
godot --headless --path . --script res://tools/qa/forge_materials.gd -- --forge-build
python tools/asset_forge/verify_maps.py --live
python -m unittest discover -s tools/asset_forge -v
```

The [workstation receipt](brickwater-materials.json) describes the [brick and painted metal scans](../../assets/pbr/polyhaven/SOURCE.json). Three Windows builds gave the same report SHA-256 `b0654a4151c60a8b84a8c8582871f1ff7757a05d8f8eb05e014f479d5ed7fdd6`. The report lives in `qa-output/forge-materials` beside nine content-addressed PNGs. Duplicate source and channel pairs share a conversion. Matching outputs reuse bytes and a damaged output fails verification. Check results per engine and platform, since PNG encoder versions can differ. Keep the verified 2K files for hero work. The ordinary candidates are 1024 × 1024, with no new per-building texture copies.

## Channel contract

- Base color uses a 2 × 2 linear light average and returns to sRGB. Use the Godot source_color hint only on base color here. No light, shadow or surface wetness is painted into the scan.
- Tangent RGB uses the supplied OpenGL +Y orientation, filtered and normalized. Use hint_normal, keep Y inversion disabled and generate normalized mip levels. Keep the existing orientation correction on the opposite face of the alley.
- ORM is linear. R is ambient occlusion (neutral 1), G is roughness, B is exposed metal (neutral 0). Brick and paint are dielectrics. The existing service shader independently selects the bare alloy slots. Preserve its material IDs. A caller can supply registered, co-sized scalar maps to pack_masks. Allow metal only for an explicitly exposed metal substrate. Optional height and emissive intensity occupy a separate linear RG texture. Missing inputs have zero intensity and need no extra texture.
- Architecture and props can share the 2048 × 1024 trim set. Map brick to the left and plate to the right. Sample at pixel centers in [16.5, 1007.5] within each tile and offset the second tile by 1024. Both axes have 16 px replicated gutters. Clamp atlas coordinates, limit the trim lookup to mip 4 before the border collapses, and use separate repeating maps for long or distant walls. The masonry UV scale remains 0.4 repeats per metre and the metal uses 0.72 times the authored UV.
- For optional authored high-to-low work use [the existing Blender refinement tools](../../tools/asset_refinement/refine.py) with --project-normals and --bake-ao. Run `blender --background --factory-startup --disable-autoexec --python-exit-code 1 --python tools/asset_refinement/smoke_blender.py` to check them. The 5.3.0 synthetic fixture passed both bakes and resume. No height, AO or metal was inferred from photograph brightness.

The assignments use the Godot 4 spatial shader conventions from the 4.7.2 target. Actual execution used the project's 4.8 build. The game keeps its original textures.

## Native Godot comparison

Set URBAN_OUTPUT to an absolute directory below qa-output/urban and APPDATA and LOCALAPPDATA to its roaming and local subdirectories. Launch Godot with `--path . --rendering-method forward_plus --rendering-driver vulkan --resolution 1920x1080 --windowed --borderless --audio-driver Dummy --script res://tools/qa/forge_review.gd -- --forge-review`. Inspect review.json, the CSV files and the unedited JPEGs. The script duplicates the two source shaders for seven fitted meshes. It substitutes a local film value on both sides of the comparison and changes roughness sampling to G for the 1K copies. Original bindings and SSR state are restored. The trim sheet has separate channel and border tests. The in-scene comparison uses repeating maps.

Windows, RTX 3060, seed 834726, 1920 × 1080, 65° at (-86.2, 1.65, 82.55) looking toward the repair desk. Each cell gives GPU median and wall-clock p95 in ms for 120 samples. These are consecutive views from one camera with a live neighborhood. Dry uses local film 0 and wet uses 0.8.

| Time and reflections | Original 2K | Shared 1K |
| --- | --- | --- |
| 12:30 dry, SSR | 4.05 / 23.42 | 4.21 / 20.17 |
| 22:06 dry, SSR | 4.57 / 17.30 | 4.56 / 25.09 |
| 22:06 wet, SSR | 4.60 / 26.53 | 4.40 / 26.90 |
| 22:06 wet, SSR disabled | 3.98 / 14.13 | 4.01 / 19.74 |

The brick courses and signage aligned across both versions. Wet masonry darkened with reflections disabled. Fine surface detail needs closer inspection before replacing a hero surface. The variable frame times provide no clear speed advantage. The standalone capture tool reported an ObjectDB warning at shutdown. No creator approval or deployment is implied.

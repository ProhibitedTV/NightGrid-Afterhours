# First shift storefronts

These are original project designs. The shop lettering, crescent logo, prices,
packing labels, equipment and fixtures were made for Morrow Bay. No vendor
meshes, photos of stores, downloaded signs or generated speech were added.
Project-authored work follows the repository license.

From the repository root, use Python 3.11 with Pillow and Blender 5.3.

```text
python tools/art/paint_first_shift.py
blender -b --factory-startup --python-exit-code 1 --python tools/art/author_first_shift.py
godot --headless --path . --import --quit
```

| File | Site and scope |
| --- | --- |
| coffee.glb | Lantern Cup street frontage and retail ledges around the existing doorway |
| bar.glb | Coffee serviceware in the existing playable café |
| moon.glb | Moon Noodles kitchen, canopy, serving counter, equipment and timed shutter |
| freight.glb | Freight Control receiving point, lamps, terminal and pallet bays |
| counter_print.png | Shared 2048 × 1024 sheet with mipmaps for print and wayfinding |

The model script builds in metres and batches by finish within each address.
Bevels, cut profiles, assembly joints and vessels use geometry. UVs and
vertex colours carry the scanned finishes and artwork. The glTF importer
creates mesh LODs. The game keeps existing collision, interaction anchors,
business clocks and light pools. Print and fixture lenses cast no shadows.
The steam effect runs only at an open, nearby counter and culls at 19 m.
The fit-outs cut off at 110 m. These files contain no gameplay scripts or
baked time-of-day lighting.

## Existing dependencies

- [DejaVu Sans Condensed Bold](../../../art/synaxis/DejaVu-LICENSE.txt) supplies the lettering in the raster atlas.
- [Poly Haven CC0 veneer and tiles](../../../pbr/synaxis_breakroom/SOURCE.json) supply black walnut veneer 02 and long white tiles diffuse, OpenGL normals and packed occlusion and roughness.
- [Poly Haven CC0 blue metal plate](../../../pbr/polyhaven/SOURCE.json) supplies the metal normal and roughness maps. See `scripts/first_shift_fit.gd` for the exact bindings.
- The [public residents](../residents/SOURCE.md) provide the technician and rigger rigs. Cato uses the existing fabric shader for a dock uniform.
- Existing stall ambience, pickup and delivery events retain their gameplay triggers. No new spoken lines or audio assets are required for the fit-outs.

This provenance records dependencies. It grants no additional redistribution rights for the rest of the game.

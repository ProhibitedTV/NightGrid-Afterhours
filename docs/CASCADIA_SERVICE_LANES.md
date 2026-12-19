# Cascadia arrival blocks

This package covers the six outlying road destinations reached in Cascadia Assembly. Their existing turns, crane yards, active walkers, motor pool, signs, weather clock and regional save key stay with their current owners. The road graph places each town at the centre of a 52 m turning apron. Its 42 m shop rows are on two sides of that apron, except at Ironhaven where the through road separates the two businesses. These are closed street exhibits. They add no enterable rooms, simulation, dialogue or audio triggers.

## Survey at 8787df3c and changes

The old arrangement selected the finish from the length of the town ID. It filled 20 rear parcels with copies of complete retail façades. Three profiles served all 52 plots. [The frontage register](../scripts/cascadia_roads.gd) now pairs each business with its shell and places the second rank on measured terrain.

| Site and centre X, Z in metres | First concern | Intervention on the existing pad |
| --- | --- | --- |
| Ironhaven 3400, 300 | Identical brick buildings flanking the Silica turn | Keep Port Dispatch. Convert the lower Shift Canteen mill with a folded roof and preserved flywheel displays. |
| Silica Valley 2500, 6300 | Lab 04 looked like a holiday lodge | Setback research wings, external solar fins, rooftop exhaust, sealed wafer instruments and a pair of service plants separate this edge from the older transit frontage. |
| Redwood Heights −500, −3200 | More full shop windows behind the trail supply row | Three low timber duplexes and an outfitter workshop with a separate loading face. |
| Ashford 4000, −1800 | Back lanes duplicated the commercial square | Three masonry residences with stair lanterns, a small machine hall and converted studio and print buildings. |
| Saltmere 200, 3700 | The market and smokehouse backed onto unrelated tall retail | Split-roof dwellings behind the inn and waterfront, loading bays and a louvred plant behind the cold store. |
| Delta Junction 6800, −800 | Freight and union operations shared the same skyline | Paired sawtooth workshop roofs around Union Hall, low production space, a plant enclosure and a taller lodging block. |

The public door datum, 14.28 m shop pitch, 12 walking strips and apron limits are retained. Secondary frontages occupy the former ±10.5 m axes, with footings 46.5–47.0 m from the square centre. The tighter service envelope leaves a pedestrian route at 39.1 m. Ironhaven has no added second rank. The existing High Street owner reuses one double-sided static triangle shape per building profile.

## Geometry and materials

[Blender source](../tools/art/author_service_lane.py) uses BMesh for chamfered castings and the [shared ground floor](../tools/art/author_high_street.py) and metre-space glTF writer for the remaining assemblies. The [receipt](../assets/models/nightgrid/high_street/service_lane.json) records source and model digests. Blender 5.3 produced a 2,212,692-byte geometry-only GLB containing six reusable meshes with 31,550 source triangles. The [import](../assets/models/nightgrid/high_street/service_lane.glb.import) requests Godot's generated LODs, tangents and shadow meshes. There is no authored distant HLOD, bespoke lightmap or new scan bake.

The shared [surface owner](../scripts/high_street.gd) binds existing CC0 [brick, bitumen and metal](../assets/models/nightgrid/crane_gear/SOURCE.json), [white plaster](../assets/pbr/synaxis_architecture/SOURCE.json) and [walnut](../assets/pbr/synaxis_breakroom/SOURCE.json). The original wood slot and the timber finish share the same walnut scan. That veneer is a provisional finish on exterior joinery. The UVs project from local axes at 0.33 tiles per metre before material adjustment. Plaster repeats every metre, wood every 1.5 m. Packed red AO and green roughness share a texture. The three exterior light temperatures use the existing Night Lighting twilight factor. Display lighting and occupied panes share an exterior material, so their emitted intensity still changes together. Interior pendants stay independent.

The six profiles load on first regional use. They remain in the High Street cache with the other Assembly buildings. At full detail the original placements used 14 Lodges, 14 Arcades and 24 Foundries. The new placements use 7 Lodges, 9 Arcades, 6 Foundries, 8 Exchanges, 2 Research wings, 6 Duplexes, 5 Residences, 5 Machine Halls and 4 Air Plants. This changes the sum of placed source triangles from 456,132 to 347,062 and glTF primitives from 648 to 496. These are offline counts. More unique profiles require additional mesh and collision storage. Native residency, frame intervals and visual review must be assessed separately.

## Checks

Use a fresh isolated Windows QA profile and an imported Godot 4.8 project.

```powershell
py -3.11 tests/test_service_lane.py
& $godot --headless --path . --script res://tests/service_lane_smoke.gd -- --cascadia-assembly
```

The Python check reads the GLB's accessors, hashes, bounds, UV areas and normals. The live scene check probes shop thresholds, exposed slab corners, 396 public and 370 service clearances, shared collision shapes, finish channels and exterior versus indoor light response. Inspect the display cases obliquely, the side alleys, the edges of both rows and skyline transitions in motion. The straight apron layout, repeated bays, unpaved service ground, missing specialist interiors and lack of separate upper-floor occupancy schedules remain visible limitations.

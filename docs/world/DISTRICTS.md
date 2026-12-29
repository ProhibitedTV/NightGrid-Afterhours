# Architecture production guide

Use the [approved November environment target](../APPROVED_WORLD_FIDELITY_TARGET.md) for photographic materials, wet pavement, grounded infrastructure, depth and practical lighting. The older World Bible supplies geography and narrative. The original reference binary remains absent from this checkout. Keep concepts and creator decisions in the [brief workflow](../asset_forge/CONCEPT_TO_GAME.md).

## First site

Start at parcel **-2,1:0** in [the survey](atlas-v1.json). The western lot reserves 15.7 × 27 × 25 metres in XYZ. Its public plane starts at (-97.5, 0.15, 72.12). Night Shift Repairs has an independent entrance facing east at (-89.65, 0.14, 87.90). Preserve the 1.10 × 2.29 m opening, inward room, counter anchor (-92.78, 1.08, 87.11), swing, queue and service interaction. The eastern wall belongs to Furnace Skewers. Keep the through-route, task lamp, high cable clearance and existing receivers. Review the service wall, then the paired bay, then the return to the adjoining street. No other parcel is authorized to move.

Existing owners include `brickwater_envelope.gd`, `brickwater_alley_architecture.gd`, `brickwater_storefront.gd` and `brickwater_shift.gd`. The workshop and hinged leaf live under `assets/models/nightgrid/night_shift_repairs/`. Preserve the imported modular facade, cables, fire escape and HVAC and their source records. The native [service comparison](../asset_forge/VALIDATION.md) records the current surface response.

## District families

Read [the baseline section triples](families-v1.json) as storefront, typical upper floor and roof treatment. Actual variants in the atlas take precedence. Each direction below describes work to develop and review.

| District | Existing reference | Direction for the next brief |
| --- | --- | --- |
| Brickwater | Night Shift Repairs, Dock 9, Steel and Loft bays | Deep masonry returns, painted steel lintels, rain streaks at fixings, warm task lamps and a legible service address. Keep the roof stair and drainage physically connected. |
| Glassline | Helix Espresso and Synaxis | Recess the glass behind alloy fins. Give each mullion a real section, show occupied interior depth and screen plant above the parapet. Preserve public lobby and story checkpoints. |
| Vesper Market | Lantern Cup, Threadline and Lantern Garage | Keep the widths of fabric awnings, market doors and driveway distinct. Use worn ceramics and individually mounted vendor signs under the eaves. Preserve the adjacent home entry. |
| North Quay | Quay Standard and Marine stacks | Salt haze on glazing edges, sealed joints, wind baffles and accessible plant. Leave the tramline and public frontage clear. |
| West Docks | Crane & Gear, Dock Watch and the shutter frontage | Use freight openings, corroded fasteners, roof monitors and practical work lights. A shutter on a closed shell remains visibly closed. |
| Afterhours | Blue Hour, Nocturne and Hotel stacks | Deep entrance reveals, light traps, wet stone thresholds and a quieter hotel rhythm upstairs. Keep the real vestibule and sightline into the room. |
| Horizon Gardens | Eastside Fire 4 and Garden stacks | Match planter depth, root space, overflow drains and pale masonry. Preserve rescue access and park approaches. |
| Southworks | Municipal Works and the South Bus Works frontage | Give service panels, ribbed steel and stair enclosures a consistent structural grid. Preserve the road edge, depot turning space and tested prop contacts. |

## Owners and budgets

The shared shop kit is `assets/models/nightgrid/shop_row/row.glb`. `scripts/shop_row.gd` selects the upper course, roof and leaders. `scripts/walk_in_lot.gd` owns the doorway, accessible levels and mass collision. Earlier frontages still use `scripts/city_details.gd::_build_building` and the Vesper window assembly. The garage uses the scripted shell in `scripts/starter_garage.gd`. Dock Watch uses `scripts/central_exchange_frontages.gd`. Preserve these provisional paths until replacements are integrated and reviewed. The inventory lists the principal resource or script for each site, without copying source packs.

The family table assigns proposed review ceilings per replacement exterior, excluding the separate public interior and independent street props. The shared row target is 54,000 near and 8,500 distant triangles with eight material slots. Bespoke exteriors target 76,000 and 11,000 with twelve slots. Earlier background shells target 32,000 and 4,000 with six slots. Start with a 2,048 pixel texture edge and share matching finishes. Record any exception with measured VRAM cost, draw counts, shadow cost, streaming distance and approval. Preserve the near silhouette and doorway at all playable distances.

Require authored UVs, licensed source hashes, normal and roughness maps, consistent material scale and practical light sources. Review noon, night and wet conditions in matched Windows Forward+ captures, including walk-up, entry, reverse, moving vehicle and LOD transitions. Measure frame time distributions and memory through multiple load and unload cycles on the RTX 3060. A structural check cannot establish visual quality or approve an asset.

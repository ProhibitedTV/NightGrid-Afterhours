# Morrow Bay v3 redevelopment — implementation sequence

Track existing #198, #199, #203, #592 and #593; do not duplicate their backlog. The current playable 464 m square, 64-cell layout is an engineering baseline, not the final city scale. Keep accepted HQ lighting, exact cast pins, progression and frozen overnight campaign intact. No Anubis execution as part of this branch.

## Slice 01: street identity foundation (this PR)
A versioned read-only registry of the 81 actual v2 junctions, 144 undirected street segments and 288 directed incidences. Uses the original coordinates and closure IDs and preserves neighbor tie order. Closure routing and displayed closure segments now consume the registry adapter. The original free-route algorithm remains an oracle. Test exhaustive edge and directional adjacency parity plus existing closure route fixtures. This is a centerline registry, not lane geometry, a street replacement or a measured performance gain.

## Slice 02: exact live-city anchor and footprint survey
Collect actual city-world metre coordinates and stable identity for all existing venue doors, property/garage entries, transit stops, rail columns, street service sites, mission triggers and recovery/spawn points. Derive occupied solid footprints from actual scene collision and report proposed road/parcel conflicts against the existing offline morphology study. Survey the complete city without keeping every parcel resident simultaneously. Publish deterministic reports and test invalid/missing/duplicate references.

## Slice 03: one physically rebuilt ordinary block
Select a surveyed low-risk block, not a story anchor or transit throat. Share a single authored parcel placement record between collision and facade stages, doors, furniture and signage. Author varied setbacks, a real service alley, a courtyard or podium, ground-level activity, correctly scaled curbs and accessible entrances. Preserve existing street and cell keys until the intersection pilot. Reuse verified catalog assets first; commission missing pieces only against measured dimensions.

## Playable branch study

[North Quay Tideway](MORROW_BAY_TIDEWAY.md) opens two roadheads and a graded landing with `--tideway-pilot`. It preserves the inland lots, measures the existing junctions and keeps the regional plan and default save separate. See the study for test coverage and frame-time limits.

## Slice 04: one irregular collector intersection
Use the proposed v3 graph with explicit centerlines, lane directions, legal turns, crosswalks, sidewalk continuity and grade. Keep existing 58 m cells as spatial buckets independent of topology. Migrate one consumer at a time: route/minimap, closure routing, police, road/collision/audio, traffic/signal, pedestrian and transit. Verify route and physical sweeps, no unregistered crossings, existing anchor reachability and no visual-only road distortions. The old authored-grid route remains the comparison oracle until parity. Do not activate speculative topology in the shipped layout.

## Slice 05: district redevelopment and coherent geography
- Glassline: corporate redevelopment podiums, plazas and transit-oriented mixed use; preserve the actual Synaxis approach and campaign.
- Brickwater: historic industrial workshops, narrow lot rhythm, service lanes, residential conversions.
- Vesper Market: fine-grained storefronts and walkable market lanes.
- North Quay / West Docks: working waterfront, warehouses, quay streets and rail/freight approaches.
- Afterhours: mixed-use entertainment, residences above venues and grounded nightlife streets.
- Horizon Gardens: real grade-aware hillside streets, stairs and planted courtyards.
- Southworks: civic, service and working residential streets rather than repetitive tower blocks.

Connect districts with an inherited diagonal commercial corridor, curved coastal routes and topography-constrained local streets. Design from fictional urban history, not direct copying of real geography. Final boundaries, widths and terrain must come from survey and playability evidence, not a promise of a larger empty map.

## Slice 06: regional expansion
After the Morrow Bay v3 physical pilot, new-format save schema (#200), native acceptance and city residency ownership, test one bridge/corridor toward a sparse Ironhaven destination. Reuse shared gameplay systems and preserve vehicle, inventory, time and progression. No preload of all seven settlements. Historical pre-alpha save migration is waived per #200; reject incompatible files clearly and never overwrite them silently.

## Gates per slice
Actual native Godot frame evidence, capsule and vehicle clearance, contact for solid furniture, no broken doors, stable identities and progression. Compare cold/warm 1080p Forward+ p95/p99/max, CPU/GPU, active cells/actors, draw calls and RAM/VRAM on RTX 3060; 60fps remains target not proven performance. Changes to accepted lighting must be isolated as separately approved bakes; no automatic asset promotion or campaign edits.

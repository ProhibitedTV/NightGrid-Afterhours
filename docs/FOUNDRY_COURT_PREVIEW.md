# Foundry Court preview: the first V3 parcel

This in-game pilot joins the existing lane between two Afterhours storefronts to a small court on block (0,2). It adds inset paving, drainage channels, readable signage, lighting and solid seating and planters. The realism pass uses the bundled photographic clay brick on lane and rear elevations, segmented stone plinths, surface-mounted rain leaders and electrical conduit, framed louvers, inset drain grates, and shuttered former service bays. Bench fixings and bollard anchors are modeled rather than painted. The upper side and courtyard elevations have framed glazing, masonry bands and deep sill profiles. The service dumpster is visually rebuilt with two ribbed lids, weathered steel rails, wheels and a district service stencil. Its original collision boxes and east-side bypass remain. Both existing shop entrances, street centerlines, curb access, bus stop 4 and the Southworks Circuit remain. The nearby dumpster remains too; pass it on its east side.

This pilot is **off by default** and does not alter the v2 road geometry or campaign. Use a disposable QA profile. From the project root, launch straight into the lane with native rendering:

```sh
godot --path . --script tools/check_lantern_court.gd -- --lantern-court-pilot --court-play
```

For a non-interactive collision check:

```sh
godot --headless --fixed-fps 60 --path . --script tools/check_lantern_court.gd
godot --headless --fixed-fps 60 --path . --script tools/check_lantern_court.gd -- --lantern-court-pilot
```

The wrapper uses the real game scene and player capsule to test eight route segments, ground rays, the neighboring shop nodes and bus stop position. Pilot-only checks confirm bench collision and no new colliders in the race-start area. Tests are for this route, not the entire district. The optional capture path requires native rendering and writes five unmodified game viewport frames (entry, courtyard, service prop, bench detail, and approach) when `NIGHTGRID_COURT_CAPTURE_DIR` is set to an existing absolute directory. Append `--court-wet` after `--` for the same views in rain at dusk. The decoration uses thirteen instanced façade and courtyard batches, plus the service prop; this is a geometry budget, not a measured frame-rate gain. No performance target has been certified for this new parcel.

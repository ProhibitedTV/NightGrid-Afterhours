# Central Exchange storefront-density pilot

The default game is unchanged. Supply `--central-display-density` as a Godot user
argument (after `--`) to dress the two existing walk-in display bays in the
actual city. This is a small composition test, not a new store, citywide art
replacement, or performance claim.

Dock 9 gets an after-shift provisions campaign and counter list. Blue Hour gets
an event sound-check card and service intake graphic. The four designs are
original authored SVG, rasterized as one 1024×1024 atlas; the included source uses
DejaVu Sans (already attributed in `assets/art/synaxis/DejaVu-LICENSE.txt`).
Regenerate with `inkscape assets/art/central_exchange/shop_bay_campaigns.svg
--export-filename=assets/art/central_exchange/shop_bay_campaigns.png`.
No imported storefront or surface provenance changed.

Each real storefront adds one static opaque surface only when opted in. Its two
prints sit at different depths behind the existing glazing and outside the
2.84 m pedestrian door. They share an atlas and material; the atlas is loaded
on demand, the mesh has no children, shadow casting and GI are off, and the
original chunk owns its lifetime. No collision, dynamic light, traffic,
spawner, navigation, or save changes. These are 3.35 m-deep, furnished public
vestibules with original shelves/counters and real pooled ceiling lighting, not
whole shop floorplans or staffed/interactive retail systems.

## Review on Windows / RTX 3060

In a disposable checkout and separate test user data, run the same official
4.8 Forward+/Vulkan build both times. Set `CENTRAL_DISPLAY_OUT` to an absolute
review directory with write access. Capture both takes:

```text
godot --path . --audio-driver Dummy --resolution 1920x1080 --script res://tools/capture_central_display_density.gd
godot --path . --audio-driver Dummy --resolution 1920x1080 --script res://tools/capture_central_display_density.gd -- --central-display-density
```

Both runs use the real playable scene, same two oblique sidewalk viewpoints,
and the same noon and dusk times. Judge readability through window reflections,
typography and fit with neighboring signage, depth as the camera moves, and
whether dusk looks like printed artwork rather than a backlit billboard. Walk
both entrances and take a drive-by in both modes before enabling by default.
Add `--review-shop-interiors` after `--` in each capture command to include
actual eye-level room views, without moving the geometry or lighting.
Check capture viewport dimensions, shadows, and presentation timing; this
headless smoke alone cannot qualify the visual/performance change.

```text
godot --headless --path . --script res://tests/central_exchange_walk_in_shops_smoke.gd
godot --headless --path . --script res://tests/central_exchange_walk_in_shops_smoke.gd -- --central-display-density
```

## Walk-in acceptance for future frontage work

Do not count a visible door or a ray through an opening as an enterable building.
An actual character must reach furnished space from a sidewalk using normal
input, stay grounded, stop at solid room boundaries, walk back through the same
threshold, and be able to exit from a restored indoor save. Verify remaining
physics, nearby lights, traffic and chunk lifecycle. Establish each building’s
real collision/display datums rather than copying these two storefronts'
dimensions into another site. This smoke drives the production controller for
Dock 9 and Blue Hour, tests a normal exit, applies an indoor snapshot, and
drives a second exit without teleporting during either walk.

## Separate room-design phase before production adoption

The existing 2.84 m × 3.35 m footprint is an accessible furnished vestibule,
not a credible full sales or service room. One broad public room per frontage
should be finished and native-reviewed before either window treatment is
enabled in the game. Keep the current door, façade/glass bays, parcel coordinates,
recessed lettering, curb space, traffic and world-layout ID.

Use the existing 2.84 m-wide opening as a narrow throat for the first 1.3 m
behind the façade. Open behind it into a planned 5.4 m-wide × 5.0 m-deep customer
room, ending at local Z 6.3 m from the original street opening. Keep a 1.5 m
clear route down the middle, a clear turn/return in front of the rear fixtures,
and both glazed displays visible from outside. Confirm these numbers against
each saved lot and its curtain-wall/sidewall datums before committing geometry.

| Site | Back wall | Side / browsing | Usable stop |
|---|---|---|---|
| Dock 9 | Low check-out counter with delivery receipts and a shallow service cupboard | Workday provisions and returnable crates, one stocked shelving run; reuse source-owned material and curated crates | Read the stock and crate-return boards at reachable customer height |
| Blue Hour | Sound check / ticket service desk, absorptive rear trim and a gear bay | Two asymmetrical inventory benches (coiled leads, rack drawers) and a sound-check board | Read the venue service board and bench slots from the public side of the desk |

Do not push into the original excluded display slabs or let art run through the
outer parcel wall. This is a separate art-and-collision patch, not a change to
the poster pilot. Preserve the source glTF frontage, and author variant inner-room
pieces before removing the exact existing rear bulkhead and ceiling tail; room
colliders belong to stage zero and cannot appear during decoration. Retain the
original near light pool; qualify the rear desk with the same bounded light budget,
not one new real-time light per fitting. Start with real readable boards and solid
furniture; economy, NPC staffing, doors to private rooms and new map locations are
explicitly outside the first room patch.

Ship only after paired RTX Forward+ noon/dusk footage at sidewalk, threshold, desk
and return shows real furnished depth and easy navigation. Drive by without new
hitches, and verify walking around fixtures, solid side/rear walls, exit with a
normal controller, indoor canonical restore and deterministic stage-zero collision.

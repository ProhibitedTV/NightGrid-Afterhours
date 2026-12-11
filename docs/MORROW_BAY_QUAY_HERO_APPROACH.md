# North Quay: first street-level hero treatment

This is an **optional art/wayfinding pass inside the isolated Quay graybox**. The main city, existing saves, rail supports and harbor edge do not reference this work. The ground-floor concourse and open market aisle remain enterable; there is no new building, no wholesale parcel conversion, and no change in the validated bus envelope or road, ramp and sidewalk collision.

The 72 m market crossing study reuses the original [Central Exchange concrete curb and steel storm-drain glTF kit](CENTRAL_EXCHANGE_ORIGINAL_CURB_KIT.md): four fixed 36 m lengths with source-authored concrete bevels and 24 slotted grates, world-aligned clear crossing breaks and the original photographic albedo/normal/ARM maps. The old kit's source and Poly Haven CC0 provenance stay unchanged. Thin photographic bitumen and a few deliberate repair seams create a distinct patched-road door-to-door approach. The northbound feeder has a readable bus-only bay and restrained directional sign; market delivery stays on the separate service side. Shelter posts stand in the furniture strip rather than the measured 2.4 m walking lane. These are authored placements, not a randomized decoration system.

## Verify

Fresh Godot source checkouts need the normal asset import before enabling the hero artwork. Run at repository root on Godot 4.8:

```bash
godot --headless --editor --import --quit
godot --path . --rendering-method gl_compatibility --script tools/qa/quay_collector_graybox.gd -- --hero-approach
godot --headless --path . --fixed-fps 60 --script tools/qa/quay_collector_graybox.gd -- --walk-test --hero-approach
godot --path . --rendering-method gl_compatibility --resolution 1152x648 --script tools/qa/quay_collector_graybox.gd -- --hero-approach --capture /tmp/quay-hero.png --capture-hero
```

The hosted job isolates and imports only the curated assets, runs the original character and straight-line bus route before and after, and saves matched low camera renders. Look for ramp/walkway visual clearance, readable sign and destination, material seams, convincing curbstone proportion, and a distinct delivery/loading access. The art folder must introduce no CollisionObject3D or Light3D. Bootstrap can stay off until then.

This is a texture and streetscape-quality baseline, not a claim of finished AAA quality, real bus service, native RTX budgets, or integration into the live map. Roof and interior-level architecture, fully integrated nighttime light, real drainage grading and curb wear variation need individual native review before expanding beyond this approach.

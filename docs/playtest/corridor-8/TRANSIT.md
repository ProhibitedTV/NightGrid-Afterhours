# Morrow Bay passenger and delivery checks

The first pass with the player's collision capsule found exits inside a storefront at (106.25, 1.35, −41) and against trees at (−106.25, 1.35, 41) and (−106.25, 1.35, −75). This was reproducible with normal city geometry and a stopped bus.

The bus now checks the loaded curb when the player requests an exit. It tries the old position first, then tests nearby alternatives along the same side of the bus. The nearer row is still 8.95 m from the road center at the canonical stops, beyond the 8.44 m curb edge. Each candidate needs ground, a clear capsule and a clear path from the bus side. This does no per-frame raycasting. The bus positions, collision map, service timetable, station entrances and save format are unchanged. Boarding also checks vertical distance so the player cannot catch a bus from an overhead platform.

If all choices are blocked, the rider retains their seat. `world._toggle_transit` displays the blocked-curb notification once per attempt as a temporary text-only fallback. No new recording is required for this playtest. Existing transit sounds fire only on boarding or a successful exit.

## Reproduce

After import, use a disposable user profile and run the following command from the project root.

```text
godot --path . --rendering-method forward_plus --rendering-driver vulkan --audio-driver Dummy --resolution 1920x1080 --fullscreen --script res://tests/transport_smoke.gd
```

The Windows Godot 4.8 run on an RTX 3060 and the headless run both passed these checks.

* Bind all 16 map locations to valid directed street approaches 17 m after the junction. Exercise both buses on each of the City Loop and Outer Connector circuits. Stage one stopped bus at a time to avoid placing two buses in the same space. Each passenger must board the correct vehicle and return to a supported, unobstructed curb. A temporary wall across the door path must keep the passenger aboard, then allow a retry when removed.
* Board and leave on the platform at all five M-Line stations. Restore a passenger on every bus and at every platform. Separately write and read a disposable save and check that live train and road traffic depart.
* Collect the first QuotaDrop meal at Moon Noodles. Round-trip the active order via the campaign save schema and deliver at Freight Control for the quoted payout.

The replay stages arrivals and moves the player to the two addresses. It checks the live game interactions, not a continuous manual playthrough or controller acceptance. See [corridor measurements](README.md) for separate road coverage, native drive evidence and timing limits.

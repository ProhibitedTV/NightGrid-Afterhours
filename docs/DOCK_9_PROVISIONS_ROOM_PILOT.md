# Dock 9 provisions-room pilot

The fixed walk-in at Central Exchange block (-1, 0), east lot, stays at
(-18.5, 0.15, 14.12). It is not the similarly named historical Brickwater
sign scene, Dock Watch desk, or Night Shift Repairs. The default walk-in
still measures 2.84 m wide by 3.35 m deep. This pilot does not move exterior
art, streets, service layout, physics datums, save IDs, or traffic.

In the separate `--dock-9-provisions-room` mode, go through the existing
door into an after-shift provisions shop. The widened 5.44 m public area
extends to 6.75 m behind the original threshold, inside the original parcel.
Read the crate-return instructions at the low left checkout and the stock
list at the right shelving. The turning area and return through the
entrance remain clear. Workaday shelf stock, writable counter, open
returnable crates and green plaster distinguish it from Blue Hour. This is
browse and service information, not staffed or simulated retail.

This branch builds on the opening/existing-frontage preservation code of
the Blue Hour pilot. Its command-line option and game art are separate.
All envelope/furniture collisions arrive in stage zero, and one practical
anchors a slot from the same eight-light runtime pool. No new lights,
shadows, per-frame processing, licensed asset dependencies or save changes.

Use an isolated user-data profile and the official Godot 4.8 engine:

```text
godot --headless --path . --script res://tests/central_exchange_walk_in_shops_smoke.gd
godot --headless --path . --script res://tests/central_dock_9_provisions_room_smoke.gd -- --dock-9-provisions-room
godot --path . --audio-driver Dummy --resolution 1920x1080 --script res://tools/capture_dock_9_room.gd
godot --path . --audio-driver Dummy --resolution 1920x1080 --script res://tools/capture_dock_9_room.gd -- --dock-9-provisions-room
```

Set `DOCK_9_ROOM_OUT` to an absolute output directory for capture. Optional
`DOCK_9_ROOM_PHASE` can select `noon` or `dusk`. Review matching threshold,
stock/counter interaction and street egress angles, no hovering props,
floor alignment, signage, dusk illumination, and a repeatable 1080p drive
from both directions before default activation.

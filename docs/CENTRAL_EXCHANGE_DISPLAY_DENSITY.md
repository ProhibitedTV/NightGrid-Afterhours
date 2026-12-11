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
spawner, navigation, or save changes.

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
Check capture viewport dimensions, shadows, and presentation timing; this
headless smoke alone cannot qualify the visual/performance change.

```text
godot --headless --path . --script res://tests/central_exchange_walk_in_shops_smoke.gd
godot --headless --path . --script res://tests/central_exchange_walk_in_shops_smoke.gd -- --central-display-density
```

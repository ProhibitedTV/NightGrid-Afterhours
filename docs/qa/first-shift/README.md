# The first shift • Morrow Bay

These are 1920 × 1080 captures of the playable campaign in Godot 4.8 stable Forward+ on an RTX 3060. The [reference](before/review.json) uses source revision `57e8de1c08a1a7e552c5185c06de83f61a1a7197` with an inspection script. The [candidate](after/review.json) uses the game and art in this change. Each pair matches camera, exposure, hour, weather and film. Live traffic, pose and crowd timing can differ. The candidate also synchronizes business clocks on camera cuts and grants the post-opening state. See the [closed kitchen](after/closed.jpg) separately.

| Address | Reference | Candidate |
| --- | --- | --- |
| Lantern Cup, dusk | ![Old café](before/cafe.jpg) | ![Coffee, menus and front counter](after/cafe.jpg) |
| Moon Noodles, midday | ![Old stall](before/market.jpg) | ![Street counter in daylight](after/market.jpg) |
| Moon Noodles, evening | ![Old stall at dusk](before/evening.jpg) | ![Dinner service](after/evening.jpg) |
| Kitchen, close | ![Original service ledge](before/counter.jpg) | ![Open kitchen](after/counter.jpg) |
| Moon Noodles, rain | ![Rain at old stall](before/rain.jpg) | ![Wet evening](after/rain.jpg) |
| Freight Control | ![Old freight site](before/freight.jpg) | ![Loading bay](after/freight.jpg) |
| Night window | ![Old freight door](before/desk.jpg) | ![Cato and delivery terminal](after/desk.jpg) |

[Watch the delivery](First-Delivery.mp4) · [Walk report](walk.json)

After initial placement in a post-opening fixture, the live third-person player collects a meal, walks through the intersection and hands it over. The script supplies movement input, camera yaw and the contextual action. The capture runs at a fixed 30 Hz recording cadence with dummy audio. It does not measure playback speed or cover the prologue. The separate first-shift regression exercises Mara's referral, the café, closed service, severance, mid-order save restoration, payout, the return visit and manual map pins.

## Source capture timing

One uncapped 120-frame dwell per view, nearest rank, readback outside timing. Candidate used verbose shutdown diagnostics. The workstation was shared. Differences are observations from these captures and should be repeated under isolated load before attribution. Compare raw CSV files alongside the images. Godot's reported video allocation rose by about 4.8 MiB.

| View | Median draws before → after | Median interval ms | p95 ms |
| --- | --- | --- | --- |
| Café | 3,706 → 3,655 | 13.12 → 17.26 | 15.15 → 23.74 |
| Kitchen, midday | 1,116 → 1,075 | 5.96 → 10.64 | 10.57 → 16.43 |
| Kitchen, dusk | 2,842 → 2,742 | 10.69 → 12.70 | 13.25 → 19.99 |
| Freight | 2,544 → 2,508 | 10.52 → 16.69 | 12.67 → 22.95 |

The storefronts are more legible and staff react to approach. Surrounding parcels remain sparse, pedestrians share silhouettes, and indirect lighting and pavement contact still look shallow. Source runs reported variable ObjectDB warnings at shutdown. The verbose trace showed zero-reference RefCounted objects. No attribution or 60 FPS acceptance is implied.

## Repeat

Use a fresh absolute `URBAN_OUTPUT` under `qa-output/urban/` and set both `APPDATA` and `LOCALAPPDATA` to new `roaming` and `local` subdirectories of that run before launching. Run from an imported project with the campaign regional data. Never point the harness at a real profile.

```text
godot --path . --resolution 1920x1080 --borderless --disable-vsync --rendering-method forward_plus --rendering-driver vulkan --audio-driver Dummy --script res://tools/qa/first_shift.gd -- --connected-campaign
godot --path . --resolution 1920x1080 --borderless --disable-vsync --rendering-method forward_plus --rendering-driver vulkan --audio-driver Dummy --fixed-fps 30 --script res://tools/qa/first_shift.gd -- --connected-campaign --urban-film --shift-walk
godot --headless --path . --audio-driver Dummy --script res://tests/first_shift_smoke.gd
```

Use `tools/qa/pipeline_windows.ps1 -Package <extracted-directory> -Run <unique-name> -Route drive` separately for packaged Central Exchange timings. Preserve the PCK hash and source revision. See [source and licensing](../../../assets/models/nightgrid/first_shift/SOURCE.md).

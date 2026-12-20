# Lantern Garage and storefront access

Lantern Garage on North Quay block `(-1,-3)` uses its original two parking bays. The opening now has a physical approach and a continuous pavement finish. The street network, garage address, bay transforms, vehicle handling, save identifiers and service requirements are unchanged.

## Driveway

On the Preview 3 tree, the foundation ends 230 mm below the garage floor. A straight approach stopped the stock Kestrel at Z −162.24 even with the steering centered. The side street also rendered a full-height curb and pavement through the car. The earlier QA-only grade is now part of the garage itself.

- The contact mesh rises from −0.080 m to +0.150 m in 3.20 m. The toe and crest each ease over 120 mm. A single strip spans the constant grade between them. The garage owns the 14 triangles from the first collision stage until unload.
- The visual surface meets the asphalt at +0.008 m, carries the existing visual offset across the pedestrian strip, then reduces that offset to zero at the bay floor. The apron and 1.20 m curb returns share the original world-scale photographic concrete and weather response. The same parcel surface replaces the original slab, with no additional light or material. The garage name sits on the beam above the entrance.
- The 2.40 m walking band stays level. The route check uses 147 support rays and 49 clearance queries. Both entry approaches park the stock Kestrel, exit, walk to the market, return and reverse out of the garage. The recovery desk takes priority over an adjacent car when the courier is in the service area.

## Storefronts

When stationary and facing a closed High Street entrance within arm's reach, the courier raises the right hand to the modeled cross rail before the hinge starts moving. The push uses the existing interaction clip and bounded arm solver. The short lead-in clears on reversal and restore. Moving approaches, out-of-reach requests, the separate Quay door and other interactions retain their ordinary timing. Pulling the leaf by its handle remains outside this gesture.

## Replay

Use a disposable profile. The driver stages the vehicle and player once, then uses the ordinary vehicle, player and primary-action paths. Add `--aligned` after `--roundtrip` to exercise the straight approach.

```sh
qa="$(mktemp -d /tmp/lantern-garage-driveway.XXXXXX)"
export XDG_DATA_HOME="$qa/data" XDG_CONFIG_HOME="$qa/config"
godot --headless --path . --fixed-fps 60 --script res://tools/qa/lantern_garage_driveway_smoke.gd -- --roundtrip
godot --headless --path . --fixed-fps 60 --script res://tests/starter_garage_smoke.gd
godot --headless --path . --fixed-fps 60 --script res://tests/courier_reach_smoke.gd

export LANTERN_DRIVEWAY_OUT="$qa/frames"
godot --path . --audio-driver Dummy --fullscreen --resolution 1920x1080 --rendering-method forward_plus --rendering-driver vulkan --script res://tools/qa/capture_lantern_garage_driveway.gd -- --connected-campaign
```

## Native comparison

Use the same capture script on both trees. It saves three views of the live campaign at noon and a CSV of 180 post-draw intervals after 75 warm-up frames. The camera is fixed and the main world controller is paused for this comparison. The moving route is tested separately.

Anubis, RTX 3060, Windows, Godot 4.8 stable, Forward+ Vulkan, 1920×1080. The baseline is the Preview 3 tree at `9ef2d5ff`. The same measurement script ran in both worktrees. The second run of an earlier 160-triangle development mesh had a 28.03 ms p99. The table covers all three baseline and three final 14-triangle samples. No cause was established for that earlier outlier.

| Launch | p50 ms | p95 ms | p99 ms | Max ms | Render CPU p95 ms | GPU p95 ms | Median draws |
|---|---:|---:|---:|---:|---:|---:|---:|
| [Base 1](qa/lantern-access/base1.csv) | 16.67 | 17.35 | 17.54 | 17.75 | 8.21 | 5.84 | 3381 |
| [Base 2](qa/lantern-access/base2.csv) | 16.67 | 17.47 | 18.21 | 20.97 | 8.37 | 5.91 | 3381 |
| [Base 3](qa/lantern-access/base3.csv) | 16.65 | 17.57 | 19.22 | 20.30 | 8.22 | 5.95 | 3381 |
| [Final 1](qa/lantern-access/final1.csv) | 16.67 | 17.15 | 17.62 | 17.62 | 7.19 | 5.80 | 3380 |
| [Final 2](qa/lantern-access/final2.csv) | 16.64 | 17.53 | 18.18 | 19.48 | 8.21 | 5.81 | 3380 |
| [Final 3](qa/lantern-access/final3.csv) | 16.66 | 17.42 | 17.78 | 18.18 | 8.17 | 5.87 | 3380 |

CSV columns give frame intervals, viewport CPU and GPU milliseconds, draw count and Godot-reported video memory in bytes. Median video memory moved from 1,790,892,864 to 1,790,366,384 bytes. The samples show comparable costs at this view. They cannot establish sustained driving performance or wet handling.

| View | Preview 3 | Integrated approach |
|---|---|---|
| Crossing | ![Existing raised kerb](qa/lantern-access/base1-crossing.jpg) | ![Open apron and mounted lettering](qa/lantern-access/final1-crossing.jpg) |
| Approach | ![Approach before](qa/lantern-access/base1-approach.jpg) | ![Approach after](qa/lantern-access/final1-approach.jpg) |
| Entrance | ![Entrance before](qa/lantern-access/base1-throat.jpg) | ![Entrance after](qa/lantern-access/final1-throat.jpg) |

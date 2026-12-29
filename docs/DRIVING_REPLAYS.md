# Driving replays

## Road contract HUD

An active driving challenge now takes priority on the objective card. The live contract supplies the destination and the gate count. Taxi pickup waits for boarding, then the card points to the passenger stop. Freight shows the unload location. Custom pins keep their own route guidance. Cancelling a job or finishing the last gate restores the courier objective.

The original 720p and desktop inspection showed the unrelated package objective while driving through a gate. Run `tests/road_contracts_smoke.gd` to check active and restored labels alongside the route and receipt checks. All prompts use existing contract state and control labels. No changes to the progression ledger, dialogue or checkpoint timings.

## South Bus Works

Run `godot --headless --path . --script res://tests/southworks_playtest_smoke.gd` with the normal import and again with `-- --no-anubis-props`. The original test checks ten solids including the upper boxes. The extension checks eight ground footprints with the game's Kestrel, player capsule and camera arm. Each footprint has a perpendicular and a diagonal approach. Two car orientations check bumper and flank. The nearest crate can shadow its neighbour, so diagonal runs approach the exposed side and require contact with the specified object. Perpendicular runs also compare the stopped distance to the authored half-width and body dimensions within four centimetres.

The 64 checks run at initial entry, after unloading and streaming the parcel back, and after a validated JSON snapshot round trip. They sweep a 4.6 m path in a single query. The separate occupied driving test holds the accelerator, requires physical contact, tests a blocked exit and then opens the clear side. To save the three 21:30 frames use Forward+ Vulkan with an absolute NIGHTGRID_SOUTHWORKS_CAPTURE_DIR and omit the headless flag.

## Two circuits, four laps

Run `godot --headless --fixed-fps 60 --audio-driver Dummy --path . --script res://tests/circuit_drive_smoke.gd`. The test places one claimed Kestrel on the starting grid before each lap. It uses analog steering, throttle and brake actions until the finish. Gate order, rival step distance, peak speed, vehicle condition and first versus repeat payouts are checked on both routes. The rival uses its existing non-contact controller. The separate road contracts and rival tests still cover abandonment, invalid position jumps, timeout, restart and split timing.

For real Windows timing use a disposable app profile, set NIGHTGRID_LAP_CAPTURE to an absolute output directory and run with `--rendering-method forward_plus --rendering-driver vulkan --windowed --borderless --resolution 1920x1080 --audio-driver Dummy --path . --script res://tests/circuit_drive_smoke.gd`. Use NIGHTGRID_LAP_STILLS=1 separately for screenshots and NIGHTGRID_LAP_720=1 for the smaller layout. The test records the 60 Hz positions of both cars in drive.csv and render callback intervals in frames.csv. No screenshots are read back during a timing run.

### Local Windows observations

On an RTX 3060 with Godot 4.8, 1920 × 1080, the four laps reached 30.38 m/s (109 km/h) with condition 100 throughout. The Southworks finish paid $90 and Brickwater paid $140. Both repeats paid $0. The same script also completed all four laps headless.

| Route in play order | Median ms | p95 ms | p99 ms | Longest ms |
| --- | ---: | ---: | ---: | ---: |
| Southworks | 16.65 | 17.97 | 19.76 | 48.98 |
| Brickwater | 16.87 | 25.87 | 35.89 | 1350.53 |
| Southworks repeat | 16.65 | 18.07 | 25.97 | 43.40 |
| Brickwater repeat | 16.84 | 25.32 | 34.34 | 53.47 |

These samples come from one source run with capture disabled. The first Brickwater pass stalled at frame 230. Another run with repeat-lap captures enabled also stalled during the first Brickwater lap. The cause is unresolved. Keep [streaming performance](https://github.com/ProhibitedTV/NightGrid-Afterhours/issues/32) open. Neither the fixed-step run nor these short laps establish sustained 60 FPS.

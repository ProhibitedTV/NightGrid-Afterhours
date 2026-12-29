# Vehicle entry and exit replay

The first entry into each model spent **2.795–5.037 ms** in rig transfer
and animation setup across two baseline runs. Preparing the original S6
and R9 seat clips once before the shared library is attached to the
mixer reduced that stage to **0.884–1.039 ms** on both repeat runs.
The change moves setup work to initialization. Other seats remain lazy.

## Repeatable trial

Godot 4.8 stable, Windows Forward+ Vulkan, RTX 3060 12 GB driver 621.47,
1920 × 1080 fullscreen, VSync setting unchanged, 60 Hz physics and dummy
audio. OBS was present. OS and driver caches were retained. Each process
loaded the campaign anew. The first entry is first use in that process.
The checkout was `946605727d45dcb65ff240ecf31c559a4cab83dd` with
the new QA script. Fit runs also included the courier initialization
change in this PR. Each replay.json records the tested courier script
SHA-256 independently of the checkout SHA.

Set NIGHTGRID_SOURCE_REVISION to the source commit. Set
NIGHTGRID_TRANSITION_QA to a fresh absolute directory under qa-output.
Run Godot with `--path . --fullscreen --resolution 1920x1080 --audio-driver Dummy --script res://tools/qa/vehicle_replay.gd`.
Run `python tools/analyze_vehicle_trace.py path/to/frames.csv` on each pair.

The test positions each original car at the curb and 1.75 m closer to
the roadway on alternate cycles. It injects walking and acceleration,
calls the normal world action and checks occupancy, rig parent, walker
collision and a finite camera position. On each car it tests rejection
while moving and with two physical barriers. The 44 checks per process
cover 20 successful entries, 20 successful exits and four blocked attempts.
The scripted test freezes ambient traffic updates. It does not assess
every camera sightline or substitute for unscripted play.

## Measured results

Each row uses the next 12 F8 samples per successful event, with separate
240-frame entry and exit groups. Values are median / p95 / p99 / maximum
in ms using nearest ranks for the upper percentiles. First-frame load
time is measured from the start of scene loading, in seconds. Row order
is the actual execution order.

| Run and raw data | Load | Entry | Exit |
| --- | ---: | --- | --- |
| [Prepared 1](timing-fit-1/) | 16.309 | 18.40 / 30.00 / 45.12 / 76.27 | 18.44 / 33.33 / 49.09 / 55.72 |
| [Baseline 1](timing-base-1/) | 13.363 | 18.44 / 32.05 / 44.63 / 58.59 | 18.04 / 33.33 / 54.92 / 133.87 |
| [Baseline 2](timing-base-2/) | 13.548 | 18.06 / 33.33 / 50.41 / 109.94 | 16.67 / 29.50 / 52.47 / 89.00 |
| [Prepared 2](timing-fit-2/) | 15.746 | 23.10 / 48.91 / 60.14 / 84.06 | 22.63 / 45.60 / 77.27 / 78.92 |

The corresponding process-frame wall intervals and camera positions are
in each replay.json. The draw-pipeline counter stayed flat in every event
window. This does not exclude other shader or driver work. The shared
host produced slower startup and worse tail intervals on the second
prepared run. The measurements establish a reduction in synchronous
first-use work only. Keep #274 open for isolated profiling of the frame
spikes, startup cost and camera continuity. Sustained 60 FPS remains
unverified.

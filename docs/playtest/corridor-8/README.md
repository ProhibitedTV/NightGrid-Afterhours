# Morrow Bay corridor checks

## Native campaign replay

Godot 4.8 stable, Windows Forward+ Vulkan, RTX 3060, dummy audio, shared
desktop with OBS running. The launch requested 1920 × 1080 windowed.
The **actual frames are 1886 × 1061**. This is functional and visual evidence.
It cannot qualify an isolated 1080p performance target.

The [before](before.json) and [after](after.json) manifests record
15 fixed-camera captures each. They identify the gameplay revisions
`b41727925811b2c0af8d2cd9dfee02924c9e06c2` and
`feaee4d2c45108b8066666d69f38d17c98b5ce54` respectively. Both used the
same expanded capture script. Run `tools/capture_physical_coherence.gd`
with `-- --corridor` and a fresh absolute NIGHTGRID_PHYSICAL_CAPTURE_DIR.
The original PNGs linked here are a subset of the reviewed frames.

| View | Observations |
| --- | --- |
| [Pier Storage before](before-dock-front.png) and [after](after-dock-front.png) | The lettering now sits 6 mm from the brick header instead of 200 mm in front of it. One outward face. |
| [Closed roof](after-dock-roof.png) and [night front](after-dock-night.png) | Both shutter bays have backing and headers. The side and rear walls are plain. The rooftop units are above an opaque roof. No new art approval implied. |
| [Glassline at 19:40](after-glassline-west.png) | The hydrant at X 125.3, Z −125.2 has no detached text in the orbit. After streaming Horizon Commons, the hydrant remained in place without floating text. The exact beta.7 camera is unknown. |
| [Commons front](after-commons-face.png) and [reverse](after-commons-reverse.png) | The street face reads correctly. No mirrored canopy text from behind. |

### West Docks drive

On `feaee4d2`, run `tests/physical_coherence_smoke.gd` with an empty
new path in NIGHTGRID_PHYSICAL_PLAYTEST_DIR. The test uses the normal
vehicle controller, camera, physics, F8 recorder and live pier collision.
Ambient traffic updates are disabled for the controlled drive. The car
cleared the old pier line at X −203, Z −52.75, reached 130 km/h and
retained 100 condition on each pass.

| Run | Frames | Median ms | p95 ms | p99 ms | Maximum ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| [Noon](west-docks-12.png) · [CSV](west-docks-12.csv) | 56 | 16.667 | 32.930 | 130.970 | 130.970 |
| [22:00](west-docks-22.png) · [CSV](west-docks-22.csv) | 62 | 16.667 | 18.056 | 139.444 | 139.444 |

These short samples include the first measured frame after positioning.
Nearest-rank percentiles include all outliers. A sustained 60 FPS result
is unverified.

## Subsequent lane audit

The two-seed survey checks the existing static collision in both 2.70 m
wide lanes of each of the 144 surveyed edges. It caught the original
North Slip handrail and bollards at Z −236 on edge `0,-4:1,-4`. Their
approach now starts at −237.5. The crest, seawall, launch and waypoint
are unchanged. A separate walk, swim and ladder regression protects access.
The M-Line supports use the actual road IDs, and the clearance test checks
the full rotating bus envelope against low structural members on all four
live bus loops. The earlier captures above predate these follow-up changes.

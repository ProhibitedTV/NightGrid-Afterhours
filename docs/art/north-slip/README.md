# North Slip • Windows native review

[Watch the 15-second gameplay capture](North-Slip.mp4) · [Player route](../../NORTH_SLIP.md) · [Water and asset notes](../../HARBOR_WATER_SURFACE.md) · [Regression record](regression.txt)

**Review candidate, 18 December 2026.** Godot 4.8 stable 6b1d9928d, Forward+ Vulkan 1.4.357, NVIDIA RTX 3060 12 GB, Windows driver 621.47, 1920×1080 at 1.0 render scale, default High quality. The local import and each native run used separate QA storage from real saves.

The baseline is `f3da593e`, PR #848 at `c0559299` reconciled with main `316b8fbf`. The runtime candidate is `15be0e53`. The same camera harness ran on both. All images come from Godot viewports, published here as full-resolution JPEGs. [Before poses](before/views.txt) and [after poses](after/views.txt) match in eye, aim and campaign wave clock with 56° vertical FOV. Cascadia has its own presentation clock. The film shows a coastal shoulder, Koi, Utility, Riptide, swimming and night lighting. It uses staged starts and camera tracking with actual player input, 900 fixed-step frames and no audio track. A short preroll lets sky reflections settle at the final cut. The comparison frames and film are separate from timing.

| View | Baseline | Candidate | What to inspect |
| --- | --- | --- | --- |
| North Quay at noon | [Before](before/01-quay.jpg) | [After](after/01-quay.jpg) | Matched pier edge, rental berths and working channel. |
| Morrow Bay at sunset | [Before](before/02-sunset.jpg) | [After](after/02-sunset.jpg) | Exposed shoulder and long highlights at 18:30. |
| Waterfront lights at night | [Before](before/03-night.jpg) | [After](after/03-night.jpg) | Lamp apertures and their reflections at 22:00. |
| Storm front | [Before](before/04-storm.jpg) | [After](after/04-storm.jpg) | Storm sky at 14:00, 24 ticks into the wind transition. |
| Shore on foot | [Before](before/05-ramp.jpg) | [After](after/05-ramp.jpg) | The inclined launch apron at pedestrian height. |
| Utility skiff at speed | [Before](before/06-wake.jpg) | [After](after/06-wake.jpg) | Same input duration and stationary camera. Hull positions differ with acceleration. |
| Riptide on the shoulder | [Before](before/07-surf.jpg) | [After](after/07-surf.jpg) | Same takeoff, camera and input. The revised board builds speed over the face. |
| Swimming at the waterline | [Before](before/08-swim.jpg) | [After](after/08-swim.jpg) | Stroke, head position and near-water disturbance. |
| Cascadia from the bridge | [Before](before/09-bridge.jpg) | [After](after/09-bridge.jpg) | Ironhaven crossing at 17:33. This is an open-water view, well offshore. |
| Below the launch ramp surface | [Before](before/10-below.jpg) | [After](after/10-below.jpg) | Camera test only. The accessible swimming area remains unchanged. |

## Uncapped skiff trace

Starting at (61, −312), the driver holds eastbound throttle for 365 physics ticks and brake for 95. No frame grabs or fixed render rate during measurement. The two sessions use a warm asset cache. Each first lap follows 45 settling ticks, then recovery and another lap. The elapsed observations are render callback intervals from a monotonic counter. CPU and GPU measurements cover viewport rendering and overlap. They exclude some engine, driver and presentation work. The separate recorder files contain the existing game callback trace and positions. The changed acceleration moved the endpoint from X 127.57 to 129.90.

| Lap | Frames | Wall p50 / p95 / p99 / max, ms | Viewport CPU p50 / p95, ms | GPU p50 / p95, ms | Peak video MiB | Draws p50 | >16.67 / >33.33 ms |
| --- | ---: | --- | --- | --- | ---: | ---: | ---: |
| [Before 1](before/lap0.csv) | 1088 | 6.246 / 10.606 / 11.944 / 14.996 | 2.622 / 3.726 | 2.382 / 2.901 | 1572.56 | 1819 | 0 / 0 |
| [Before 2](before/lap1.csv) | 999 | 7.130 / 11.740 / 13.393 / 15.769 | 2.588 / 4.050 | 2.381 / 2.883 | 1572.71 | 1830 | 0 / 0 |
| [After 1](after/lap0.csv) | 1068 | 6.678 / 10.887 / 12.805 / 19.627 | 2.591 / 3.925 | 2.822 / 3.304 | 1591.57 | 1763 | 1 / 0 |
| [After 2](after/lap1.csv) | 950 | 8.283 / 12.796 / 14.631 / 20.134 | 2.691 / 4.154 | 2.802 / 3.315 | 1591.70 | 1681 | 1 / 0 |

[Full report](metrics.json) includes viewport p99, maxima and pipeline deltas. Draw pipeline counter deltas were zero. Peak renderer-reported video memory increased about 19 MiB and GPU p95 increased about 0.43 ms. Both laps kept p99 below the 60 Hz interval. Two individual frames exceeded it. This short route cannot establish sustained 60 fps, cold-load behavior, OS presentation stutter, manual handling or all-weather performance.

## Art review and remaining work

The first native pass showed unbroken bright foam, isolated wake discs, a hard turquoise rectangle at the ramp, a missing underside and skyline blocks standing in navigable water. The candidate breaks up the shoulder and wake, tracks the submerged apron, restores the underside and keeps skyline fillers off the working water. The launch deck is still repetitive. Far hills, building fronts, the crane silhouette and boat cockpits remain visibly provisional. The jet wake can look too regular in a long straight run. No overturning geometry, fully refracted underwater actors, dedicated marine engine recordings or new beach survey. The storm shot samples the transition. Sustained heavy weather still needs testing. The current release export passed the public package check. Native images came from the project on Windows. Manual return docking, live listening and long-run acceptance remain open.

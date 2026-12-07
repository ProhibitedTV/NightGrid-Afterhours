# Glassline first matched corridor drives

Windows Godot 4.7.2 on RTX 3060 Forward+ / Vulkan, actual 1920 x 1061 drawable area (1920 x 1080 requested, window chrome reduced the height), seed 834726, 60 Hz physics. The base gameplay revision was 6e3cee01 and the committed harness is the exact measured script aside from final newline normalization. The car used its real gameplay controls. Eight traversals reached the same X=159.4607 in 154 physics ticks, peaked at 130 km/h, stayed in lane and retained full vehicle condition. Each pass covers the same 81 m, through the Afterimage-to-Quay stretch; traffic-disabled, day, settled starting ring. The two process-pair orders were legacy then Quay, then Quay then legacy. These are wall-clock render intervals, not GPU timestamps. Tiny samples, one machine, no first-load guarantee and no claim of sustained 60 FPS.

| Input file | Pass | Intervals | p50 ms | p95 ms | p99 ms | >33.33 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| legacy | 1 | 137 | 16.27 | 42.57 | 46.67 | 17 |
| legacy | 2 | 152 | 16.68 | 17.11 | 17.28 | 0 |
| quay | 1 | 152 | 16.67 | 17.07 | 17.26 | 0 |
| quay | 2 | 152 | 16.66 | 17.05 | 17.14 | 0 |
| quay-reversed | 1 | 152 | 16.67 | 17.04 | 17.52 | 0 |
| quay-reversed | 2 | 152 | 16.68 | 17.04 | 17.62 | 0 |
| legacy-reversed | 1 | 152 | 16.66 | 17.19 | 17.42 | 0 |
| legacy-reversed | 2 | 152 | 16.68 | 17.10 | 17.35 | 0 |

Full ordered render intervals and corresponding car positions are in the four JSON files (no machine paths). For a longer route, add traffic, actual crossing/mission interactions, GPU and viewport CPU timestamps, and capture at a verified 1920 x 1080 drawable size. Do not change the default storefront or road topology based on this short sanity check.

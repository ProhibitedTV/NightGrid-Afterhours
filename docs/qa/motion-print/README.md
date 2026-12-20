# Motion Print · Cascadia

[Watch 30.77 seconds of in-game motion](Morrow-Bay.mp4) · [See the artwork, mount sizes and production sources](../../../assets/models/nightgrid/motion_print/SOURCE.md)

The film opens with five moving inspection cameras, then switches to an occupied car for an 85.6 m run through the Central Exchange approach. Godot 4.8 stable, Forward+ Vulkan, native 1920 × 1080 on Anubis's RTX 3060. Silent fixed-step capture at 30 fps, 60 Hz physics. The film shows the Morrow Bay build before the six regional placements. These are game frames with the HUD hidden. The camera cuts and capture cadence are for review only.

## Morrow Bay

| Site | Main at 82bb386d | With the campaign |
| --- | --- | --- |
| Exchange at dusk | ![Before Exchange at dusk](motion-before/exchange.jpg) | ![After Exchange at dusk](motion-verified/exchange.jpg) |
| Vesper Market | ![Before Vesper Market](motion-before/market.jpg) | ![After Vesper Market](motion-verified/market.jpg) |
| Glassline in daylight | ![Before Glassline in daylight](motion-before/glass-day.jpg) | ![After Glassline in daylight](motion-verified/glass-day.jpg) |
| Afterhours | ![Before Afterhours](motion-before/volt.jpg) | ![After Afterhours](motion-verified/volt.jpg) |
| North Quay detail | ![Before North Quay detail](motion-before/quay-detail.jpg) | ![After North Quay detail](motion-verified/quay-detail.jpg) |
| Live chase camera | ![Before Live chase camera](motion-before/driver.jpg) | ![After Live chase camera](motion-verified/driver.jpg) |

[Blue Hour detail](motion-verified/exchange-detail.jpg) · [Moon Noodles detail](motion-verified/market-detail.jpg) · [Brickwater Crossing](motion-final/concourse1.jpg) · [Central Exchange platform](motion-final/concourse2.jpg) · [Helix Terminal](motion-final/concourse3.jpg) · [Approach from the car](motion-verified/approach.jpg)

## Regional approaches

The same campaign build before and after adding the smaller roof mounts, at 18.5 on the clear evening clock.

| Settlement | Original roof | Installed |
| --- | --- | --- |
| Ironhaven | ![Before ironhaven](motion-towns-base/ironhaven.jpg) | ![After ironhaven](motion-towns-final/ironhaven.jpg) |
| Ashford | ![Before ashford](motion-towns-base/ashford.jpg) | ![After ashford](motion-towns-final/ashford.jpg) |
| Silica Valley | ![Before silica-valley](motion-towns-base/silica-valley.jpg) | ![After silica-valley](motion-towns-final/silica-valley.jpg) |
| Delta Junction | ![Before delta-junction](motion-towns-base/delta-junction.jpg) | ![After delta-junction](motion-towns-final/delta-junction.jpg) |
| Saltmere | ![Before saltmere](motion-towns-base/saltmere.jpg) | ![After saltmere](motion-towns-final/saltmere.jpg) |
| Redwood Heights | ![Before redwood-heights](motion-towns-base/redwood-heights.jpg) | ![After redwood-heights](motion-towns-final/redwood-heights.jpg) |

## Timing

All samples are from the Windows Godot game process running Main from source, outside the editor. 1920 × 1080 at 1.0 scale, SSR, SSAO, fog and glow on, fixed 60 Hz physics, seed 834726, VSync off. Each window has 120 frames after 28 settling frames. Screenshots follow timing. Columns below use nearest-rank percentiles in milliseconds. The engine's viewport CPU and GPU timers can overlap.

| Camera and build | p50 | p95 | p99 | Render CPU p95 | GPU p95 | Median draws |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Exchange looking up, before | 3.79 | 8.84 | 10.95 | 2.21 | 2.37 | 399 |
| Exchange looking up, installed | 6.92 | 13.18 | 14.50 | 2.67 | 2.57 | 403 |
| Glassline, before | 4.21 | 8.58 | 12.42 | 2.24 | 3.86 | 790 |
| Glassline, installed | 4.80 | 10.11 | 11.20 | 2.44 | 3.58 | 798 |
| Occupied car, before | 20.18 | 26.28 | 27.66 | 12.45 | 7.33 | 6,696 |
| Occupied car, installed | 25.89 | 32.62 | 35.45 | 15.42 | 9.33 | 6,767 |

Source windows are in [motion-before](motion-before) and [motion-verified](motion-verified). The 26 inspection cameras match exactly. The live chase camera differs by 0.000001 m in height. Traffic, shadow submissions and host load vary. The 25.89 ms car run missed 16.67 ms, and the earlier [Morrow Bay pass](motion-final) was 20.58 ms. These differences warrant follow-up. A comparison across launches alone cannot attribute the whole change to the displays.

To isolate the rendering work, the harness alternated hidden, visible, visible, hidden in a single loaded scene at each of two car positions. With simulation paused the signs added 27 draws by the Exchange (19 shadow) and 29 at the platform approach (23 shadow). Median time on the approach was 15.71 and 15.05 ms hidden, 15.02 and 15.04 ms visible. Median time by the Exchange was 14.66 and 16.74 ms hidden, 16.27 and 14.59 ms visible. The additional texture residency was about 16.3 MiB at the inspection cameras. Hiding the signs keeps resources resident. [Earlier isolation run](motion-cost) and [final isolation run](motion-verified).

With traffic and physics active, [the additional live run](motion-live) recorded 20.51 and 21.02 ms hidden at the occupied-car camera, versus 21.74 and 20.22 ms visible. The platform approach varied from 19.74 to 26.62 ms hidden and from 19.58 to 21.16 ms visible. Changes in either direction between pairs preclude a stable millisecond attribution. This does not establish 60 FPS. The repeat used the same game settings as the two isolation runs.

## Replay

Use a new absolute child of `qa-output/urban/` for each run. Set `URBAN_OUTPUT` to that directory and point APPDATA and LOCALAPPDATA to its roaming and local subdirectories. Run the Godot 4.8 Windows executable with these arguments.

```
--path . --fullscreen --resolution 1920x1080 --rendering-method forward_plus --rendering-driver vulkan --audio-driver Dummy --script res://tools/qa/motion_print.gd -- --connected-campaign --motion-cost
```

- Replace `--motion-cost` with `--motion-live` for the unpaused comparison, `--motion-towns` for the six approaches, or `--platform-views` for extra station views. Omit it for the ordinary city pass. To reproduce the initial controls, carry only the camera script and the placement table onto the original build.
- For film, use `--fixed-fps 30` before the separator and `--urban-film` in place of `--motion-cost`. Encode the 923 sequential JPEGs at 30 frames per second. Keep these frames outside the export.
- `motion_print_smoke`, `staged_city_streaming_smoke` and `render_server_city_smoke` ran headless. Run `mline_static_trim_smoke` on Vulkan. Godot's headless backend returned identity transforms for the batched trim, so the headless comparison failed even though the station colliders matched. The native comparison passed.

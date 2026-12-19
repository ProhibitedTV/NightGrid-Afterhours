# Central Exchange and the service elevations

[Watch the 34.8-second side-by-side drive](playtest/exchange-returns/comparison.mp4). The left column is the game from #852. The right column includes [rigid vehicle batching](EXCHANGE_SUBMISSIONS.md) and this streetscape. Daylight begins at 0 s, dusk at 8.7 s, night at 17.4 s and rain at 26.1 s. Each pass starts from the same position, runs for 261 fixed 30 fps frames and covers 127.37 m in the same car with 100% condition. The game runs through the project scene with title and HUD skipped. The silent film uses the chase camera and throttle input. Stills use staged cameras. No film timings enter the performance table.

## Matched stills

The frozen original survey driver matched all 76 campaign and 54 Assembly camera records. The first comparison rejected the updated recorder hash, so the final candidate stills use the original script from the earlier shoot. Both driving reels use the new four-pass driver. The extended timing recorder is identical on all three timed builds.

| Subject | PR 852 | Combined |
| --- | --- | --- |
| Exchange avenue | [Before](playtest/exchange-returns/base/exchange-avenue-wet.jpg) | [After](playtest/exchange-returns/final/exchange-avenue-wet.jpg) |
| Curb and wet paving | [Before](playtest/exchange-returns/base/exchange-curb-wet.jpg) | [After](playtest/exchange-returns/final/exchange-curb-wet.jpg) |
| Brickwater | [Before](playtest/exchange-returns/base/brickwater-driver-height.jpg) | [After](playtest/exchange-returns/final/brickwater-driver-height.jpg) |
| Glassline | [Before](playtest/exchange-returns/base/glassline-skyline.jpg) | [After](playtest/exchange-returns/final/glassline-skyline.jpg) |
| North Quay | [Before](playtest/exchange-returns/base/north-quay-walk.jpg) | [After](playtest/exchange-returns/final/north-quay-walk.jpg) |
| Port Dispatch | [Before](playtest/exchange-returns/base/ironhaven-day.jpg) | [After](playtest/exchange-returns/final/ironhaven-day.jpg) |

## Site and asset record

* The western freight conversion and eastern office flank now have separate service modules. Steel sash, cast lintels, corrugated goods shutter and exposed utilities distinguish the mill. Paired glazing, fins, louvred air intake and solar shades identify the office. Closed staff doors have vision panels, thresholds, readers and suspended weather hoods. They cover existing solid walls. Entry and service interactions stay at the original public doors.
* The two Central Exchange walk-ins retain the original vestibules and avenue elevations. Each back fits its measured width, the rear plane at depth + 0.08 m and a 4.55 m base. The remaining height is divided into near-3.45 m courses. A single MultiMesh follows each upper rear elevation. At the Brickwater neighbor the exposed east wall gets mill windows and vertical utility runs in place of flat simulated escape panels. The actual alley escape, entrance and inside face remain independent.
* The same lower return kit wraps selected avenue lots, Second Signal, Helix Espresso and Quay Standard. The frontage fit uses the 8.2 m two-level height and the surveyed depth. The new fixtures use 116 m sectors, including 41 jointed pole luminaires and 25 hydrants. The clock drives the existing lens material. The lamp pool, actor caps and global exposure settings remain unchanged.
* Existing [High Street](../assets/models/nightgrid/high_street/source.json) furniture provides a shift-change bench on each Ironhaven apron and a table and seats at the canteen. The furniture uses existing shape ownership at finished paving height, with the dispatch lane and promenade kept clear.
* [Blender 5.3 source](../tools/art/author_exchange_returns.py) uses the existing [section and UV tools](../tools/art/author_shop_row.py). The [receipt](../assets/models/nightgrid/shop_row/returns.json) lists the eight original meshes and triangle counts. It retains hard-edge metre-scale UVs, per-pane islands, generated LODs and shadow meshes. Shared steel, concrete and glass finishes resolve through [ShopRow](../scripts/shop_row.gd). Rebuild from the repository root with Blender in background mode and `--factory-startup --python-exit-code 1 --python tools/art/author_exchange_returns.py`. The earlier row.glb remains unchanged.
* The [road scan receipt](../assets/pbr/asphalt_02/SOURCE.json) lists the source, license and SHA-256 for three unmodified 2K maps. Roofs keep their membrane material. An initial drive showed a straight repair seam repeating at 3 m. The final shader blends rotated photo samples with corrected normal directions. Surface wetness and wheel coverage remain under the existing clock and UV2 controls. A single surface of 216 irregular paint chips now samples the same wet asphalt in place of square wear marks.

## Matched Windows results

Same 1080p, Forward+ Vulkan, RTX 3060 12 GB, driver 621.47 and seed 834726. Compare the uncapped rain traversals with [baseline traces](playtest/exchange-submission/control/campaign/timing/) and [combined traces](playtest/exchange-returns/final/campaign/timing/). All laps retained focus. Controls use the #852 game at recorder revision 4966634c. The optimized game is aca965de and the combined game is 9267e801.

| Route | Draws p50 | Wall p50 / p95 / p99 ms | Max ms | CPU / GPU p95 ms | Video MiB |
| --- | ---: | --- | ---: | --- | ---: |
| Control first | 13,504 | 35.50 / 45.68 / 54.36 | 69.01 | 20.55 / 12.74 | 1439.5 |
| Combined first | 11,472 | 30.02 / 37.98 / 43.69 | 55.36 | 17.25 / 11.28 | 1456.0 |
| Control repeat | 14,135 | 39.29 / 47.40 / 50.43 | 60.53 | 21.04 / 13.71 | 1450.5 |
| Batching repeat | 11,773 | 32.28 / 39.43 / 43.28 | 45.03 | 18.83 / 11.55 | 1438.7 |
| Combined repeat | 12,080 | 32.74 / 38.99 / 42.28 | 43.29 | 18.44 / 11.61 | 1456.0 |

On repeat the additional art cost 307 median draws over batching alone. The p95 difference between those two passes is too small to establish a speedup. Median visible objects fell from 4,862 on the control to 4,698 combined. Shadow objects fell from 14,708 to 12,883. Scene nodes fell from 15,481 to 14,480. The census counted 1,708 unique mesh material bindings and 277 interior batches in both builds. Driver state changes were not measured directly. Peak process working set sampled on Windows was about 4,142 versus 4,121 MiB. Engine counters exclude some driver allocations.

The combined pass required 29 streaming stages per lap, with 37.45 / 22.37 ms cumulative work. Peak stage time was 12.65 / 6.98 ms, compared with 14.44 / 6.32 ms on the control. Short timing runs cannot exclude longer streaming stalls. The campaign remains over the 16.67 ms target.

## What remains visible

The first avenue view still shows repetitive window rhythms and very little street activity. The two buildings either side of the crossing share a conspicuously similar ground-floor arrangement. At 5 seconds the old rectangular repair patch and uniformly pale display glass remain obvious. Night traffic needs stronger lamp definition. Trees, corner hardscape, distant walls, transit stops and roof silhouettes remain provisional. These changes do not establish final visual acceptance or justify propagating the same two building types to every lot.

Run `tests/exchange_returns_smoke.gd` both headlessly and in Forward+ for the placement readback. Headless covers stream lifecycle, counts and mesh ownership. Actual fixture anchors and roof alignment require the live renderer. Existing central frontage, curb, traffic, shop row, physical coherence, alley, walking, road network and service lane tests remain applicable.

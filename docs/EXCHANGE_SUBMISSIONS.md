# Central Exchange draw submission study

The game baseline is the #852 head b5ffab37 with the extended recorder at 4966634c. The fleet change is aca965de. Both use Godot 4.8 stable, native 1920×1080 Forward+ Vulkan on the RTX 3060 with 621.47, seed 834726. High, SSR, SSAO, fog, glow and 60 Hz physics remain unchanged. [Recorder procedure](../tools/qa/urban_review.md) and [raw samples](playtest/exchange-submission/) accompany the results.

## Attribution

The discovery probe pauses the tree at (1.85, 0.86, 40) on the rainy approach. For each large group it temporarily hides the subtree and measures the change in submissions. The unmodified view submitted 4,030 visible and 9,446 shadow draws. The Synaxis parking display accounted for approximately 2,016 total, including 1,378 shadow draws. The occupied street vehicle contributed approximately 710. Hide deltas include other frame variation. Groups overlap and RenderingServer batches can outlive parent visibility. This diagnostic never runs in gameplay.

Kestrel rigid fittings now share three layouts, one for the body and one per rim orientation. Each uses the original surfaces grouped by finish plus one indexed shadow caster at the same transform. The visible mesh stops casting only when its replacement casts the same triangles. Vehicle paint overrides stay local. The cache holds geometry only. Front crumple mounts, canopy glass, animated lights, imported rear body, hubs and steering motion remain separate. The original standalone rig provides the regression reference.

## Matched drives

| Campaign | p50 / p95 / p99 ms | Worst ms | Render CPU / GPU p95 ms | Draws p50 | Peak stage ms |
| --- | --- | ---: | --- | ---: | ---: |
| Control first | 35.50 / 45.68 / 54.36 | 69.01 | 20.55 / 12.74 | 13,504 | 14.44 |
| Batched first | 29.48 / 35.67 / 41.10 | 44.99 | 17.66 / 10.65 | 11,189 | 12.99 |
| Control repeat | 39.29 / 47.40 / 50.43 | 60.53 | 21.04 / 13.71 | 14,135 | 6.32 |
| Batched repeat | 32.28 / 39.43 / 43.28 | 45.03 | 18.83 / 11.55 | 11,773 | 7.50 |

Repeat median visible submissions changed from 3,576 to 3,299 and shadow submissions from 10,719 to 8,584. Medians are independent. Visible objects went from 4,862 to 4,612 and shadow objects from 14,708 to 12,659. The live scene fell from 15,481 to 14,409 nodes. Median process and physics monitors moved from 31.43 and 8.25 ms to 27.92 and 7.88 ms. Monitor intervals overlap. Mesh node material identities stayed at 1,708. This counts bound resources, not driver state transitions. There were still 277 resident interior batches holding 904 fittings. They are visible behind storefronts and keep their original distance limits.

Peak engine video memory was 1,450.5 versus 1,438.7 MiB on repeat. Sampled Windows peak working sets were about 4,142 versus 4,115 MiB. The repeat still required 29 streaming stages. Total construction work rose from 22.46 to 25.75 ms. This short test misses the 16.67 ms target. No long-run or statewide speed claim follows.

Run the normal isolated headless suite with exchange_trim_smoke, hero_vehicle_smoke, vehicle_crash_smoke and tideway_reuse_smoke. For discovery only, pass `-Driver tools/qa/exchange_probe.gd -Mode timing -Area campaign` to the launcher. Use the default driver for actual timings. The optional film driver `tools/qa/exchange_film.gd` records daylight, dusk, night and rain sequentially under separate directories.

# Four passages in Morrow Bay

This review compares campaign build `032ed4aa` from draft #854 with `32552301`. It covers four existing paths between occupied lots. All four discharge into the original rear service apron. Each path retains a clear route past the existing two-part bin collider. No street, mission, business ID, destination, save format or global lighting preset changed.

## Walking route

The plates show the old view on the left and the candidate on the right in the order below. The camera is 1.77 m above the world datum at local Z −14 m, facing inward. The harness also checks Z −6 m and +2 m. The twelve matched shot records have identical poses, focal settings, sky, hour and surface film.

| Place | Block | Wall gap | Existing use and additions |
|---|---|---:|---|
| Brickwater | −3, 1 | 4.50 m | A winding shop window with cable spools, a shuttered work bay, strapped pipe bridge and open timber trellis |
| Vesper Market | −3, −2 | 6.15 m | A seven-metre red awning, hanging lamps, ceramic sample bowls, tea flasks and a side display beside the retail stalls |
| Afterhours | 0, 2 | 4.75 m | A sheltered late pickup bank near Nocturne, short-throw light, reader and overhead residences |
| North Quay | 0, −4 | 5.45 m | A transparent lean-to with a bracketed bench, planters, service shutters and cool lighting near the waterfront shops |

![Matched daytime campaign views](day.jpg)

The second plate shows the four sites from left to right in the same order. Rows progress through clear daylight at 12.5, dusk at 18.5, night at 22.1 and rain at 18.5 with surface film at 0.74. Each frame comes from the game with the inspection camera looking towards that site's counter or bench.

![Four conditions from campaign walks](hours.jpg)

The silent 1080p reel contains 1,904 frames, with 119 per input-driven walk. The four condition groups begin at 0, 15.87, 31.73 and 47.60 seconds. The driver locks output to 30 fps and uses an inspection lens ahead of the live player. Each route starts from a staged position. Only the separate uncapped runs support timing claims. The final MP4 SHA-256 is `5e932a2c724396c509b89acc82780e500a950c8f898b5cb21ec6dce80fdf131e`.

The second lighting pass kept the amber hue in the lanterns and revealed the shelf stock. Motion review still shows a bright specular highlight crossing the Vesper glass, a strong low sun reflection in Afterhours, repeated collection aprons and abrupt changes from the newly detailed bays to plain high walls. The common service layout and distant backdrop still need art review. No photorealism or citywide performance sign-off.

These are exterior displays. Existing shop entrances still lead to the playable interiors. The counter, lockers, bench, upper windows and balconies have no new interaction or traversable rooms. The new supports use one localized collision envelope per furnished edge. A camera or jumping character can still intersect fine decorative or overhead elements. The stairs and courtyards requested for a wider city pass remain outside these four straight service lanes.

## Native measurement

Godot 4.8 stable Forward+ Vulkan, RTX 3060, 1920×1080 at 1.0 scale, 60 Hz physics, seed 834726. SSR, fog, glow and SSAO were enabled. The same held analog input carried the live character just over 21 m. The review lens followed 0.74 m ahead. Each site was staged through synchronous focus and settled before sampling. Timing was uncapped with no image readback. The later film-only look towards the counter does not run during timing. The counts below are whole-frame medians. Times are wall intervals in ms, with one pass per revision and nearest-rank quantiles.

| Walk | Draws before → after | p50 | p95 | p99 | Worst | Frames over 16.67 ms after |
|---|---:|---:|---:|---:|---:|---:|
| Brickwater | 1252 → 1273 | 5.43 → 5.41 | 9.69 → 9.91 | 10.98 → 11.17 | 15.84 → 12.77 | 0 / 633 |
| Vesper Market | 3190 → 3214 | 12.72 → 12.55 | 16.80 → 16.42 | 17.50 → 17.46 | 18.87 → 18.33 | 10 / 313 |
| Afterhours | 643 → 665 | 4.04 → 3.91 | 8.64 → 8.31 | 9.75 → 10.42 | 10.70 → 22.36 | 2 / 799 |
| North Quay | 4929 → 4952 | 18.75 → 17.68 | 23.97 → 23.98 | 26.64 → 26.38 | 29.48 → 27.10 | 188 / 210 |

[Full walk results](walks.json) include visible object counters, viewport render CPU and GPU p95, peak Godot static and video allocations and accumulated build time. Engine counters do not measure process working set or full device residency. The highest observed video allocation went from 1455.9 to 1464.3 MiB. North Quay render CPU p95 measured 11.57 ms and GPU p95 measured 6.37 ms. No new block construction ran during the sampled intervals. These samples exclude approach streaming and startup. Small changes in either direction require repeats before attribution. North Quay misses the target and the Central Exchange driving gate remains open.

## Production and reuse

- Rebuild in Blender 5.3 with `blender --background --factory-startup --python-exit-code 1 --python tools/art/author_passages.py`. The original profiles, enamel sign strokes, fixtures and occupancy geometry are in that script and `author_shop_row.py`. No external model or typeface is required. The [receipt](../../../assets/models/nightgrid/shop_row/passages.json) records metric wall anchors, triangle counts and GLB hash.
- Each passage uses one imported mesh with at most 14 material surfaces and one shared bin mesh. Godot generates mesh LODs and shadow meshes at import. The streamed owner controls lifetime. Passage visibility ends at 86 m with 6 m hysteresis. One unshadowed downward fixture per passage fades between 18 and 27 m. Window and lantern response follows the established clock. The roof mask and rain-leader edges vary the moisture response of the ground with the shared surface film.
- Existing CC0 Poly Haven material sets supply diffuse, normal and packed AO/roughness through [blue metal plate](../../../assets/models/nightgrid/crane_gear/SOURCE.json), [concrete floor](../../../assets/models/nightgrid/central_exchange_curb/SOURCE.json) and [black walnut](../../../assets/pbr/synaxis_breakroom/SOURCE.json). Existing shop finishes supply the ceramic, glass and small painted details. No new photo downloads or runtime fetches.
- The existing original CityFoley cache supplies VENT at the four condensers, SERVICE by the daytime coil display, market counter and nighttime lockers, GARDEN at the quay and WATER at one outlet per passage during rain or storms. The two existing outdoor voices select at 5 Hz, attenuate with distance, lose 15 dB behind static geometry, release indoors and use a short reverb through OutsideBeds. No new soundtrack, speech or background actors. Traffic and licensed venue playback remain under their regular owners. The water and service loops are provisional stand-ins for rain on metal and restaurant activity. Distinct drip impacts, conversation and a listening review are pending.

## Packaged title check

The initial Windows release build reached the world but logged three busy-parent errors when exiting the live Brickwater title. The normal menu path must detach the car, mist and camera before the next screen. During scene-tree exit those nodes now queue for release without mutating the world's child list. Both title_shutdown and menus_gamepad passed after the fix. The rebuilt Windows Desktop executable ran for 260 frames using Vulkan, Forward+, the Dummy audio driver, an isolated profile and the intro skip. It logged session start, world ready and session end, exited with code 0 and emitted no errors. The walkthrough footage and timings above use the source campaign with the menu dismissed, before this separate shutdown correction.

## Reproduction

The 15 local smoke scripts were passage, world_audio, audio_mix_actions, exchange_returns, staged_city_streaming, physical_coherence, walk_in_lot, brickwater_alley, atomic_save, legacy_save_boot, shop_row, occupied_collision_streaming, traffic_spatial_audio, venues and central_exchange_walk_in_shops. The passage test includes a second listen position behind each masonry corner to verify the 15 dB reduction. Automated checks use the Dummy audio driver.

Use `tools/qa/urban_review.ps1 -Run <fresh-name> -Area campaign -Mode <mode> -Driver tools/qa/passage_walk.gd -Godot <console-executable>` on an imported worktree. Choose `views`, `timing` or `film`. For a baseline, supply the same driver from the candidate to the original project. Compare the two campaign timing directories with `python tools/qa/passage_metrics.py <before> <after>`. The isolated profile guard and renderer checks are inherited from #852. Run `tests/passage_smoke.gd` in an isolated Godot profile for wall alignment, material budget, central clearance, edge and bin collision, outdoor mixing, corner attenuation, wet triggers and stream-out.

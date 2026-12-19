# Cascadia street and arrival study

This review compares integrated main `8787df3c90aaa5053390359771acb676aa640534` with game code and assets at `30100026c57a836fb5d77dc41b59a7ee5dcbe74c`. The candidate changes buildings on existing parcels. It retains the 58 m street grid and the six regional arrival centers. It has substantial outstanding visual and frame-time work.

[Open the 28-pair review](playtest/urban-2036/index.html) from a local checkout. GitHub readers can open the original JPEGs in the tables below. Both [Morrow Bay](playtest/urban-2036/campaign.mp4) and [Ironhaven](playtest/urban-2036/regional.mp4) have silent, input-driven 1920×1080 traversal clips. The [capture guide](../tools/qa/urban_review.md) includes a statewide survey, shot list, controls and comparison procedure.

## Morrow Bay

The [streamed census](../tests/shop_row_smoke.gd) visited all 64 cells. Eight are landmark blocks. The other 56 contain 112 lots, 101 with the ordinary walk-in shell. Of those, 98 received the shop and floor kit. The private starter unit and both Vesper pilot addresses retain their previous treatment. The remaining eleven special lots include the Synaxis campus, starter garage, Central Exchange vestibules, Brickwater alley and neighbor, Dock Watch, Pier Storage and Crane & Gear. They retain their distinct building owners. Region-wide atmosphere and road changes can still affect those views.

| District | Refitted | Measured place | Daylight comparison | What changed |
| --- | ---: | --- | --- | --- |
| Brickwater | 11 | Second Signal | [Before](playtest/urban-2036/before/brickwater-day.jpg) · [After](playtest/urban-2036/after/brickwater-day.jpg) | Factory sash, deep stone sills, clear thrift displays and lower delivery stock |
| Glassline | 15 | Helix Espresso | [Before](playtest/urban-2036/before/glassline-day.jpg) · [After](playtest/urban-2036/after/glassline-day.jpg) | Divided office glazing, fins and canopy, a fitted service island with suspended locator |
| Vesper Market | 12 | Threadline | [Before](playtest/urban-2036/before/vesper-market-day.jpg) · [After](playtest/urban-2036/after/vesper-market-day.jpg) | Shorter shop bays, merchandise behind glass and High Street stalls in the original vendor envelope |
| North Quay | 14 | Quay Standard | [Before](playtest/urban-2036/before/north-quay-day.jpg) · [After](playtest/urban-2036/after/north-quay-day.jpg) | Paired projecting balconies with returns, rails and low sills |
| West Docks | 7 | Nine Logistics | [Before](playtest/urban-2036/before/west-docks-day.jpg) · [After](playtest/urban-2036/after/west-docks-day.jpg) | Removed the shutter slabs across the sign. Added high industrial windows and roof monitors |
| Afterhours | 15 | Nocturne | [Before at night](playtest/urban-2036/before/afterhours-night.jpg) · [After at night](playtest/urban-2036/after/afterhours-night.jpg) | Narrow room bays and selective warm or cool occupancy replace strips across the windows |
| Horizon Gardens | 10 | Eastside Fire 4 | [Before](playtest/urban-2036/before/horizon-gardens-day.jpg) · [After](playtest/urban-2036/after/horizon-gardens-day.jpg) | Real entrance and flanking rescue cabinets replace the flat engine silhouette. The original interaction stays in place |
| Southworks | 14 | Municipal Works | [Before](playtest/urban-2036/before/southworks-day.jpg) · [After](playtest/urban-2036/after/southworks-day.jpg) | Removed the pipe through the entrance, shifted drainage to the flanks and exposed the service benches |

The first native candidate showed the inner fascia clipping the business name from a pedestrian viewpoint. The current model puts the sign at the outer canopy edge. The first inspection driver called the Horizon Gardens camera “Horizon Health” from the ordinary lot-name list. The civic register and image show Eastside Fire 4 at (3, −1), west lot. Both paired raw manifests retain the original tag. The viewer and current driver identify the site by the civic register.

## Construction and ownership

* The [Blender 5.3 source](../tools/art/author_shop_row.py) exports [18 named meshes](../assets/models/nightgrid/shop_row/source.json), 24,112 triangles in the library. The front is at local Z = 0 and faces −Z. The real 9.6 m room has two 3.4 m flanks, an unobstructed 2.8 × 3.05 m hinge envelope, a second floor at 4.1 m and an enclosed upper volume from 8.2 m. Only the three infill visuals change in stage zero. The same wall planes, moving leaf, worktops, partitions, ramp and guard collisions are retained. The two flanking glass areas and upper clerestory show real rooms. More distant upper stories are closed proxies.
* [ShopRow](../scripts/shop_row.gd) assigns the facade family by district and existing construction material. Courses fit the lot width, depth and remaining height. The census identified 31 shared floor stacks. The [glazing shader](../shaders/row_glass.gdshader) reads an individual pane island and a stable building/floor origin. Occupancy follows the existing clock. The three canopy lenses use the existing practical lighting pool. There is no per-window script, disk access in the render loop or new light pool.
* Imported geometry uses hard-edge planar UVs at a two-metre repeat except for the glazing islands. Godot builds tangents, shadow meshes and import LODs. The [Crane & Gear scans](../assets/models/nightgrid/crane_gear/SOURCE.json), [curb concrete](../assets/models/nightgrid/central_exchange_curb/SOURCE.json), [masonry](../assets/pbr/polyhaven/SOURCE.json) and [walnut and terrazzo](../assets/pbr/synaxis_breakroom/SOURCE.json) reuse the existing CC0 sources. Packed maps share AO in red and roughness in green. Updated mip generation and normal import settings are in the texture sidecars. No new high-poly bake or authored distance HLOD is included.
* Fourteen wall and liner pieces share three structural batches per walk-in. Their full-range shadow behavior is independent of the 45 m furnishing range. Collision stays on the original owner. Existing fixture colors and venue and civic sign ownership remain independent. The [Helix interior before](playtest/urban-2036/before/glassline-interior.jpg) and [after](playtest/urban-2036/after/glassline-interior.jpg) show the service counter from the same position.
* The [wet road](PHOTO_ROAD_NETWORK.md) receives a cross-section coordinate and weather film, with wheel paths, shoulder accumulation and local depressions. [Central Exchange](CENTRAL_EXCHANGE_ORIGINAL_CURB_KIT.md) has 48 drain grates and eight returns between the pavement and the road. Compare the [wet curb before](playtest/urban-2036/before/exchange-curb-wet.jpg) and [after](playtest/urban-2036/after/exchange-curb-wet.jpg). The change is visual. The car physics surface, lane centers and intersections are unchanged.
* The clock keeps the Filmic preset, weather factors, comparison modes and existing render-option controls. Clear daylight fog density is 0.00145, night density 0.0062. The skyline benefits from roof variety on active lots. The distant ring has no new geography. No new authored sound, dialogue, mission, population, save key or business interaction is introduced.

## Regional Assembly

The [arrival block report](CASCADIA_SERVICE_LANES.md) lists the coordinates, profile choices and material sources. Six additional profiles replace twenty repeated rear shop facades and ten public facades. The Assembly check found 52 occupied sites, 32 named fronts and 20 rear buildings, with 766 placement and clearance probes. These six towns have exterior displays. They have no new walk-in interiors.

| Place | Daylight comparison | Street purpose |
| --- | --- | --- |
| Ironhaven | [Before](playtest/urban-2036/before/ironhaven-day.jpg) · [After](playtest/urban-2036/after/ironhaven-day.jpg) | Dispatch and converted mill at the crane approach |
| Silica Valley | [Before](playtest/urban-2036/before/silica-valley-day.jpg) · [After](playtest/urban-2036/after/silica-valley-day.jpg) | Lab glazing, instrument displays, rooftop exhaust and plant |
| Redwood Heights | [Before](playtest/urban-2036/before/redwood-heights-day.jpg) · [After](playtest/urban-2036/after/redwood-heights-day.jpg) | Timber duplexes and outfitter workshop |
| Ashford | [Before](playtest/urban-2036/before/ashford-day.jpg) · [After](playtest/urban-2036/after/ashford-day.jpg) | Residences, print and studio conversions |
| Saltmere | [Before](playtest/urban-2036/before/saltmere-day.jpg) · [After](playtest/urban-2036/after/saltmere-day.jpg) | Commuter housing and cold-store service lane |
| Delta Junction | [Before](playtest/urban-2036/before/delta-junction-day.jpg) · [After](playtest/urban-2036/after/delta-junction-day.jpg) | Processing and utility buildings behind the public row |

## Native results

Godot 4.8 stable (6b1d9928d) ran Forward+ on Vulkan at native 1920×1080, RTX 3060 12 GB, driver 621.47, seed 834726, 60 Hz physics, SSR, SSAO, fog and glow enabled, with the dummy audio driver. The two game entry points use separate isolated profiles. The driver skips the studio ident and menu, stages the player and moves the camera for stills. The [view comparison](playtest/urban-2036/views.json) matched 76 campaign and 54 Assembly camera and environment records. The repository includes all poses and 28 representative image pairs. The full 130-pair gallery stays with local QA output.

The film runs use fixed 30 fps for capture. They cover 127.37 m through Central Exchange in 261 frames and 98.42 m into Ironhaven in 204 frames. Both clips decoded end to end. The [timing traces](playtest/urban-2036/timing.json) come from separate, uncapped, input-driven rain traversals without capture readbacks. The final control and candidate use the same driver hash for each mode. The first staging attempt encountered a parked car. Timing and film start at x = 1.85 m in the campaign. Vehicle condition stayed at 100% and the timing runs retained window focus.

| Route and lap | Build | p50 ms | p95 ms | p99 ms | Worst ms |
| --- | --- | ---: | ---: | ---: | ---: |
| Exchange first | Main | 37.352 | 46.986 | 58.893 | 68.693 |
| Exchange first | Candidate | 38.028 | 47.487 | 52.021 | 58.466 |
| Exchange repeat | Main | 40.712 | 50.460 | 54.650 | 72.470 |
| Exchange repeat | Candidate | 41.361 | 51.452 | 56.676 | 68.183 |
| Ironhaven first | Main | 11.405 | 14.338 | 17.110 | 23.246 |
| Ironhaven first | Candidate | 11.362 | 14.820 | 16.758 | 21.854 |
| Ironhaven repeat | Main | 12.079 | 14.849 | 17.113 | 18.802 |
| Ironhaven repeat | Candidate | 12.262 | 16.184 | 17.711 | 18.966 |

| Repeat | Render CPU p95 ms | GPU p95 ms | Peak engine video MiB |
| --- | ---: | ---: | ---: |
| Exchange main | 22.397 | 14.509 | 1564.4 |
| Exchange candidate | 22.329 | 14.447 | 1450.5 |
| Ironhaven main | 4.503 | 8.368 | 1633.3 |
| Ironhaven candidate | 4.699 | 7.125 | 1517.2 |

**The 60 fps target remains open.** All 206 campaign repeat intervals and 21 of 610 regional repeats exceeded the 16.67 ms budget. Render CPU and GPU work can overlap. Sampled candidate process working sets peaked at approximately 4,172 MiB and 2,200 MiB respectively. Engine video counters exclude some driver allocations. This short test cannot establish sustained memory bounds or distinguish small regressions from run-to-run variation.

* Scene handoff on the timing runs took 24.09 s on main and 23.67 s on the candidate in campaign, 19.20 s and 18.74 s in Assembly. These intervals exclude engine startup.
* Across five loads per campaign lap the stage count fell from 45 to 29. First and repeat cumulative build work fell from 53.08 and 35.74 ms to 31.90 and 22.71 ms. Median repeat draws rose from 14,043 to 14,139. The sampled regional approach had already loaded its assets.
* A separate [opaque parcel occlusion trial](playtest/urban-2036/occlusion/summary.json) returned 37.37 / 48.52 / 57.56 ms on the campaign repeat. The higher p99 and limited route coverage leave the default unchanged.

## Playability checks

Both Windows exports passed package audits. The exported campaign fleet passed its drive and exit checks. A simulation-only packaged Assembly drive reached Ironhaven in 5,392 grounded ticks, saved, restored, exited and re-entered the port. The topology audit covered 42 ordered pairs, 16 directed links and 22,244 wheel samples. Isolated North Slip checks covered the wave field, surfing, fleet and restore. Focused scene tests covered the pedestrian director, occupied collision, staged streaming, garage, Synaxis staff circulation, walk-in access, practical lighting, curb placement and drainage. These checks leave a full campaign playthrough, live audio review, sustained driving across all fourteen locations and final human art acceptance outstanding.

## Review limits

The visuals remain provisional. At walking height the new glass exposes repeated room plans, hanging labels and blank walls. Many upper bays and corner treatments repeat. The broad sidewalls, nearly identical door sizes, limited shelf stock, undersized foliage and weak contact shadows remain visible. Wet asphalt uses a roofing bitumen scan with conspicuous directional streaks at grazing angles. The campaign clip shows blank sidewalls at the start and under the elevated track around 7–8 s. Ironhaven's approach around 3–6 s shows unoccupied shoulders, abrupt soil transitions and a very broad turning area. The short drives cannot exclude pop-in elsewhere.

A complete redevelopment still needs surveyed land-use changes, distinctive landmark and residential assets, working service alleys, more credible infrastructure and public furniture, localized material wear, proper road scans, weather shelter and pedestrian splashes, a distant skyline tied to actual parcels and native lighting comparisons. No new global illumination, reflection probe, volumetric tier or LightmapGI bake has been accepted. The approved boulevard reference image is absent from this checkout. These comparisons measure change from integrated main only.

To rebuild the two libraries, run Blender 5.3 from the project root with `--background --factory-startup --python-exit-code 1 --python tools/art/author_shop_row.py` and the [regional instructions](CASCADIA_SERVICE_LANES.md). Import the project in Godot 4.8, then use the [same paired inspection procedure](../tools/qa/urban_review.md) on each revision. Keep scratch output, engine profiles and authoring masters out of the game package.

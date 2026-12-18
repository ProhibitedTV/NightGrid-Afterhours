# Tideway • North Quay Exchange to Landing 04

Local Morrow Bay v3 pilot on the real city. Run Godot 4.8 from this checkout with `--path . -- --tideway-pilot`. The studio intro, title and opening follow their normal sequence. The pilot uses `user://saves/tideway_pilot.json` even when a creator slot flag is present. Omit the pilot flag to return to the existing city and slot.

**Find it.** From Central Exchange follow the northbound street along X = 0. The market is on your left beyond the last inland bus corridor. Continue through the signal at Z = −232, climb to the red shed, then follow the bend back down to X = −58. On foot start in the market aisle, leave east, turn north on the west sidewalk and use the west zebra at the last junction. Take the inside walk up to the level crossing. The open middle bay leads to the sea rail between dispatch and receiving. From there, set an inland waypoint to see a return route.

## City structure

This is the design hierarchy for expansion. Only the north landing and its tie-ins change playable geography in this pass. Coordinates below are X/Z metres in the current city, north up. The [regional drawing](../tools/asset_refinement/regional_concept.json) uses separate schematic kilometres.

| Band | Street and block pattern | Jobs, transit and terrain |
| --- | --- | --- |
| North water | Short fingers between the crane piers. Preserve sight lines over water at the ends of ordinary streets. Raise the public landing above the working edge. | Low produce and freight sheds. Make the walk to the market shorter than a trip around the block. Keep the crane decks in the industrial zone. |
| Quay to exchange | Use X = 0 as the public approach and X = −58 for return and servicing. Keep the food hall porous between the two. Transition to small lots and frequent doors on the Vesper side. | Bus stops at (−41, −112.75) and (75, −170.75) are inland. A future feeder needs a measured bay, queue space and accessible boarding. There is no scheduled pier stop. |
| Central employment spine | Concentrate height on Glassline podiums by the M-Line. Step down west into Vesper Market. Keep a view to the water on X = 0. | M-Line at Z = −58 links West Quay Gate, Brickwater Crossing, Central Exchange, Helix Terminal and East Gardens. Preserve Synaxis entrances, lifts and the campaign approach. |
| Western and southern working edge | Turn freight toward Pier Nine Depot and Southworks. Use shared rear courts behind Brickwater shop houses. Route night visitors toward Afterhours and Sable Square on foot. | Keep slow handcart access and truck turning space separate. Protect shift access and late bus transfers. Avoid sending depot traffic through the public aisle. |
| Eastern rise | At Horizon Commons change from straight collectors to contour streets with short stair shortcuts and a longer continuous graded route. | Place homes and neighborhood services along terraces. Preserve the independent ridge experiment until the two access systems have been tested together. |

The wider region keeps Morrow Bay as the transfer city, Ironhaven and Delta Junction as industrial and river freight destinations, Saltmere and Silica Valley on the peninsula and research corridor, Ashford around its university and Redwood Heights on the wooded uplands. These are regional roles. No new intercity route or settlement was activated.

## Pilot plan

```text
                       N      open water
    crane pier          ↑                          crane pier
    X −72            ┌──── Landing 04 ────┐         X +41
                     │ dispatch   receiving│
                 ╭───┴────────┬───────────┴───╮   Z −328
                 │       flat zebra           │
                 │                            │   Z −310
                 │     protected basin        │
       west ramp │                            │ east ramp
                 │                            │
shore  ──────────┼────────────────────────────┼────────────  −245
street ──────────┼────────────────────────────┼────────────  −232
                 │    North Quay Exchange     │
                 │      aisle → walk north ↑  │              −203
                 │                            │
               X −58                         X 0
```

The [survey](MORROW_BAY_QUAY_LIVE_PLACEMENT.md) found existing lots and infrastructure in the inland diagonal. The pilot preserves those lots. It uses two original 14 m roadheads, their signal equipment and zebra crossings. No terminal is opened in the default city. In pilot mode, the northern skyline proxies that stood in the shipping channel are omitted. The actual gantries and shore structures remain.

* [Alignment](../scripts/tideway_alignment.gd) stores station, offsets, elevations and projection. Two 65 m rises with 10 m vertical easements join R18 turns and a 22 m straight. The deck rises 2.74 m from the asphalt datum. Station increases from east to west. Two 4 m lanes are flanked by 3 m walks including 260 mm parapets. The four-metre transition under each existing approach takes up 88 mm between the old foundation and the asphalt.
* [Pier assembly](../scripts/tideway_pier.gd) builds nine static material batches once. Road, walks, parapets and painted structural steel cook collision from their faces. Crossheads and piles support the spans. The 22 × 11 m apron carries the portal shed, slatted screens and a central through aisle. Two distance-faded work lights serve the counters. Road lamps use visible diffusers without individual light nodes. The shed provides shelter, a through route, stocked counters and breakaway goods. The names on the fascia describe space use. There is no new vendor transaction, staffed job or ferry.
* [Perimeter](../scripts/city_perimeter.gd) owns the permanent deck independently of parcel streaming. The atlas and radar consume the same simplified line. Offshore guidance prices both returns to existing junctions including active street restrictions. Waypoint placement stays within the legacy city. Civilian traffic, pedestrian AI, police routing and transit still use their existing networks. Only the player uses the deck as a road.
* For another block, survey the full entrance and swept approaches first. Pick two surveyed junctions, author station and cross-section together, reserve a walk across the grade break, and derive the map and solid surfaces from that alignment. Retain parcel IDs as streaming keys. Extend legal turns, signal timing, road closures, sidewalk AI and emergency reachability before enabling through traffic. Do not duplicate this pier as a district generator.

### Provenance and boundaries

Original GDScript alignment and geometry. The road shares the city's Poly Haven CC0 bitumen material including weather updates. Walks use the existing CC0 concrete scan, with the city material library on structural surfaces. The shore market kit supplies the stock, wood counters and carton behavior via [the existing Anubis integration](ANUBIS_NORTH_QUAY_MARKET.md), including its fallback rules. Bollards and planters use the city's fitted street furniture. No downloaded models, audio or new rights assumptions. Existing ambience, footstep, engine and impact systems remain responsible for sound. No additional voice budget or dialogue. Audio was disabled during GPU timing.

The pilot leaves fixed 60 Hz physics and uncapped project rendering unchanged. The geometry pass does not establish accessibility compliance, safety under traffic, structural engineering certification, night readability or final visual quality. The existing inland sidewalks still share the foundation collider. The harbor horizon, concrete shimmer, sparse waterside activity and distant city draw cost remain visible review items.

## Repeatable local checks

Use an imported checkout and PowerShell 7. Each run creates a new temporary profile, prints its output path and restores the previous environment. Supply `-Godot <console.exe>` if the default 4.8 path differs. Run native modes only when no concurrent render or Halo test is active.

```powershell
./tools/qa/run_tideway.ps1 -Mode Proof
./tools/qa/run_tideway.ps1 -Mode Pair
./tools/qa/run_tideway.ps1 -Mode Drive
./tools/qa/run_tideway.ps1 -Mode Photos
```

Proof uses real Main actors with staged initial positions, fixed simulation steps and controlled world processing. It reads the isolated save in a second process through the normal entry scene. Pair uses the studio handoff and the same loaded market and noon cameras with and without the pilot. It holds world and parcel processing for a repeatable camera test. Drive and Photos start through the studio with the title already acknowledged, place the player by the first existing parked car at (2, −218), use normal vehicle entry, then apply driving inputs with scripted chase yaw and active game processing. Photos includes image readbacks, which disqualify that trace for timing.

## Follow-up on frame pacing

See [the matched Windows pacing study](TIDEWAY_FRAME_PACING.md) for the resource-sharing pilot, the warehouse fix, comparison screenshots protocol and the unresolved long stalls. The original results below remain the historical baseline.

## Verification on Anubis • 2026-12-17

Runtime revision `8c21572e563dfd349acaed108c918ed526d60851`, based on `98a29b1196475b23f4d9b39f65429db403ffd774`. Godot 4.8.stable.official.6b1d9928d, Windows Forward+/Vulkan 1.4.357, RTX 3060, 1920 × 1080 fullscreen, VSync disabled, Dummy audio, seed 834726. Each native launch checked for active Halo tests and renders first. No engine or project frame limit was changed. The review captures are viewport PNG readbacks. No art references or generated images enter this comparison.

### Geometry and controls

* 2,095 floor rays across five offsets, maximum sampled centerline grade 4.990%. 418 car-size lane sweeps and 416 side probes checked deck edges and the intended open apron. The closure case rerouted to a 233.26 m road path. Both map views returned the same 28 control points.
* Real player input passed 64 goals from the original aisle across the marked intersection, up to the shed and back down the other ramp. Ground contact held for all 2,473 walking ticks. A second headless process restored the landing save at (−29.03, 3.70, −340.18) and remained grounded.
* The first parked vehicle ran the complete approach and both bends in 1,733 physics ticks at about 31 km/h. Maximum measured lane-center error was 0.204 m with zero airborne ticks and condition 100. Initial positions were staged. No manual controller run, hostile traffic, bus turning test or accessibility audit is implied.
* The ten other passing invocations were coastal perimeter, Horizon Ridge with its own flag, HUD radar, atomic save, canonical save boot, street route, road restrictions with graph parity, photo road network, studio intro and the existing quay link proof with Tideway on. The latter retained 159 rays, 12 sweep cases and six grounded player legs.

### Native comparison

Each row covers 150 focused draws in a separate route pass. Times are milliseconds between completed draws with the first sample starting at camera setup. Viewport CPU and GPU times overlap. The only shared route is the 48 m approach at X = 2, Z = −192 to −240. Baseline means the same code with the flag off. The baseline wall prevents an offshore comparison. The matched views use 12:30 and 62° vertical FOV. The first launch may warm driver caches for the next. These numbers do not establish causality.

| Camera pass | Median | p95 | p99 | Max | >16.67 | >33.3 | Render CPU p95 | GPU p95 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Baseline first | 16.74 | 35.69 | 154.70 | 162.22 | 82 | 8 | 1.42 | 4.59 |
| Baseline repeat | 16.54 | 17.44 | 19.03 | 22.05 | 75 | 0 | 1.50 | 5.83 |
| Pilot first | 16.67 | 17.25 | 35.06 | 116.28 | 76 | 2 | 1.52 | 4.30 |
| Pilot repeat | 16.66 | 17.55 | 17.83 | 17.91 | 75 | 0 | 1.68 | 5.61 |
| Pier first | 17.34 | 27.99 | 33.12 | 43.91 | 103 | 1 | 16.31 | 7.09 |
| Pier repeat | 17.39 | 28.52 | 29.92 | 30.10 | 99 | 0 | 15.44 | 7.12 |

Both approaches peaked on the first sample. Treat these as first views, without assuming empty shader caches. The repeat approach averaged 194 draws with the pilot off and 238 on. Looking back at the city from the loop reached 6,719 draws. Profile visible parcel and shadow submission on that return leg before widening the pilot. The render timings suggest CPU pressure there. They do not explain every stall.

### Live drive with the F8 recorder

These are engine process deltas, separate from the wall-clock camera comparison. The live drive started at 16:15 game time. The recorder started before entry, with no image readbacks. Values use nearest-rank quantiles and strict thresholds on exported milliseconds.

| Run | Frames | Median | p95 | p99 | Max | >16.67 | >33.3 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Development run before closing the apron returns | 1,344 | 16.667 | 30.635 | 108.505 | 148.172 | 433 | 44 |
| Committed pilot | 1,485 | 16.667 | 30.000 | 32.837 | 48.738 | 340 | 13 |

**60 FPS remains unverified and the measured frame budget was missed.** The earlier 148 ms cluster at the first bend did not repeat. Neither its cause nor a fix is established. The committed run recorded six block loads, 60 build stages and 65.82 ms total build time, at most 27.03 ms in a sample. None of the 13 frames over 33.3 ms reported a positive build delta. This counter cannot rule out downstream uploads, physics or driver work. Both flag states also report ObjectDB leaks on native process exit. A longer test with per-frame CPU stacks, GPU submission, reverse launch order, night and traffic variations is still needed. Keep this opt-in.

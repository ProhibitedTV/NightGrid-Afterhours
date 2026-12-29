# Morrow Bay survey • layout 2, atlas schema 1

Surveyed the ordinary campaign at [3530d58e](https://github.com/ProhibitedTV/NightGrid-Afterhours/tree/3530d58eb7e578f9ed01efe0b8af53b41197858d) using Godot 4.8. The [inventory](atlas-v1.json) is a read-only reference for authors. Gameplay continues to use WorldPlan, the street graph, the registered services and the streamed scenes. The Assembly and optional alternate campus are outside this census.

## Orientation

Right-handed metres. X increases east, Y up, Z south. The origin is Central Exchange at street level. Each cell is 58 m square. A block ID gives its northwest junction. The center is 29 m east and south of that junction. Each non-landmark block has a west lot (0) and east lot (1). Their public planes sit 14.88 m north of center. The independent alley entrance is on the east wall of the west lot.

```text
   x  -4  -3  -2  -1   0   1   2   3
 z
-4    N   N   N   NX  N   N   N   N
-3    W   V   V   V   G   G   G   H
-2    W   V   LC  V   HT  G   G   H
      ───────── M-Line z = -58 ───────
-1    W   V   V   V   G   G   G   H
 0    PD  B   FC  B   A   A   A   HC
 1    W   B   B*  B   A   SS  A   H
 2    W   B   B   B   A   A   A   H
 3    S   S   S   S   SH  S   S   S
```

N North Quay, W West Docks, V Vesper Market, G Glassline, H Horizon Gardens, B Brickwater, A Afterhours, S Southworks. B* marks Night Shift Repairs. NX North Quay Exchange, LC Lantern Court, HT Helix Terminal, PD Pier Nine Depot, FC Foundry Commons, HC Horizon Commons, SS Sable Square, SH Southworks Hall. The rail station called Helix Terminal has its own rail coordinates.

## Reproduce

Run at the repository root with a disposable Godot user profile.

```text
godot --headless --path . --import --quit
godot --headless --path . --script res://tools/qa/city_survey.gd
python tools/qa/check_city_survey.py --live
python -m unittest discover -s tools/qa -p test_city_survey.py -v
```

After an intentional layout edit, use `python tools/qa/check_city_survey.py --snapshot` and diff `qa-output/atlas-v1.json` against the committed atlas. Inspect each affected entry, physical opening, ownership conflict and sightline before adopting a new record. The snapshot command only writes in qa-output. Normal startup never reads it. Preflight compares all rows after importing real scenes and rejects changed source digests.

## Schema

- The top-level schema, layout and revision bind the file to the authored campaign. Sources are SHA-256 over LF-normalized GDScript. The [checker](../../tools/qa/check_city_survey.py) is the executable schema. The [family table](families-v1.json) gives review budgets and default district sections.
- Blocks carry center XYZ, district, landmark name or an empty string and edges in north, east, south, west order. Street records contain graph ID, start XZ and end XZ. All 144 are from the existing street graph. The asphalt uses 7 m half-width. Typical curb centers sit 20.8 m from block center, Y 0.18, with 0.48 m width and 0.24 m height. Retain the Central Exchange corner replacements, Lantern Garage driveway and Relay apron cuts in CityDetails.
- Walk candidates carry the population link ID and two XYZ endpoints. These 256 segments require physical certification before activation. Stations carry ID, name, track center at platform height and entrance XYZ. Train level is Y 12.7. Rail, bus and traffic route owners keep their own boarding and clearance rules.
- Each parcel has a block and slot ID, district, use, nominal profile size (width, height, depth), public and rear plane centers, finish, owner script, principal model where applicable, family, roof, priority and accessible levels. Profiles measure the reserved lot. The office, garage and bespoke walls have their own built envelopes. Boxes are sampled world-space center and size pairs for architectural collision AABBs. Ordinary lots include masses and jambs. The survey excludes moving leaves and most furnishings. Workshop boxes are listed separately. The HQ includes static fit-out and a separate count of upper workfloors. Courses count visible repeated upper sections, independent of playable floors.
- Access contains kind, world XYZ and clear width and height when known. Empty means no surveyed opening. A curb interaction is a separate site triplet with ID, public label and service XYZ. The 30 sites must each own exactly one public sign. Keys for ordinary shop signs are decorative and do not create service IDs. Checkpoint entries identify authored home and lobby anchors.
- 101 lots have a standard walk-in threshold. Of these, 98 use the shared shop row. Three retain the earlier Vesper or home shell. Nine use preserved bespoke collision, plus the garage and headquarters. No projected LOD budget is a measurement.

## Survey cameras and sightlines

[Windows manifest](brickwater-cameras.json) records the six unedited JPEG hashes, transforms, seed, weather, display settings, tool hash and source revision. To repeat, set URBAN_OUTPUT to an absolute directory under qa-output/urban and APPDATA and LOCALAPPDATA to its roaming and local subdirectories. Launch the Windows Godot console binary with `--path . --rendering-method forward_plus --rendering-driver vulkan --windowed --borderless --resolution 1920x1080 --audio-driver Dummy --script res://tools/qa/atlas_views.gd -- --forge-pair`. The readbacks and timings remain local. This review harness logged an ObjectDB warning on exit.

At 12:00 and 22:06 the north camera at (-86.8, 1.72, 68.2) looks through the service gap past the cable crossing toward a distant mass in haze. Its center ray had no layer-one hit within 170 m. The reverse at Z 105.8 sees the waste container, brick returns, services and overhead structure. The long physical sightline meets the existing M-Line pier near Z -46.11, beyond the immediate view. From the adjoining street at (-74, 1.72, 58), Furnace Skewers occupies the east bay. The center ray hits the preserved west wall at X -89.65. Preserve the slot and its occluders. A far ray alone cannot identify a skyline asset.

## Ownership and conversion order

| Owner and former variation | Current decision | Risk and check |
| --- | --- | --- |
| world_plan, game_session, city_details | Fixed LOT_ROWS, explicit outer assignments, fixed variant index, read-only diagnostic seed 834726 | Changing depth shifts rear collision. Compare seeded signatures and every live parcel. |
| CityDetails staging, flora, building and road trim | Reproducible scenery. Preserve block RNG state through staging, window lights, patches, planted positions and static signs. | Avoid duplicate props on load. Road surfaces belong to photo_road_network and the curb exceptions above. |
| shop_row, venue_system, civic_services, clothing_store, arms_dealer | Fixed public identity wins over fallback signs. Service triggers and door hinges use different datums. | Reject two owners of the same placard. Check accesses, staff positions and door swing before replacing a facade. |
| world, morrow_street_graph, traffic_system, rail_system | Fixed roads, stations and loops. Traffic spacing, vehicle occupancy and schedules are dynamic. | Keep signal nodes and road paint aligned. Recheck buses, boarding and entrapped exits. |
| sidewalk_population, civilian_routines, logical_traffic, ambient_civic_ledger, synaxis_staff | Fixed candidate geometry with dynamic assignments, witnesses and incidents. | Certify paths against the loaded world and bound active agents. |
| brickwater_atmosphere, local_drifting_mist, audio owners, studio intro, logger | Time, sound, effects and evidence only. They have no placement authority. | Preserve clocks, options and replay inputs. |
| GameSession and campaign restore | Current schema 2 validates layout and revision and rejects seed or manifest fields. The earlier v1 generator is already retired. | Keep the existing incompatible-slot and atomic-save checks. No migration or saved file changes in this survey. |

First verify stable IDs against this baseline. Next stage the pilot and one ordinary block through a provider in a test scene. Compare shell collision and connectors before visual streaming. Exercise adjacent unload, reload, occupied doorways, service reachability, train and bus links before switching an owner. Finally verify new games, restored campaign positions and native traversal before retiring any compatibility entry point.

Retain `expansion_smoke`, `atomic_save_smoke`, `staged_city_streaming_smoke`, `shop_row_smoke` and `transport_smoke`. Seed arguments in existing test and capture calls exercise independence. Tests that expect per-save lot selection or migration of an old world manifest should be replaced with fixed-layout comparisons. The survey leaves all current save paths intact.

See the [district production guide](DISTRICTS.md) before preparing a replacement.

# Vehicle register v1

[Machine-readable register](vehicle_families.json) · [Historical November study](AUTOMOTIVE_STUDIO_INVENTORY.md)

This is a campaign census at `c6d7f4a8`. The fleet sources
were also checked against main `98d75ceb`. A clean Godot 4.8
headless launch enumerated world.cars, city_fleet, parking metadata, live
collision shapes, routine patrols, traffic IDs, bus IDs and baked wheel
poses before travel. This is an inventory. Art approval, performance
qualification and commercial rights remain separate.

## Runtime register

The permanent roster contains **12 indexed cars plus 7 separate city vehicles**.
Indices are zero-based. City bays show X, Z in metres. Dimensions are full
city collision boxes in width, height, length order. Axles are longitudinal
offsets, with the front toward negative Z. Civilian counts are from the
default physical traffic fleet. They exclude patrols and buses.

| Family | Original indices | City bay | Civilian | City box in m | Axles in m |
| --- | --- | --- | ---: | --- | --- |
| Cinder R9 | 2, 6, 8 | -5, 18 | 3 | 2.03 × 1.31 × 4.66 | -1.43, 1.44 |
| Kestrel S6 | 0, 1, 3, 4, 5, 7, 9, 10, 11 | -5, -27 | 7 | 2.2 × 1.77 × 4.7 | -1.4, 1.43 |
| Kite RS | – | 5, 34 | 5 | 1.79 × 1.445 × 3.86 | -1.24, 1.235 |
| Regent LX | – | -53, -35 | 4 | 1.954 × 1.477 × 5.08 | -1.55, 1.46 |
| Relay C8 | – | -63, 26 | 2 | 2.054 × 2.358 × 5.512 | -1.756, 1.661 |
| Tor T4 | – | 63, -27 | 2 | 2.118 × 1.873 × 5.382 | -1.682, 1.568 |
| Vesper V2 | – | 5, -18 | 2 | 2.01 × 1.35 × 4.52 | -1.38, 1.33 |

- [World](../../scripts/world.gd) creates these with the shared car controller.
  The original nine Kestrels and police use the street bake and keep the
  2.35 × 1.65 × 4.70 m hitbox, dedicated audio and taxi passenger door.
  Two routine patrols circulate. The separate dispatch limit is five
  active or returning units. Police use their own siren and warning kit.
- [Car definitions](../../scripts/road_car_catalog.gd) supply full-size city
  bodies. The Cinder has scissor doors, projectors and its own instrument
  cluster. Six imported bodies use hinged doors and socket-based lights.
  Shared paint and glazing shaders require coordinated material changes.
  Car-specific source manifests and recipes are in the JSON.
- Civilian traffic has 25 identities on four loops (8, 7, 6, 4).
  The former single sedan has been replaced by closed-door derivatives
  of all seven families. Each uses the 2.25 × 1.55 × 4.55 m collision box.
  The baked wheel positions in the JSON include the actual scaled fit.
  `--pooled-traffic` keeps at most 16 physical leases. Do not infer
  the active count from the model roster. #89 and #96 cover that mode.
- Four city buses serve 16 stops in two loop pairs. Each uses the
  procedural coach, a 2.70 × 2.85 × 8.30 m box and axles at ±2.55 m.
  Dwell controls boarding. The bus lacks a finished DCC coach and cabin.
  Passing vehicles share the spatial traffic audio owner.
- Save v2 preserves the original index order, separate city IDs, driver
  state and charges. Assembly uses loan vehicles instead of city bays.
  Never interpret showroom order as a save index.

## Branch reconciliation

The JSON pins the last heads of three closed, unmerged PRs. Their references
are historical, even where later work reached main separately.

| Source | Disposition |
| --- | --- |
| [#218](https://github.com/ProhibitedTV/NightGrid-Afterhours/pull/218) | Its red sports-fastback language is stale. Retain the fascia design study, manufacturing details and tooling for inspection. Refit any useful ducts or fasteners against the upright utility package before reuse. |
| [#219](https://github.com/ProhibitedTV/NightGrid-Afterhours/pull/219) | Keep rear closure geometry and collision checks as reference. Recheck the hatch, seams and lamp mounts against the current utility rig. No inherited sign-off. |
| [#220](https://github.com/ProhibitedTV/NightGrid-Afterhours/pull/220) | The Cinder slot set remains 2, 6 and 8. Its glTF, low bonnet, two-seat package and scissor-door design belong exclusively to R9. |

The [corrected brief](../asset_forge/KESTREL_S6_PRODUCTION_BRIEF.md)
retains the original image paths. Jade Wash is Cinder direction.
For Kestrel approval, use front, side, rear and roof orthographics on a
common scale with tire contact, axle centers, sill, lamp heights, closed
hatch and open clearance marked. Review the South Bus Works utility and
police variants together before new hero body modeling.

## Proposed family design sheets

These are design constraints for review. No new manufacturer names or brand
marks have been approved. Treat the existing family names as working marques.

| Family and work | Front | Side | Rear | Materials and interior |
| --- | --- | --- | --- | --- |
| Kestrel S6 · #20, #184, #210–217 | Upright shallow lamps, protective corners | Tall glazed cargo section, durable lower trim | Near-vertical hatch, corner lamps, low load lip | Satin utility paint, replaceable rub strips, broad work display. Inspect salt wear at West Docks. |
| Cinder R9 · #221–227, #230 | Low ducted nose and narrow projector housings | Strong sill and long cooling inlet behind the door | Short tail, heat outlet and separated brake optics | Fine metallic paint, restrained carbon inserts and driver-focused cluster. Keep Glassline finishes clean. |
| Commuter family · #234 | Practical short overhang, legible paired lamps | Retain each donor wheelbase and roof class | Simple visible brake graphics | Shared durable enamel, economical trim and compact controls. More road film on the Southworks fleet. |
| City bus · #228, #234 | Large service glass and destination band | Continuous passenger window line above service doors | Broad access panel and high stop lamps | Transit enamel, replaceable bumper corners, high driver binnacle. Add curb wear near the lower panels. |
| Vesper V2 · #237 | Recessed lamps | Open roof and low beltline | Tapered rear deck | Protect the cockpit sightline and upholstery edges. |

#228 owns the register and art direction. #229 tracks this census.
#230 starts with the R9 optic, #231 covers surface production, #232 covers
rig and LOD contracts, and #233 covers paired S6 and R9 native review.
#234 also includes Kite, Regent, Tor and Relay. #274 covers transition costs.
Do not assume editable Blender masters for the script-generated bodies,
traffic bake or bus. The [Blender pilot](BLENDER_HARD_SURFACE_PIPELINE.md)
is component work. The historical study remains available for comparison.

## Audit

Use the campaign scene without flags. Check each original vehicle's
`vehicle_id` against PARKED_IDS and the Cinder indices against
R9_PAID_PARKING_SLOTS. Check each city vehicle's BoxShape3D against
DATA, then group SurfaceTraffic.fleet by traffic_model, separating buses.
The machine register lists every ambient ID so a changed mapping cannot
hide behind the same total count. Recheck using the campaign fleet,
civilian coachwork, bus coachwork, pooled traffic and transport regressions
and `python tools/vehicles/validate_motor_pool.py`. Re-audit after edits
to the roster, spawners, baking recipe or rig files.

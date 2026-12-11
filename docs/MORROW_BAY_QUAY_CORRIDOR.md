# Morrow Bay v3: Central Exchange to North Quay

**Offline concept, not a road in the game.** This extends the repository's validated v3 centerline study on the same X/Z coordinate system. The 464 m playable v2 grid, original 58 m streaming cells, all saves, and world scripts are unchanged.

## Lay the collector; hold the diagonal

The first candidate for a three-dimensional survey is the **164 m quay collector north of the M-Line**, following three named v3 study segments. A **14 m conceptual paved width** gives us two 3.25 m through lanes and room for curb functions; allow **2.4 m clear sidewalks** plus 1.2 m furniture strip on both sides. Proposed collector design speed is 30 km/h. Reserve the diagonal for the 18 m through corridor, not deliveries or curb stops.

The overlay found an actual constraint: the diagonal approach passes **0.78 m from the center of the M-Line footing at X −29, Z −46.9**. Its street envelope conflicts with the existing footing (−13.73 m conservative plan margin); the northern collector is separated by at least +20.05 m from these modeled footing envelopes. Do **not** move the piers or declare that intersection buildable. Start on the north side with its existing-grid handoff protected. Realign the diagonal or design an approved separated crossing after a full 3D clearance survey.

- **Transfers:** Protect the station/platform/lift system and existing inner/outer bus-loop anchors. A conceptual pair of 22 × 3.2 m feeder bays, 117 m apart at this compressed game scale, keeps stopped service out of the two through lanes. The walk link starts at the existing Central Exchange M-Line ground lift datum, not at the middle of the elevated track.
- **Goods versus people:** Put market deliveries and short-stay unloading on a proposed bay on the west local approach, not along the northbound collector. The public approach links the market to a marked crossing south of its frontage instead of routing through the loading area. Provide ramp/turn-out space, level boarding and crossing landings, and a second pedestrian approach in surveyed design. Preserve the market's stalls and circulation.
- **Frontages:** Build one small-footprint public concourse/retail entrance at the transfer corner as a later authored pilot. Keep civic paths direct; reserve the other corner for service circulation. Every changed building must have a usable ground-floor interior, real threshold and doorway, unobstructed walk path, working egress, and actual player walk-in/walk-out coverage. Preserve Dock 9, Blue Hour, existing market access and any unrelated interiors until their actual coordinates/footprints are surveyed.
- **Water and terrain:** Proposed collector retains at least 3.4 m horizontal envelope clearance from the **simulated** harbor, not a real coast datum or support-wall design. Survey quayside grades, crown/crossfall, drainage outlets, terrain joins, raised crossing grades, and accessible platform slopes before creating roads or collisions. No fill beyond current harbor edge is assumed.
- **Turning:** A conservative centerline tangent check tests a conceptual 12 m radius: quay turn needs 12.76 m versus 15.0 m allowed; the acute northeast diagonal-to-north collector bus turn would need 28.29 m versus 21.0 m and must stay prohibited. This is not a swept envelope of the actual City Loop bus; model vehicle wheelbase, overhang, mirror position and opposing traffic before approving movement.

## Reproduce

```bash
python3 tools/asset_refinement/morrow_quay_corridor.py --source-root . --out /tmp/morrow-quay-corridor
python3 -m unittest discover -s tools/asset_refinement -p test_morrow_quay_corridor.py -v
```

Emits SVG and JSON with measured geometry gates, current anchor coordinates, planned curb uses and the rail conflict. There is no runtime loader. Ground anchor pins are from `rail_system.gd`, `traffic_system.gd`, `world_plan.gd`, and `city_perimeter.gd`; the script fails closed if those source datums change. Underlying concept is `street_network_candidates.py`.

Before even an opt-in 3D pilot, survey live parcel footprints, pillar/undercarriage clearance, doors, internal routes and legacy slope; simulate car, emergency/service vehicle and bus turn paths plus signal phases, verify route/minimap/AI/pedestrian alignment, and measure recorded native perf. Stage an explicit irregular-collector layout version with named/safe spawn/resume anchors. Keep the existing grid and save files byte-for-byte until reviewed acceptance; do not silently reinterpret coordinates. A 2D pass is not permission to change production topology.

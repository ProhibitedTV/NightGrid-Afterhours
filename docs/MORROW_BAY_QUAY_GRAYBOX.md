# Morrow Bay: interactive quay collector survey fixture

**Opt-in only.** This separate Godot 4.8 fixture implements the 164 m north-side collector in neutral graybox geometry. It does not touch Morrow Bay's normal scene, current grid, save schema, traffic, door IDs, or gameplay settings. It does not build the blocked diagonal or alter the M-Line supports.

## Run

```bash
godot --path . --rendering-method gl_compatibility --script tools/qa/quay_collector_graybox.gd
godot --headless --path . --fixed-fps 60 --script tools/qa/quay_collector_graybox.gd -- --walk-test
godot --path . --rendering-method gl_compatibility --resolution 1152x648 --script tools/qa/quay_collector_graybox.gd -- --capture /tmp/quay-overview.png
godot --path . --rendering-method gl_compatibility --resolution 1152x648 --script tools/qa/quay_collector_graybox.gd -- --capture /tmp/quay-market.png --capture-walk
```

In the fixture: WASD and mouse to walk; Escape releases the pointer, click recaptures it. It launches at the transfer concourse. Walk north to the painted crossing, then cross to the market. Exiting the window returns to the desktop. Capture mode renders one scene view and exits; it does not use production screenshots.

The collector is centered at X −5 and runs from Z −68 to Z −232, with a physical 14 m paved road. It retains the existing flat road datum Y 0.008; the 0.12 m street-to-sidewalk height difference is modeled with walkable crossing ramps. Purple-gray rail, existing pier and lift are measured spatial proxies. The water edge is Z −246. The crosswalk accesses an open stall aisle under the market canopy. The prototype concourse is a separate 16 m wide room with a real doorway, service counter, walk space and roof coverage. The cyan bays are potential transit loading points; the separate orange bay is a service-area concept.

The automated fixed-step capsule has to enter the concourse, go past the doorway, exit, walk along the sidewalk, cross to the market, pass two rows of stalls, leave and return across the marked crossing. A 2.5 × 10.5 m physical bus **envelope**, not a traffic actor, sweeps 149 m along the proposed northbound lane without collision, then must hit the solid quay barrier instead of entering the water. This checks the straight route and barrier, not turning or full vehicle dynamics.

**Still needed before a playable city integration:** exact terrain and drainage survey, full live-building/rail footprint overlap and junction clearance, actual car/bus turns and opposing traffic, both pedestrian approaches, live collision, state migration and real RTX 3060 performance. The stand-alone fixture is not proof of those gates.

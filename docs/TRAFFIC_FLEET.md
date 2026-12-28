# Street traffic

Both the 25-car population and the optional lease pool use the same seven
street models. The route ID picks the model independently of the actor slot
and of the seeded paint RNG. The four boardable buses, police, player cars
and save identifiers retain their existing owners.

## Source and rebuild

From the imported project run Godot 4.8 with a real rendering device.
The editor build needs the native skinning path to freeze the seated pose.

```
godot --path . --audio-driver Dummy --script tools/art/bake_traffic_fleet.gd
```

The input is the project's Cinder and imported vehicle rigs, including
FleetFinishes, the source wheel pivots, alloy and tire geometry, registration
atlas and cabin. Drivers use the [public resident cast](../assets/models/nightgrid/residents/SOURCE.md)
and existing seated pose, frozen at build time. Color samples from resident
textures are stored per vertex, with no runtime skeletons. No new external
models or textures are needed. Commit the compressed motor_pool/traffic.res
alongside changes to those inputs. The offline tool is never run in traffic.

For the original nine S6 drive slots, police and five Synaxis displays,
rebuild the empty full-size cabin and the matching parked shadow batch.

```
godot --headless --path . --script tools/art/bake_traffic_fleet.gd -- --street-s6
godot --headless --path . --script tools/art/bake_exchange_depth.gd
```

Commit motor_pool/street_s6.res and shop_row/exchange_depth.res together.
The fixed displays and the drive slots share the same imported body and
wheel geometry. Each wheel can steer or roll independently of the body.
The drivable S6 keeps its electric drivetrain sound and detachable splitter.
Its seats use the same driver and passenger placement as the imported S6.

The traffic body combines trim, paint, glazing and registration into four surfaces.
One four-instance MultiMesh per car spins two wheel surfaces. Brake calipers
stay on the body. Godot generates index LODs from each batch. The same
source mesh is shared until impact, which deforms a private copy. Surface
counts exclude shadows, depth and other passes.

The original lane poses have y = 1 m. Fit each rig uniformly within the
2.25 by 4.55 m collision footprint and set the tire contact to the asphalt
at y = 0.008 m. Larger vehicles consequently look smaller than their
drivable equivalents. Tall rooflines can extend above the existing 1.55 m
traffic collider. No traffic physics or save schema changes. Driver poses
are fixed. Plates and commercial markings are shared by model.

## Checks

The seated courier uses vehicle-specific hip, knee, ankle and boot poses.
The driving and entry clips are fitted once per seat and cached in the
existing animation library. Floor values in scripts/driver_footwell.gd are
local to the car. Recheck them against the body mesh after chassis changes.
Run tests/driver_footwell_smoke.gd to skin the boot vertices on the CPU for
both original slots and all seven street cars. Check underbody clearance at
wheel height in the renderer as well.

Use the civilian_car_coachwork, traffic_wheel_motion, vehicle_crash,
pooled_traffic and transport smoke tests under tests/. In a connected
campaign check the four loop roads including the central and waterfront
crossings. Look for vehicle contact at crosswalks, correct wheel direction
on both sides, changing brake lamps and route lettering on the stop faces.
The atlas is on M and the city directory is on Shift+M.

### Taxi door

The original parked S6 uses the closed mesh until a passenger boards or leaves.
Run `godot --headless --path . --script tools/art/bake_traffic_fleet.gd -- --passenger-s6`
to regenerate `motor_pool/s6_passenger.res` from the same original S6 rig, finishes,
hinge and mesh LOD process. This split preserves the right front panel
and its hinge. It never replaces the stock fleet or its parked shadow bake.
The vehicle job checkpoint test exercises the swing and restores the closed shell.

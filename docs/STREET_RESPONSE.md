# Sidewalk alerts and recovery

The world now connects hard contact from an occupied car to the existing pedestrian director. Its 15 m response samples the car body once per damage event. A scrape, an unattended car, loading damage and a secondary impact do not cause a second alert. Crashes alone leave heat unchanged.

A sustained, witnessed weapon draw uses the existing wanted system's observation interval and reporting cooldown. A brief draw that ends before a report triggers no crowd alert. A visible theft can draw civilian attention even when the witness is a civilian. The carrier and courier are excluded from the ray to the reported point. Other walls still block sight. A shot or hard collision can interrupt an ordinary alert. The twelve-slot pool only retreats along certified strips and waits at a safe endpoint until the regular routine can resume.

The existing VEHICLE_IMPACT effects bus plays the contact once. Combat effects, wanted notifications, ambient speech and captions retain their existing owners. No new dialogue, audio generation, save fields, leases or physics callbacks are required.

## Repeatable checks

Run Godot 4.8 with a disposable profile. Run each script with `--headless --path . --script res://tests/<name>.gd`.

- `street_response_smoke` exercises exposure, holstering, a reported draw, actual discharge, crash notification, recovery, phase restoration and three cycles of all twelve original pool slots. It calls the crash signal separately to isolate witness behavior.
- `vehicle_crash_smoke` verifies the signal comes from actual occupied body contact and preserves mesh, collision and damage checks.
- `living_streets_smoke`, `wanted_smoke` and `pedestrian_pool_smoke` cover blocked sight, distance limits, save/load, offscreen witnesses, cooldown and recycling.

For the Windows replay, set NIGHTGRID_RESPONSE_CAPTURE to an existing absolute output directory. Remove the headless flag, use Forward+ Vulkan and a 1920 × 1080 borderless window. The first four frames show the witness in the city. The interval samples cover only a synthetic capacity test with twelve real rigs on isolated test lanes, with a physics tick and draw awaited per step. They do not measure full-route frame pacing or GPU execution time.

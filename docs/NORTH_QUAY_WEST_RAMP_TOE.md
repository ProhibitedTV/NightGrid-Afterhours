# North Quay west ramp toe: physical QA fixture

This is a separate, playable QA engineering fixture for the sharp curb corner
at the proposed market crossing. It doesn't change production code, the painted
crossing/curb review in #834, nearby traffic, stop bars, signals, parcels, saves,
or activate a new street.

## Geometry

- Starts at X −8.000 m, Z −195.300 m. It uses the measured supporting foundation
  Y −0.080 m, not the existing asphalt picture at +0.008 m. Retains a clear
  2.400 m throat, rounds the rise into the street, and reaches Y +0.140 m over a
  3.000 m ramp with eased ends. The 1.400 m center landing is level.
- Side flares run 3.300 m from the edge of the clear throat to the unchanged
  foundation. The tangents flatten to zero at the outer toe/side edge. It drops
  neither an unprotected vertical return nor an obstruction into a diagonal
  path. The western 3.600 m return is an isolated test tie back to the original
  ground, not a permanent market grade decision.
- The same tessellated surface is used for the rendered ramp and its surface
  collision. The amber 0.61 m warning band is only an illustrative material/
  geometry in the capture harness and is not part of that collider. Final
  tactile placement, curb geometry joins and both warning panels still need to
  be coordinated with the actual ramp and approved street profile.

Design references: U.S. Access Board [PROWAG R302, R304 and R305](https://www.access-board.gov/prowag/technical.html).
The center geometry targets at most 1:12 slope, 1:48 crossfall, a flat
turning/landing surface and no lip. The 1:10 side-flare goal is checked
parallel to the curb; diagonal paths are separately measured. These figures
are game-design targets, **not legal compliance, real wheelchair validation
or a claim that the whole street-to-market system is accessible**.

## Real-player and physical acceptance

Use a disposable profile whose path includes `quay-ramp-toe`. Fresh profiles
avoid affecting normal playtest saves.

```sh
audit="$(mktemp -d /tmp/quay-ramp-toe.XXXXXX)"
export XDG_DATA_HOME="$audit/data" XDG_CONFIG_HOME="$audit/config"
godot --headless --path . --fixed-fps 60 --script res://tools/qa/quay_west_ramp_toe_smoke.gd
export QUAY_RAMP_TOE_OUT="$audit/frames" QUAY_RAMP_TOE_PHASE=noon
godot --path . --audio-driver Dummy --resolution 1920x1080 --script res://tools/qa/capture_quay_west_ramp_toe.gd
godot --path . --audio-driver Dummy --resolution 1920x1080 --script res://tools/qa/capture_quay_west_ramp_toe.gd -- --ramp-fixture
```

The test uses the shipped world's ground as the support control with and
without the separate fixture. It checks the toe seam at seven lateral stations;
ray-samples three lines down and diagonally into the ramp and both flares
across the curb. All five lines use physical swept small-wheel contact tests,
with a deliberately sharp 120 mm step as a negative control. The real player
controller also walks the centerline and both diagonals without teleport during
each path. Sampling is bounded and does not simulate larger wheels, multiple
axles, crowds, live vehicles or long-term slip behavior.

Measured with official Godot 4.8: 0.060 mm at the toe seam, zero crossfall inside the
clear throat, center run 7.847%, wing runs 7.389%, and the two diagonal runs
9.740% / 9.969%. The probe stopped at the sharp-edge control and had no non-floor
contacts in the candidate runs.

For graphics, repeat with phase `dusk`. In the capture scene only, one exact
legacy curb instance is clipped and its two stock ends retained. The original
visual-only slab is retained outside the test cut and the same ramp object is
loaded inside it. This does not substitute for the full #834 crossing treatment.
The surrounding slab edge and unsurveyed neighbors remain visible; the 88 mm difference between displayed asphalt and supporting ground
and the 220 mm mismatch from original foundation to visual sidewalk are
separate integration questions. Do not install this isolated toe as a complete
access route until true road support, parcel apron, curb/signal and market-side
top landing can all be verified together.

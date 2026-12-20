# Lantern Garage: stock approach to North Quay parking

The North Quay Exchange has no authored local off-lane bay. In the adjacent
block `(-1,-3)`, Lantern Garage has a real registered Kestrel bay at
`(-41.85,+0.150,-149.38)`. It is a credible existing park-and-walk route if its
actual driveway can work. This QA fixture **does not enable a new driveway in
the shipped game**, modify #834/#837, move the garage, alter the crossing or
traffic, or change save data.

## Failing stock route and candidate

Actual support under the Kestrel centerline is −0.080 m at Z −159.89 and
+0.150 m at Z −159.87. That 230 mm vertical stock lip at Z −159.88 stops the
real front body even when straight and centered. Turning speed or camera
position does not explain the aligned negative control.

The opt-in surface rises 230 mm over 3.20 m, from Z −163.08 to the existing
garage plane Z −159.88, with 120 mm toe/crest easing and a 7.19% mean grade.
The actual solid triangle faces are identical to the rendered mesh. World-aligned
photographed concrete reuses the approved CC0 sidewalk material. It depicts
a dry textured slab, not a claimed wet-friction surface. No new physics,
renderer, floor, entrance or runtime switches are applied to stock Main except
when the disposable QA script explicitly attaches the fixture.

The complete 2.40 m public walking band immediately north of the toe remains
at physical Y −0.080 m. 49 swept 1.65 m-high width checks and 147 actual support
rays returned clear and flat. Stock curb, paths, trees, market furniture and
existing roads remain untouched. The capture harness clips the one mapped
**visual-only** parcel floor beneath the ramp, not the curb. The stock visual
curb still needs an intentional driveway apron and precise seam alignment
before this belongs in the live map. A successful tire crossing is not proof
that the public driveway reads properly or that the route meets any code.

## Reproduce

Use Godot 4.8 and an isolated profile with `lantern-garage-driveway` in its path.
The negative run intentionally exits nonzero and identifies `StarterGarage`
as the colliding body rather than silently soft-passing the test.

```sh
qa="$(mktemp -d /tmp/lantern-garage-driveway.XXXXXX)"
export XDG_DATA_HOME="$qa/data" XDG_CONFIG_HOME="$qa/config"
godot --headless --path . --fixed-fps 60 --script res://tools/qa/lantern_garage_driveway_smoke.gd
godot --headless --path . --fixed-fps 60 --script res://tools/qa/lantern_garage_driveway_smoke.gd -- --garage-driveway-fixture --roundtrip

export LANTERN_DRIVEWAY_OUT="$qa/frames"
godot --path . --audio-driver Dummy --resolution 1920x1080 --script res://tools/qa/capture_lantern_garage_driveway.gd
godot --path . --audio-driver Dummy --resolution 1920x1080 --script res://tools/qa/capture_lantern_garage_driveway.gd -- --garage-driveway-fixture
```

The actual original Kestrel enters via normal game interaction and follows
normal acceleration and steering from the eastbound stock lane at
X −53.8/Z −170.75, parks at bay 0, and exits normally. No vehicle/player
teleports after the initial fixture positioning. On foot it walks via stock
crossing X −47.7 through Z −174, then the actual market pavilion aisle toward
X −16/Z −203, without the proposed new market apron or street. The optional
roundtrip walks back, re-enters the same parked vehicle, and reverses past the
driveway, again undamaged. This establishes an eligible isolated route,
not a final curb, navigation, wet braking or vehicle interaction sign-off.

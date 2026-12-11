# Blue Hour egress native reproduction
Exact base: 68e38f0f5fe4558dd3cdd36fada7b23f7f74ec8f. Official Godot 4.8, Windows RTX 3060 Forward+/Vulkan, viewport 1920x1061, no vsync, physics 60Hz, seed 834726, 20.18 dusk, separate user profile. Place the scratch harness as tools/qa/blue_hour_egress_native_probe.gd in an isolated checkout. Set BLUE_HOUR_ROUTE_REPORT to an absolute writable output file. Launch the standalone script with native Vulkan and a fresh user location; user args --blue-hour-public-room, optional --blue-hour-sound-desk. Do not use Movie Maker for timing. No production saves.

The actual actor starts on the sidewalk 5.25 m outside the doorway, walks inside, invokes both normal world interactions, crosses the room, turns the unmodified game camera to street, exits, walks back inside, turns and exits a second time with no intervening scene reload. Absolute Time.get_ticks_usec() stamps match spans in the same report. To compare egress and warm_exit, find the worst frame, subtract wall duration from us, and overlap same-run spans. No overlapping city span >=0.3ms at the two cold maxima. Cold peaks 6.833s and 0.881s at world z18.956m coincided with +6 surface pipeline builds and +20/+41 specializations; warm maxima 29.637/28.264ms and no relevant pipeline increments. Not an exact driver trace, and relative severity shifted with order.
## Matched renderer-isolation extension (diagnostic only)

This branch extends the exact native probe above; it is not a game patch and
should not be merged into a player build. No assets, lighting setup, collisions,
world scripts or ship defaults are changed.

The Forward+ implementation in Godot 4.8 can increment **Surface** after the
renderer enables a globally required feature and revisits *every* cached
surface, not only after new scene nodes. See Godot's
[pipeline documentation](https://docs.godotengine.org/en/4.8/tutorials/performance/pipeline_compilations.html)
and the 4.8
[Forward+ source](https://github.com/godotengine/godot/blob/4.8-stable/servers/rendering/renderer_rd/forward_clustered/render_forward_clustered.cpp#L4973-L5011).
Specialization counts alone do not explain a synchronous stall. The production
Synaxis HQ already has a baked lightmap, and its bearing shifts from behind the
camera to near one edge of the street-facing frustum. Geometry occlusion and
lightmap submission are not established by that bearing.

After reproducing the natural cold/warm control at this exact revision, change
one variable at a time. Use a fresh process and disposable Godot user location
per arm, leave renderer/detail settings the same, and alternate order across at
least two matched pairs. Keep existing machine/vendor caches untouched; unless
using a supported isolated driver-cache setup, report the observed cache
condition as fresh-process rather than driver-cold. Do not run an exterior
capture or preview first. Keep the window focused and reject pairs that differ
in viewport, route positions, or camera pose sufficiently to change what's in
the shot. Verify the native baseline actually reproduces before interpreting a
quicker treatment.

Example PowerShell inside each isolated run (use the same checked-out source
and same detail flags for both arms, and a new output path):

```powershell
$env:NIGHTGRID_SOURCE_REVISION = git -C $Review rev-parse HEAD
$env:BLUE_HOUR_ROUTE_REPORT = 'C:\Temp\blue-hour-natural-control.json'
$common = @('--path', $Review, '--rendering-method', 'forward_plus',
  '--rendering-driver', 'vulkan', '--resolution', '1920x1061',
  '--script', 'res://tools/qa/blue_hour_egress_native_probe.gd',
  '--', '--blue-hour-public-room', '--blue-hour-sound-desk')
Measure-Command { & $Godot @common }
# New process/profile and new output path each time:
# 1. Exact natural route, as above.
# 2. Same natural route plus --qa-hq-atlas-off.
# 3. Actor-fixed route: & $Godot @common --qa-frozen-yaw
# 4. Actor-fixed treatment: & $Godot @common --qa-frozen-yaw --qa-hq-atlas-off
```

`--qa-frozen-yaw` stops scene callbacks *after* the existing center leg;
collision objects are not disabled. It only drives the existing collision-aware
camera toward the recorded yaw targets in 36 equal time steps per phase.
The camera still orbits, so this tests a camera-led reveal with a fixed actor,
not rotation about a fixed camera origin. The script catches changes in actor
position, scene node count, or stream counters. Confirm matching per-frame
`camera` and `forward` coordinates between atlas arms and positive
`qa_atlas.authored_receivers`. The atlas control requires the already-attached
production `GroundEnvelope/Indirect` node; `--qa-hq-atlas-off` clears that
one node's `light_data` before the first rendered frame. The test fails if
either state does not take effect. This is a mechanism probe, not a proposal to
remove authored lighting.

Check `startup_pipelines`, `route_start_pipelines`, wall time before the first
movement and whole-process wall time in addition to the first and repeat
egress frame, measured CPU/GPU frame times and the recorded pipeline counters. Missing
egress compilations do not count as an improvement if the same work simply
appears earlier. If the frozen on-atlas arm reproduces the hitch but the off
arm still does too, reject the HQ-lightmap explanation under this test. If
*neither* frozen arm reproduces while the natural on-atlas arm does, the
locked actor changes the reproduction; inspect original camera/actor/stream
differences rather than declaring an atlas win. Zero sample rows is not a
render success: `--qa-fixture-only` under headless Godot exercises traversal,
interaction, atlas binding and camera math only.

## Before-world lightmap feature canary (second diagnostic)

Frozen native atlas on/off established a specific cold renderer event: about
6.79–6.94 s with +6 Surface compilations when the production atlas was on,
versus about 31–36 ms with no new Surface compilations with it off, with
matching camera/actor/streaming and the same +33 Specializations. The original
visible scene kept the atlas; this is not evidence that it should be removed.
A separate later ~1.87 s stall also occurred with it off and no new
compilations, so treat that as an independent open finding.

`--qa-early-lightmap=atlas` exercises a synthetic 32×32 private SubViewport
with one real static UV2 quad and an 8×8 in-memory lightmap texture, before
loading or instantiating the bulk gameplay scene. Both this treatment and
`--qa-early-lightmap=dry` run the identical offscreen setup, draw/read back
once and free it. Dry allocates the same fixture but does not bind the atlas.
`--qa-early-lightmap=none` is the existing probe with no early scene or render
pass. None is the default. This flag is rejected in combination with
`--qa-hq-atlas-off` or Movie Maker. The real HQ uses its original production
atlas in all three runs; no authored assets or production code are altered.

Use the command above with fresh independent process/profile locations and
unchanged detail flags, adding `--qa-frozen-yaw --qa-early-lightmap=<mode>`
in order **none / dry / atlas**, repeat **atlas / dry / none**, then repeat the
natural route without `--qa-frozen-yaw`. Set a different report path and save
external process wall-clock time each time, e.g. PowerShell
`$elapsed = Measure-Command { & $Godot @common --qa-frozen-yaw --qa-early-lightmap=atlas }`;
keep the prior controls as-is. Don't assert vendor-cache isolation unless
you actually controlled it. If the none arm fails to reproduce, mark that
batch inconclusive instead of comparing warmed or different shots.

Required evidence alongside matching route/camera/stream/focus:

- Confirm the real HQ atlas stays active with the 11 receivers in each arm.
  For dry/atlas require `rendered: true`, positive draw calls, identical
  fixture geometry and a positive center-to-corner contrast; verify the
  atlas center differs from dry and log only Atlas as bound. No lucky
  cold-run claim from a headless report.
- Record `qa_early_lightmap` setup, first-frame, synchronous readback and
  total costs, `world_instantiate_us`, script-to-route-start/end and external
  wall duration. Compare counters after the canary, before movement, and
  across the original egress; confirm the later non-pipeline stall is not
  being conflated with this mechanism.
- Compare cold and repeated egress distributions, complete process-to-end
  cost including startup, camera paths and a separate visual witness for HQ
  and Blue Hour. A removed 6 s gameplay stall paired with 6 s of additional
  startup is a trade, **not** a speedup. Prefer a trial threshold of 0.5 s
  additional startup with no total-wall regression before considering a
  player path; otherwise keep rollback at `none`, or pursue a driver/engine
  trace and an explicitly staged loading experience. Never turn off the
  production HQ lightmap or downgrade the graphics to pass the gate.

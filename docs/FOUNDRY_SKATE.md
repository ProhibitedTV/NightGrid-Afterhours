# Switchback at Foundry Commons

## Play on Windows

For an immediate test, double-click **tools/qa/Practice Foundry.cmd**. It opens the playable city at the flat bar with a temporary practice board and an isolated Practice profile. It skips the intro for this session. It grants no campaign progress.

Use **tools/qa/Play Foundry.cmd** with Godot 4.8 stable installed under LocalAppData. The launcher uses the imported source and keeps a separate profile in `qa-output/foundry-skate/Play`. In the campaign after the opening, choose **Pause → Player & inventory → Route to skatepark**. Walk to the west box at X −101, Z 36. Both starts need clear ground.

* **Practice** with K or D-pad Right before earning the board. You face the flat bar. Push straight ahead, pop at the curved stripe and land along the steel. Try holding Ctrl or B before contact for a boardslide. You can ride off the end or pop out to the side. Stepping off or leaving the court returns the practice board.
* **Earn the board** with G or X. Each of the three lessons allows 18 seconds. Carve through cyan and brake to a stop in gold. For Double Ollie, pop at each yellow stripe and roll past cyan. The final run combines the offset gates and jumps. Aim slightly left first, turn back after landing, then release steering before the next touchdown. Retry from the strip.
* **Ride across town** after completing all three lessons. Equip the Switchback in Player & inventory. K or D-pad Right mounts or stows it on firm outdoor ground. Transport and interior transitions stow it. Save normally at Lantern Court.

| Action | Keyboard | Gamepad |
| --- | --- | --- |
| Push, coast, brake | W, release, S | Left stick up, neutral, down |
| Carve | A / D | Left stick left / right |
| Pop | Space or ↓ then ↑ | A or right stick down then up |
| Kickflip / heelflip | ← / → | Down then up-left / up-right |
| Backside / frontside shove-it | Shift + ← / → | Down then across left / right |
| 360 flip | Hold Shift + ↓, tap ← or → | Down-left then up-right or mirrored |
| Body rotation | Hold Z / X in air | Left / right trigger |
| 50-50 / boardslide | Straight / hold Ctrl | Straight / hold B |
| Manual | Hold C while rolling | Hold right stick button |

Return to neutral before the next pop. Holding down loads a higher jump. Release spin near a half or full turn to land aligned. The right stick controls tricks while riding. Mouse orbit and automatic follow share the collision-checked chase camera.

## Lines and saves

A clean landing at 1.2 m/s or more banks the pending score. A late flip, sideways touchdown, wall hit or hard fall can break the line. Already banked points remain. Link another move within 1.45 seconds of rolling to increase the multiplier up to ×5. Repeated plain tricks pay less. Manuals start scoring after 0.75 m and cap at 12 scored metres per hold. Releasing the manual banks it. Pop out to keep the points pending through the next trick.

The session total resets on mount. Only the best landed line, lesson count and equipped flag survive a normal save. Old records default to a zero best. The third lesson settles the existing skate_session activity once. Practice and scores grant no extra cash, credit or ownership.

## Design and asset sources

[Harewood](https://www.newlineskateparks.com/project/harewood-skatepark/) informed the mix of flat bar, ledge, pad and bank. [Vanderhoof](https://www.newlineskateparks.com/project/vanderhoof-skatepark/) informed the compact transition and stair lines. The original Morrow Bay plan preserves the monument footprint, lesson coordinates and side rollers. The 40 × 25 m outer footprint includes bevels. A flat bar runs parallel to the lesson strip. A west roll-in leads to a four-set with a bypass bank. Opposing transitions and the east pad complete the plaza.

[Authoring source](../tools/art/author_switchback.py) uses the shared glTF writer. The GLB contains 8,766 triangles including the 2,680-triangle board. Rail contacts use named top-of-steel sockets. Only rideable and solid meshes supply triangle collision. Inlays are visual. The original courier capsule owns travel and the two-bone stance tracks the moving board. Grind locking currently applies to MillBar and FourRail. The ledge and coping have collision only. Bails scrub speed and cancel a line. There is no ragdoll.

```powershell
py -3.11 tools/art/author_switchback.py
py -3.11 tools/vehicles/validate_gltf.py assets/models/nightgrid/foundry/switchback.glb --require-node Switchback
godot --headless --path . --import
& '.\tools\qa\Play Foundry.cmd' verify
```

The plaza uses the existing Central Exchange concrete_floor_01 CC0 maps, the shared [high-street finishes](CITY_SHORES.md) and a weather-responsive concrete shader. The normal campaign uses the [original plant bank](../assets/models/nightgrid/botanical/SOURCE.json) and the [licensed Cascadia tree](../assets/models/cascadia/SOURCE.json) around Foundry. Grouped plant meshes preserve street trunk collisions. Groundcover replaces flower proxies with grasses and agaves. The legacy flower counter counts these planting locations. The old primitive plants remain available for diagnostic comparison via `--legacy-flora` and for missing imports.

## Sound and verification

[Foundry wheel loops](../assets/audio/foundry/README.md) use the same bounded 3D effects emitter on concrete and asphalt. Air and rail contact silence the wheel loop. The existing campaign JUMP and LAND events still follow floor transitions. New one-shot events `foundry.rail.lock`, `foundry.rail.release`, `foundry.manual` and `foundry.bail` use the local rider HUD only, at gameplay priority. The trick and result captions work while muted. Dedicated Anubis recordings, including the rail scrape loop, remain pending. No new speech.

Verification runs campaign, restore and trick tests in separate Windows headless processes. See `qa-output/foundry-skate/Replay`. The first two walk into the park, complete lessons, earn the board, save, restart and travel outdoors. The line test stages approaches, then uses the actual physics, game inputs, board and score. It checks locked travel in both directions, slide to flip, downhill exit, blocked entry, manual over the pad, charged flicks, rotations and a failed landing. Run `tests/foundry_views.gd` with Forward+ Vulkan at 1920 × 1080 fullscreen, dummy audio and `-- before` or `-- after` in a disposable profile for matching views. The four fixed cameras measure 60 post-draw intervals each after 12 warm-up frames. These short samples do not establish sustained frame pacing or physical controller feel.

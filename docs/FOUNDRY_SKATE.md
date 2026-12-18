# Switchback at Foundry Commons

Campaign slice based on 3cee9b82fc964859479dbebc50610af8164ca3a1. Keep this branch checked out when using the source launcher.

## Play on Windows

Double-click **tools/qa/Play Foundry.cmd** in this checkout. It uses the existing Godot 4.8 stable install under LocalAppData and a separate profile under qa-output/foundry-skate/Play. The normal campaign intro and opening still apply. This is a source launcher and depends on the imported project. Leave the Assembly preview closed while running the graphics playtest.

After the opening, choose **Pause → Player & inventory → Route to skatepark**. Head to the west end of the riding strip south of the Foundry Commons monument (X −101, Z 36). Approach on foot. G or X borrows a deck and lines you up facing east. The start must be clear.

| Action | Keyboard | Gamepad |
| --- | --- | --- |
| Borrow, retry on the strip or advance | G | X |
| Push, coast, brake | W, release, S | Left stick up, neutral, down |
| Carve | A / D | Left stick left / right |
| Ollie | Space | A |
| Return loan or mount / step off equipped board | K | D-pad right on foot |

Each run allows 18 seconds. Ride between the cyan corners and brake to a stop inside gold. For Double Ollie, tap jump at each short yellow stripe and roll away from both landings. The final line combines the offset gates and both jumps. Aim slightly left first. Start turning back after landing, then release steering before the second touchdown. Missed gates, impacts and canceled runs return the loan. Retry from the strip. Cleared runs survive a normal save.

Completion puts the Switchback in **Player & inventory**. Select Equip, resume and mount on clear ground. The same menu unequips it. Entering vehicles, transit or businesses stows it. Return to Lantern Court and save normally. The pack and equip choice persist. A restored player begins on foot. D-pad right retains the radio function in a car.

## Implementation and art

The original baseline provided the skate_session street-cred counter, the Commons and the courier rig. This branch adds the playable course and uses that existing counter once at the third finish. The optional skate save record stores a bounded cleared count and equipped flag. Missing records default to zero and off. Completed ownership requires the matching activity record. A loan, speed, jump state and temporary challenge gates never enter the save.

The original [Python model source](../tools/art/author_switchback.py) uses the existing NightGrid glTF writer. Rebuild with Python 3.11 from the project root and import with Godot 4.8.

```powershell
py -3.11 tools/art/author_switchback.py
py -3.11 tools/vehicles/validate_gltf.py assets/models/nightgrid/foundry/switchback.glb --require-node Switchback
godot --headless --path . --import
```

The library contains a 2,680-triangle twin-kick skateboard, a 592-triangle strip and one shared 142-triangle curved bank. SHA-256 of switchback.glb is 2cf1e978defc7b7f42a04d7549c1289cc291c92c9cd413e0e06947e44df5908e. It uses the existing high-street finishes and their [documented sources](CITY_SHORES.md). No outside imports. Board roll uses one deterministic noise loop on the effects bus. Landing and jump use the campaign contact effects. The active stance uses the courier two-bone solver. Travel retains the courier capsule, camera clearance and streaming checks. The deck is a visual attachment. There are no independent wheel bodies, grind mechanics or ragdoll simulation.

## Evidence and limits

Run `& '.\tools\qa\Play Foundry.cmd' verify` from PowerShell. It boots the configured intro in two native Windows headless processes with fixed 60 Hz simulation. Inspect campaign.log and restore.log in qa-output/foundry-skate/Replay. The replay stages the initial approach and separate outdoor test positions. It walks onto the strip and uses gameplay inputs, menu actions and the real hotel save rather than assigning progress or inventory. It checks cancellation, a missed carve, a skipped ollie, three clears, unique cred, reversible equipment, riding off the bevel and remounting after restart.

The restored street run traveled 94.16 m through six new block loads with 510/510 grounded physics ticks. The side roller raised the rider 0.420 m. The solid monument stopped the rider. Vehicle entry, exit and club entry, indoor rejection and exit passed. Separate atomic save, legacy boot, street cred, gamepad menus, starter garage, streaming interiors, walk-in lot, campaign fleet, playtest geometry and physical coherence regressions passed. Project preflight and glTF validation passed.

The active Cascadia session was left alone. Real-time Forward+/Vulkan appearance, wheel audio balance, physical gamepad feel and GPU frame pacing need a quiet native playtest. The probes cover the beveled strip, the road run, one roller and selected obstacles. Arbitrary city curbs, all falls and transit boarding while mounted remain unverified. No standalone export was produced in this disk-constrained pass.

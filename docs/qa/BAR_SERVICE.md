# Staffed bars and blackout replay

Campaign implementation `92773e1fea724306023c07c0a50428e91023daa1` builds on main `13cd25c580e8660aea9fcb56f066c90cfe048f8f`. Use an isolated profile for testing. Ordinary play needs no launch switches.

## Player route

After the Synaxis opening, keep the $75 severance and go to a marked entrance when all three bars are open, for example at 21:00. Street coordinates are X and Z in metres.

| Counter | Street anchor | Hours | Host |
| --- | --- | --- | --- |
| Ink & Tonic | −39.5, −48.3 | 17:00–03:00 | The Archivist |
| Afterimage Lounge | 76.5, −106.3 | 18:00–04:00 | Iris |
| Dock Nine Social | −155.5, 9.7 | 15:00–02:00 | Old Ren |

1. Enter with H or LB. Walk to the counter and use G or X. Take *Dead Frequency* from the Archivist with 2 or X to check that side jobs survive the trip.
2. Open **Drinks** with F or RB. Click a pour or use 1/A for Low Tide ($8) and 2/X for Sounding ($14). F/RB returns to the original services. G/B closes the panel. Use H/LB at the door to leave.
3. For a short demonstration, order three Low Tides in quick succession, reopening service for each. Watch the HUD progress from sober to buzzed, drunk and very drunk. Walk the aisle. Under Settings → Interface, switch **Drink effects / Camera blur** off. Text stays sharp in both modes. The disabled effect leaves footwork and steering changes intact. There is no added camera roll.
4. Order Sounding before the effect wears off. After a fade, check the wake notice, three-hour clock advance, $37 balance and active job. Repeated trips rotate among four public sidewalks. If enough time passes between counters, a stage may already have worn off. This is fictional game tuning.
5. For a save check, leave after the first order, use the existing Lantern Court checkpoint or owned pod desk, then reload with F9. Repeat after waking. Checkpoint restrictions still apply. A fade cannot be saved.

## Automated replay

From the repository root in a fresh PowerShell process, set `$godot` to the installed console executable. This creates a disposable profile below the ignored worktree directory. Close the shell afterwards. An import can generate unrelated Godot sidecars in the checkout.

```powershell
$env:APPDATA = Join-Path $PWD ('.bar-qa/' + [guid]::NewGuid())
$env:LOCALAPPDATA = $env:APPDATA
New-Item -ItemType Directory -Force $env:APPDATA | Out-Null
New-Item -ItemType File -Force .bar-qa/.gdignore | Out-Null
& $godot --headless --path . --import
& $godot --headless --path . --script res://tests/bar_state_smoke.gd
& $godot --headless --fixed-fps 60 --path . --script res://tests/bar_campaign_smoke.gd
& $godot --path . --rendering-driver vulkan --audio-driver Dummy --windowed --resolution 1280x720 --fixed-fps 60 --script res://tests/bar_campaign_smoke.gd
```

Require exit zero, the corresponding `BAR STATE PASS` or `BAR CAMPAIGN PASS` marker and no script errors. The campaign test starts the configured studio intro, dismisses the title, and calls the normal severance handler directly. It positions the player between stations, controls time, and injects keyboard, mouse and joypad events. It uses the actual venue panel, wallet, vehicle controllers, checkpoint and scene reload. The first cycle spends severance. Later cycles use extra fixture funds to buy a Kestrel title and add two inventory items. The seated edge case injects the threshold directly and obstructs the four preferred sites. No purchase is possible from a car.

## Anubis observations

Windows, RTX 3060, Forward+ Vulkan, Godot 4.7.2, fixed 60 Hz simulation. Headless and native campaign runs exercised all three counters, closed service, duplicate rejection, five stages, motion on foot, blur on/off, matched driving, four different grounded wakes, the blocked-pool reserve, and checkpoint reload before and after a blackout. Legacy state with no bar data restored sober. The accessibility check includes a controller purchase that must leave stamina intact. The pure state test covers gradual recovery, invalid data, insufficient funds and five seeded cycles.

The comparison starts car 0 at (234.6, 0.78, 40) facing north. Accelerate for 30 ticks, add right steering for 13, then brake and exit. Both runs reached 16.1 m/s with condition 100. Absolute yaw was 0.3492 radians sober and 0.2235 very drunk. Wakes used Central Exchange NW (−10, −10), Central Exchange SE (10, 10), Foundry (−68, 10), Sable (76, 68) and the reserve (18, −10). The selector checks static support, slope, the player capsule and a first stride before committing a destination.

Other passing local checks were `venues_smoke`, `playtest_geometry_smoke`, `atomic_save_smoke`, `legacy_save_boot_smoke`, `campaign_fleet_smoke` and the first process of `foundry_skate_smoke`. The two modified workflow files parsed as YAML. No remote CI or package was run. The project targets Godot 4.8. Native play with physical controllers, full prologue traversal, audio, real-time pacing, export and final art review remain unverified. Headless sandbox runs reported a Windows certificate-store warning. Native shutdown reported leaked RefCounted objects. A separate startup/reload check reproduced an ObjectDB warning with the five original main scripts loaded from a local archive. Cause and exact contribution remain unresolved.

## Audio and assets

The existing venue soundscape, host interactions and normal steps remain in place. `bar.order`, `bar.stage` and `bar.wake` are temporary caption-only events. Order feedback is a local one-shot per payment, stage feedback uses the status HUD and recovery notice, and the wake notice takes priority at the destination. No new spoken lines, jingles, loops or recordings. Any future recorded cues go through Anubis studio review. See [original bottle provenance](../../assets/bar/CREDITS.md) for the model and its reproducible authoring source.

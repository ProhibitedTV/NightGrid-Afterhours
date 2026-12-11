# Blue Hour sound desk detail pilot

The public room remains opt-in and no street, building footprint, collision,
save or economy behavior changes. Enable the room with
`--blue-hour-public-room` and only then add `--blue-hour-sound-desk` for the
detail pass. The physical bench/counter remain the same. The original assets,
light position and original eight-slot runtime light pool remain intact.

The public sound desk is staged as something that gets used: a rubbed service
rail, patch panel and seated loop, a used sign-out docket, slotted practical
and backed herringbone panels. Walnut veneer and wool use the existing
CC0 texture sets documented in `assets/pbr/synaxis_breakroom/SOURCE.json` and
`assets/pbr/synaxis_architecture/SOURCE.json`. New geometry is static,
chunk-owned, batched by material, shadow/GI disabled and entirely off
the already-tested walking aisle. The accent is emissive, not another lamp.
No global sun, exposure, fog, ambient occlusion or window material change
was made; don't count software-rendered spill as resolved.

## Review

Use official Godot 4.8 and an isolated user-data directory. Set
`BLUE_HOUR_DESK_OUT` to an absolute writable directory. Set
`BLUE_HOUR_DESK_PHASE` to `noon` or `dusk` to render just that phase,
or omit it to capture both phases.

```text
godot --path . --audio-driver Dummy --resolution 1920x1080 --script res://tools/capture_blue_hour_sound_desk.gd -- --blue-hour-public-room
godot --path . --audio-driver Dummy --resolution 1920x1080 --script res://tools/capture_blue_hour_sound_desk.gd -- --blue-hour-public-room --blue-hour-sound-desk
godot --headless --path . --script res://tests/central_blue_hour_public_room_smoke.gd -- --blue-hour-public-room --blue-hour-sound-desk
```

Photos show threshold, normal-height approach, and a close patch panel view at
the exact same angles in both versions. Do not substitute them for an unbroken
native drive/park/walk/interact/exit sequence. On RTX 3060, inspect visible
gaps/contact, material grain scale, legibility, exposure and light spill, and
time a paired 1080p Forward+ route before promoting this pilot. This change
alone does not qualify the room or the full city as finished AAA art.

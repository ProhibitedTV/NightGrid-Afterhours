# Ironwork

Original NightGrid Afterhours exterior game art for this project. The designs, markings and procedural finishing map were authored here. No downloaded weapon models, manufacturer marks or third-party texture packs. Lettering uses Blender's built-in font converted to mesh. The models contain no working internals.

Rebuild from the repository root with `blender --background --factory-startup --python-exit-code 1 --python tools/art/author_ironwork.py` using Blender 5.3, then import with Godot 4.8. The Blender source stays in tools. Each GLB exports one static surface in metres. Godot import generates LODs and shadow meshes.

| GLB | Purpose | Source triangles |
| --- | --- | ---: |
| pulse | Vanta P8 | 8,464 |
| arc | Coilbreak R4 | 10,152 |
| breaker | Breaker D2 | 11,680 |
| rook | Rook S16 | 13,940 |
| counter | Sales case and terminals | 10,872 |
| rack | Steel merchandising wall | 14,580 |
| lockers | Fitted stockroom cabinets | 13,000 |

All seven use the same shader material. Vertex color carries linear tint with bevel wear. UV0 repeats every 16 cm. UV1 encodes metalness and roughness with glTF V inversion. The mipmapped 512² linear machining.png stores tone, roughness noise and tangent normal XY in RGBA order. Display samples cull at 16 m and cabinetry at 45 m. Collision follows the fitted casework. Each inspection uses a separate 1200 × 500 viewport that redraws on selection and is released at checkout or exit.

The existing [resident cast](../residents/SOURCE.md) supplies the two animated retail staff. The city audio director reuses positional DOOR and PICKUP one-shots at doors and completed transactions. Existing WorldSFX combat cues PULSE and ARC cover the lighter and heavier pairs, with RELOAD on accepted reloads. No new dialogue, speech, music or synthesized assets. Counter text provides visual feedback when muted.

Run `godot --headless --audio-driver Dummy --fixed-fps 60 --path . --script res://tests/arms_dealer_smoke.gd` in an isolated test profile. For native inspection set NIGHTGRID_ARMS_CAPTURE to a new absolute output directory, omit --headless and append `--fullscreen --resolution 1920x1080 --rendering-method forward_plus --rendering-driver vulkan -- --connected-campaign`. The test moves between real addresses and uses fixed inspection cameras. It does not measure frame pacing.
